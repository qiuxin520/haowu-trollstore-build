import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 客户端日志上报(异常捕获 + 性能打点)
///
/// 上报到自建后端 `POST /api/client-log/report`(批量数组)。
/// 设计原则:
/// - 绝不影响主流程:上报失败静默丢弃,打点本身不抛异常;
/// - 攒批上报:内存队列,满 [batchSize] 条或定时 [flushInterval] 触发一次网络请求;
/// - 节流去重:同一错误签名每次会话最多报 [maxPerSignature] 条,防止异常风暴;
/// - debug 构建不采集(避免开发时的热重载异常污染数据)。
class ClientReport {
  ClientReport._();

  static final ClientReport instance = ClientReport._();

  static const String _endpoint = '/api/client-log/report';
  static const int batchSize = 8;
  static const Duration flushInterval = Duration(seconds: 20);
  static const int maxPerSignature = 3;
  static const int maxQueue = 100;

  /// 上报接口基地址(与 App 主接口同源)
  /// 延迟取值,避免 import main.dart 造成循环依赖
  static String Function()? baseUrlResolver;

  final List<Map<String, dynamic>> _queue = [];
  Timer? _timer;
  Dio? _dio;
  String? _deviceId;
  String? _appVersion;
  String? _platform;
  final Map<String, int> _signatureCounts = {};
  bool _inited = false;

  /// 当前所在路由(由 PerfRouteObserver 维护,异常上报时尽量带上)
  String currentRoute = '';

  /// 持久化的设备标识(供推送 CID 上报等复用,保证与日志同一台设备)
  String? get deviceId => _deviceId;

  /// App 版本名(供推送 CID 上报复用)
  String? get appVersion => _appVersion;

  bool get _enabled => !kDebugMode;

  Future<void> init({required String Function() baseUrl}) async {
    baseUrlResolver = baseUrl;
    if (!_enabled || _inited) return;
    _inited = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      _deviceId = prefs.getString('client_report_device_id');
      if (_deviceId == null || _deviceId!.isEmpty) {
        _deviceId = _randomId();
        await prefs.setString('client_report_device_id', _deviceId!);
      }
    } catch (_) {
      _deviceId = _randomId();
    }
    try {
      final pkg = await PackageInfo.fromPlatform();
      _appVersion = pkg.version;
    } catch (_) {}
    _platform = kIsWeb
        ? 'web'
        : defaultTargetPlatform == TargetPlatform.android
            ? 'android'
            : defaultTargetPlatform == TargetPlatform.iOS
                ? 'ios'
                : defaultTargetPlatform.name;
    _timer = Timer.periodic(flushInterval, (_) => flush());
  }

  /// Dart 层异常上报(FlutterError.onError / runZonedGuarded 调用)
  void reportError(dynamic error, StackTrace? stack, {String? route}) {
    if (!_enabled) return;
    final type = error.runtimeType.toString();
    final msg = error.toString();
    // 同一签名节流
    final sig = '$type|$msg';
    if ((_signatureCounts[sig] ?? 0) >= maxPerSignature) return;
    _signatureCounts[sig] = (_signatureCounts[sig] ?? 0) + 1;
    _enqueue({
      'type': 'error',
      'tag': type,
      'route': route ?? currentRoute,
      'message': msg,
      'detail': stack?.toString(),
    });
  }

  /// 性能打点(冷启动 / 页面首帧等)
  void perf(String name, int durationMs, {String? route}) {
    if (!_enabled) return;
    _enqueue({
      'type': 'perf',
      'tag': name,
      'route': route ?? currentRoute,
      'durationMs': durationMs,
    });
  }

  /// 原生崩溃补报(Android 端下次启动读到 last_crash 后调用)
  /// json 结构由原生侧写入:{tag, message, detail}
  void reportNativeCrash(String json) {
    if (!_enabled) return;
    try {
      final m = jsonDecode(json) as Map;
      _enqueue({
        'type': 'crash',
        'tag': m['tag']?.toString(),
        'message': m['message']?.toString(),
        'detail': m['detail']?.toString(),
        'route': currentRoute,
      });
    } catch (_) {
      _enqueue({'type': 'crash', 'message': json, 'route': currentRoute});
    }
  }

  void _enqueue(Map<String, dynamic> event) {
    if (_queue.length >= maxQueue) return;
    _queue.add({
      ...event,
      'platform': _platform,
      'appVersion': _appVersion,
      'deviceId': _deviceId,
      'ts': DateTime.now().toIso8601String(),
    });
    if (_queue.length >= batchSize) flush();
  }

  Future<void> flush() async {
    if (_queue.isEmpty) return;
    final batch = List<Map<String, dynamic>>.from(_queue);
    _queue.clear();
    final base = baseUrlResolver?.call();
    if (base == null || base.isEmpty) return;
    try {
      _dio ??= Dio(BaseOptions(
        baseUrl: base,
        connectTimeout: const Duration(seconds: 5),
        receiveTimeout: const Duration(seconds: 8),
        sendTimeout: const Duration(seconds: 5),
      ));
      await _dio!.post(_endpoint, data: batch);
    } catch (_) {
      // 上报失败静默丢弃(日志可丢,主流程不能受影响)
    }
  }

  /// App 退出/切换账号时可手动停掉定时器
  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  String _randomId() {
    final r = Random();
    final ts = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    final rand =
        List.generate(8, (_) => r.nextInt(16).toRadixString(16)).join();
    return '$ts-$rand';
  }
}

/// 页面首帧耗时观察者:挂在 GoRouter 的 observers 上,
/// 记录每次 push/pop 的「导航发生 → 首帧渲染完成」耗时并打点。
/// 每条路由每个会话只上报首帧打点一次,避免刷数据。
class PerfRouteObserver extends NavigatorObserver {
  final Map<String, int> _reported = {};

  @override
  void didPush(Route route, Route? previousRoute) {
    _track(route);
  }

  @override
  void didReplace({Route? newRoute, Route? oldRoute}) {
    if (newRoute != null) _track(newRoute);
  }

  void _track(Route route) {
    final name = route.settings.name;
    final path = (name != null && name.isNotEmpty)
        ? name
        : ClientReport.instance.currentRoute;
    ClientReport.instance.currentRoute = path.isEmpty ? '/' : path;
    if (_reported.containsKey(path)) return;
    final sw = Stopwatch()..start();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      sw.stop();
      _reported[path] = sw.elapsedMilliseconds;
      ClientReport.instance.perf('route_first_frame', sw.elapsedMilliseconds,
          route: path);
    });
  }
}
