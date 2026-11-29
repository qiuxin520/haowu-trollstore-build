part of '../index.dart';

/// App 内更新:检查版本 -> 下载 APK -> 调起系统安装程序
///
/// 后台"版本发布"里上传新 APK 并填好版本号后,老版本 App 启动会收到提示,
/// 用户点一下就能装在原位置(不用卸载重装,前提是同一个签名 keystore)。
class AppUpdateManager {
  static const MethodChannel _channel = MethodChannel('haowuanli/app_update');

  ///正在弹窗时避免重复弹(启动检查和设置页手动检查可能同时触发)
  static bool _showing = false;

  ///当前 App 版本号,如 3.5.0
  static Future<String> currentVersion() async {
    try {
      final pkg = await PackageInfo.fromPlatform();
      return pkg.version;
    } catch (_) {
      return '';
    }
  }

  ///启动时静默检查:只有真的有新版本才弹窗,网络失败/没配版本一律静默
  static Future<void> checkOnStart(BuildContext context) async {
    final info = await _fetch();
    if (info == null || !info.canDownload) return;
    if (!context.mounted) return;
    await _show(context, info);
  }

  ///设置页手动检查:无论是否最新都给出反馈
  static Future<void> checkManual(BuildContext context) async {
    final version = await currentVersion();
    if (version.isEmpty) {
      toast('当前环境不支持检查更新');
      return;
    }
    final info = await _fetch();
    if (info == null || !info.canDownload) {
      toast('当前已是最新版本 v$version');
      return;
    }
    if (!context.mounted) return;
    await _show(context, info);
  }

  ///鸿蒙版下载页(系统不允许三方 App 自行安装 HAP，只能跳下载页让用户手动装)
  static const String harmonyDownloadPage =
      'https://qiuxin520.github.io/haowu-anli/harmony.html';

  ///是否鸿蒙平台(用名字比较以兼容标准 Flutter 与鸿蒙 fork 两套 SDK)
  static bool get isHarmony => defaultTargetPlatform.name == 'ohos';

  ///当前更新检测使用的后台平台标识
  static String get platform => isHarmony ? 'harmony' : 'android';

  static Future<AppReleaseInfo?> _fetch() async {
    if (kIsWeb) return null;
    // 仅安卓与鸿蒙参与更新检测；其余平台跳过
    if (!isHarmony && !Platform.isAndroid) return null;
    final version = await currentVersion();
    if (version.isEmpty) return null;
    final info = await MyNewApiByAppRelease.check(version, platform: platform);
    return info.latestVersion.isEmpty ? null : info;
  }

  ///打开鸿蒙版下载页(外部浏览器)
  static Future<void> openHarmonyDownloadPage() async {
    try {
      await launchUrl(Uri.parse(harmonyDownloadPage),
          mode: LaunchMode.externalApplication);
    } catch (_) {
      toast('打开下载页失败,请手动访问 $harmonyDownloadPage');
    }
  }

  static Future<void> _show(BuildContext context, AppReleaseInfo info) async {
    if (_showing) return;
    _showing = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: !info.forceUpdate,
        builder: (_) => AppUpdateDialog(info: info),
      );
    } finally {
      _showing = false;
    }
  }

  ///调起系统安装界面;返回 false 表示缺"安装未知应用"权限(已自动跳到授权页)
  static Future<bool> installApk(String path) async {
    try {
      final ok = await _channel.invokeMethod<bool>('installApk', {'path': path});
      return ok == true;
    } on PlatformException catch (e) {
      toast(e.message ?? '安装失败,请重试');
      return false;
    } on MissingPluginException {
      toast('当前平台不支持直接安装,请在设置里手动升级');
      return false;
    }
  }

  ///是否已经获得"安装未知应用"权限
  static Future<bool> canInstallPackages() async {
    if (kIsWeb || isHarmony) return true;
    try {
      final ok = await _channel.invokeMethod<bool>('canInstallPackages');
      return ok == true;
    } catch (_) {
      // 老版本原生未实现该方法时按"有权限"处理,仍走 installApk 内部兜底
      return true;
    }
  }

  ///打开系统的"安装未知应用"授权页
  static Future<void> openInstallPermission() async {
    try {
      await _channel.invokeMethod('openInstallPermissionSetting');
    } catch (_) {}
  }

  ///APP内更新:下载到应用缓存目录,下载完直接调起系统安装(不切后台、不依赖通知栏)。
  static Future<String> downloadApk(
    AppReleaseInfo info,
    void Function(int received, int total)? onProgress,
  ) async {
    final dir = await getTemporaryDirectory();
    final fileName = 'haowuanli_${info.latestVersion}.apk';
    final savePath = '${dir.path}${Platform.pathSeparator}$fileName';
    // 已经下载过同版本且文件还在 -> 直接复用,避免重复下
    final cached = File(savePath);
    if (await cached.exists() && await cached.length() > 0) return savePath;
    final dio = Dio();
    await dio.download(
      info.resolvedDownloadUrl,
      savePath,
      onReceiveProgress: onProgress,
      options: Options(receiveTimeout: const Duration(seconds: 60)),
    );
    return savePath;
  }
}

///新版本弹窗(展示更新说明 + 下载进度 + 立即安装)
class AppUpdateDialog extends StatefulWidget {
  final AppReleaseInfo info;

  const AppUpdateDialog({super.key, required this.info});

  @override
  State<AppUpdateDialog> createState() => _AppUpdateDialogState();
}

class _AppUpdateDialogState extends State<AppUpdateDialog>
    with WidgetsBindingObserver {
  bool _downloading = false;
  double _progress = 0; // 0~1
  String _status = '';
  String? _apkPath;

  ///正在等用户到系统设置里授权"安装未知应用"
  bool _waitingPermission = false;

  ///自动跳授权页次数,超过后不再反复跳转,改为提示用户手动操作
  int _permissionAttempts = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  ///从系统授权页返回时自动继续安装(超过次数则需要用户再点一次按钮)
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (!_waitingPermission || _apkPath == null) return;
    if (_permissionAttempts > 2 || !mounted) return;
    _waitingPermission = false;
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) _tryInstall();
    });
  }

  ///APP内下载:下载完直接调起安装,不切后台、不依赖通知栏
  Future<void> _startDownload() async {
    _permissionAttempts = 0;
    setState(() {
      _downloading = true;
      _progress = 0;
      _status = '正在连接…';
    });
    try {
      final path = await AppUpdateManager.downloadApk(widget.info, (received, total) {
        if (!mounted) return;
        setState(() {
          _progress = total > 0 ? received / total : 0;
          _status = total > 0
              ? '下载中 ${(received / total * 100).toStringAsFixed(0)}%'
              : '下载中 ${(received / 1024 / 1024).toStringAsFixed(1)} MB';
        });
      });
      if (!mounted) return;
      _apkPath = path;
      await _tryInstall();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _status = '下载失败,请检查网络后重试';
      });
    }
  }

  ///先确认"安装未知应用"权限再拉起安装,避免授权返回后弹窗消失且不再继续
  Future<void> _tryInstall() async {
    final path = _apkPath;
    if (path == null) return;
    if (mounted) {
      setState(() {
        _downloading = true;
        _progress = 1;
        _status = '准备安装…';
      });
    }
    if (!await AppUpdateManager.canInstallPackages()) {
      _waitingPermission = true;
      _permissionAttempts++;
      if (mounted) {
        setState(() {
          _downloading = false;
          _status = _permissionAttempts > 2
              ? '请到系统设置 → 应用管理 → 安装未知应用 中允许本应用安装,再点下方按钮重试'
              : '请在系统设置中允许"安装未知应用",返回后会自动继续安装';
        });
      }
      if (_permissionAttempts <= 2) await AppUpdateManager.openInstallPermission();
      return;
    }
    final ok = await AppUpdateManager.installApk(path);
    if (ok) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    // 即便检查过权限仍可能拉起失败(部分 ROM 拦截),弹窗保留并等待授权返回重试
    _waitingPermission = true;
    _permissionAttempts++;
    if (mounted) {
      setState(() {
        _downloading = false;
        _status = '安装未成功,请允许安装未知应用后再点一次按钮';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = widget.info;
    final lines = info.changelogLines;
    return PopScope(
      canPop: !info.forceUpdate && !_downloading,
      child: AlertDialog(
        title: Text('发现新版本 v${info.latestVersion}'),
        content: SizedBox(
          width: 320,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                [
                  '当前版本 v${info.currentVersion}',
                  if (info.sizeText.isNotEmpty) '安装包 ${info.sizeText}',
                  if (info.publishTime.isNotEmpty) info.publishTime,
                ].join(' · '),
                style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
              ),
              const SizedBox(height: 12),
              if (lines.isEmpty)
                const Text('优化体验,修复已知问题')
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 200),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final line in lines)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('• '),
                                Expanded(
                                  child: Text(
                                    line,
                                    style: const TextStyle(fontSize: 13, height: 1.4),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              if (_status.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  _status,
                  style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
                ),
                if (_downloading) ...[
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: _progress > 0 ? _progress : null,
                    minHeight: 6,
                    backgroundColor: Theme.of(context).dividerColor.withValues(alpha: 0.3),
                  ),
                ],
              ],
              if (info.forceUpdate) ...[
                const SizedBox(height: 12),
                Text(
                  '此版本为必须更新,更新后才能继续使用',
                  style: TextStyle(fontSize: 12, color: Colors.redAccent),
                ),
              ],
            ],
          ),
        ),
        actions: [
          if (!info.forceUpdate && !_downloading)
            TextButton(
              onPressed: () => context.pop(),
              child: const Text('以后再说'),
            ),
          if (AppUpdateManager.isHarmony)
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                AppUpdateManager.openHarmonyDownloadPage();
              },
              child: const Text('前往下载页'),
            )
          else
            ElevatedButton(
              onPressed: _downloading ? null : _startDownload,
              child: Text(_downloading ? '更新中…' : '立即更新'),
            ),
        ],
      ),
    );
  }
}
