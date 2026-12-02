import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/services.dart' show MethodChannel;
import 'package:getuiflut/getuiflut.dart';

import '../index.dart' show routers;
import 'client_report.dart';

/// 个推推送服务（单例）。
///
/// 平台策略：
/// - Android / HarmonyOS：SDK 凭证在原生侧配置（manifestPlaceholders / module.json5），
///   Dart 侧只需 initGetuiSdk 启动即可。
/// - iOS：凭证在 Dart 侧传入 startSdk。
/// - Web / x86 模拟器：完全跳过（无原生实现 / 无厂商推送，避免 MissingPluginException 与 JNI 崩溃）。
///
/// 点击跳转协议（后端下发透传/通知 payload 时按此格式）：
/// - {"route": "/goods?goodsId=xxx"}           直接跳 APP 内路由
/// - {"goodsId": "xxx"}                        跳商品详情
/// - {"url": "https://..."}                    跳内置 webview
/// - {"type": "xianbao"}                       跳线报页（可扩展）
class PushService {
  PushService._();
  static final PushService instance = PushService._();

  final Getuiflut _gt = Getuiflut();
  bool _inited = false;

  /// 当前设备 CID（个推 clientId），拿到后可用于后端按 CID 定向推送。
  String? clientId;

  /// 是否启用推送。凭证未配置时保持 false，不触发任何原生调用。
  static const bool enabled = true;

  // ===== iOS 凭证（Android/鸿蒙填在原生侧，见文件底部注释）=====
  static const String _iosAppId = 'oFRDL1zeYYAeL1Hp2zodL5';
  static const String _iosAppKey = '5SNBqLjw8p8dQSovw7bBP7';
  static const String _iosAppSecret = 'JJvt0BkBL48KNxD0EmCzt4';

  /// App 启动后调用（首帧之后，不阻塞冷启动）。
  Future<void> init() async {
    if (!enabled || _inited) return;
    // Web 无 getuiflut 原生实现，调用必抛 MissingPluginException
    if (kIsWeb) return;
    // x86 模拟器跳过（与主 App 百川跳过策略一致，避免无谓的通道报错）
    if (await _isX86Emulator()) return;

    _inited = true;
    _registerHandlers();

    try {
      if (defaultTargetPlatformIsIOS) {
        _gt.startSdk(
          appId: _iosAppId,
          appKey: _iosAppKey,
          appSecret: _iosAppSecret,
        );
      } else {
        // Android / HarmonyOS：凭证走原生 manifestPlaceholders / module.json5
        _gt.initGetuiSdk;
      }
    } catch (e, s) {
      ClientReport.instance.reportError('push_init_fail:$e', s);
    }
  }

  bool get defaultTargetPlatformIsIOS =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  /// 通过原生诊断信息判断是否 x86 模拟器（复用已有通道，不新增原生代码）。
  Future<bool> _isX86Emulator() async {
    try {
      final info = await const MethodChannel('haowuanli/app_update')
          .invokeMethod<Map<dynamic, dynamic>>('getDiagnostics');
      final sdk = info?['sdk']?.toString() ?? '';
      return sdk.toLowerCase().contains('x86');
    } catch (_) {
      return false;
    }
  }

  /// 把个推 CID 上报到我们后端,后台才能按 CID 定向推送。
  Future<void> _bindCidToServer(String cid) async {
    try {
      final base = ClientReport.baseUrlResolver?.call();
      if (base == null || base.isEmpty) return;
      final report = ClientReport.instance;
      await Dio(BaseOptions(
        baseUrl: base,
        connectTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 8),
      )).post('/api/push/bind', data: {
        'cid': cid,
        'deviceId': report.deviceId,
        'platform': defaultTargetPlatformIsIOS
            ? 'ios'
            : (defaultTargetPlatform == TargetPlatform.android
                ? 'android'
                : 'harmony'),
        'appVersion': report.appVersion,
      });
    } catch (e) {
      // 上报失败不影响推送接收,下次启动 CID 回调会再次触发
      ClientReport.instance.reportError('push_bind_fail:$e', StackTrace.empty);
    }
  }

  void _registerHandlers() {
    // 17 个回调全为 required，未用到的给空实现。
    Future<dynamic> noop(String e) async {}
    Future<dynamic> noopMap(Map<String, dynamic> e) async {}

    _gt.addEventHandler(
      onReceiveClientId: (String cid) async {
        clientId = cid;
        ClientReport.instance.perf('push_cid_received', 1);
        await _bindCidToServer(cid);
      },
      onReceiveOnlineState: (String state) async {},
      onRegisterDeviceToken: (String token) async {},
      onReceivePayload: (Map<String, dynamic> msg) async {
        // 透传消息：APP 在前台时收到，不弹通知，按协议处理跳转
        _handlePayload(msg);
      },
      onNotificationMessageArrived: (Map<String, dynamic> msg) async {},
      onNotificationMessageClicked: (Map<String, dynamic> msg) async {
        // Android/鸿蒙 点击通知
        _handlePayload(msg);
      },
      onReceiveNotificationResponse: (Map<String, dynamic> msg) async {
        // iOS 点击通知
        _handlePayload(msg);
      },
      onTransmitUserMessageReceive: noopMap,
      onAppLinkPayload: noop,
      onPushModeResult: noopMap,
      onSetTagResult: noopMap,
      onAliasResult: noopMap,
      onQueryTagResult: noopMap,
      onWillPresentNotification: noopMap,
      onOpenSettingsForNotification: noopMap,
      onGrantAuthorization: noop,
      onLiveActivityResult: noopMap,
      onRegisterPushToStartTokenResult: noopMap,
    );
  }

  /// 解析推送 payload 并跳转。后端下发格式见类注释。
  void _handlePayload(Map<String, dynamic> msg) {
    try {
      // 个推通知点击回调里业务数据在 payload 字段
      Object? raw = msg['payload'];
      if (raw == null) {
        // 部分回调直接把业务字段摊平在最外层
        if (msg.containsKey('route') ||
            msg.containsKey('goodsId') ||
            msg.containsKey('url')) {
          raw = msg;
        }
      }
      String? payload = raw?.toString();
      // payload 常是 JSON 字符串
      if (payload != null &&
          payload.startsWith('{') &&
          payload.endsWith('}')) {
        try {
          final decoded = jsonDecode(payload) as Map<String, dynamic>;
          _routeByPayload(decoded);
          return;
        } catch (_) {
          // 不是 JSON，按原始字符串处理
        }
      }
      if (payload != null && payload.isNotEmpty) {
        _routeByPayload({'url': payload});
      }
    } catch (e, s) {
      ClientReport.instance.reportError('push_payload_fail:$e', s);
    }
  }

  void _routeByPayload(Map<String, dynamic> data) {
    final route = data['route']?.toString();
    final goodsId = data['goodsId']?.toString();
    final url = data['url']?.toString();

    if (route != null && route.isNotEmpty) {
      routers.go(route.startsWith('/') ? route : '/$route');
      return;
    }
    if (goodsId != null && goodsId.isNotEmpty) {
      routers.go('/goods?goodsId=${Uri.encodeQueryComponent(goodsId)}');
      return;
    }
    if (url != null && url.isNotEmpty) {
      routers.go('/webview?url=${Uri.encodeQueryComponent(url)}');
    }
  }
}
