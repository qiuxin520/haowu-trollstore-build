part of 'part.dart';

///服务端发布的 App 版本信息(用于 App 内检查更新)
class AppReleaseInfo {
  ///是否有新版本
  final bool hasUpdate;

  ///App 当前版本(服务端回显)
  final String currentVersion;

  ///服务端最新版本
  final String latestVersion;

  ///安装包直链
  final String downloadUrl;

  ///安装包大小(字节)
  final int packageSize;

  ///更新说明(一行一条)
  final String changelog;

  ///是否强制更新
  final bool forceUpdate;

  ///发布时间
  final String publishTime;

  const AppReleaseInfo({
    this.hasUpdate = false,
    this.currentVersion = '',
    this.latestVersion = '',
    this.downloadUrl = '',
    this.packageSize = 0,
    this.changelog = '',
    this.forceUpdate = false,
    this.publishTime = '',
  });

  factory AppReleaseInfo.fromJson(Map<String, dynamic> json) => AppReleaseInfo(
        hasUpdate: json['hasUpdate'] == true,
        currentVersion: (json['currentVersion'] as String?) ?? '',
        latestVersion: (json['latestVersion'] as String?) ?? '',
        downloadUrl: (json['downloadUrl'] as String?) ?? '',
        packageSize: (json['packageSize'] as num?)?.toInt() ?? 0,
        changelog: (json['changelog'] as String?) ?? '',
        forceUpdate: json['forceUpdate'] == true,
        publishTime: (json['publishTime'] as String?) ?? '',
      );

  ///后台没配对外基地址时可能下发相对路径,这里补上服务端地址,保证手机能下载
  String get resolvedDownloadUrl {
    final url = downloadUrl.trim();
    if (url.isEmpty) return '';
    if (url.startsWith('http://') || url.startsWith('https://')) return url;
    final base = apiBaseUrl;
    return url.startsWith('/') ? '$base$url' : '$base/$url';
  }

  ///后台还没配下载地址时不算可更新
  bool get canDownload => hasUpdate && resolvedDownloadUrl.isNotEmpty;

  ///"12.6 MB"
  String get sizeText {
    if (packageSize <= 0) return '';
    final mb = packageSize / 1024 / 1024;
    if (mb >= 1) return '${mb.toStringAsFixed(1)} MB';
    final kb = packageSize / 1024;
    return '${kb.toStringAsFixed(0)} KB';
  }

  ///更新说明按行拆开,便于弹窗里逐条展示
  List<String> get changelogLines => changelog
      .split('\n')
      .map((e) => e.trim().replaceFirst(RegExp(r'^[-•·*]\s*'), ''))
      .where((e) => e.isNotEmpty)
      .toList();
}

///检查更新接口(/api/app-release/latest)
class MyNewApiByAppRelease extends MyBaseApi<AppReleaseInfo> {
  MyNewApiByAppRelease() : super('/api/app-release/latest');

  static const AppReleaseInfo none = AppReleaseInfo();

  ///静默检测:网络异常/后台没配版本都返回"无更新",不影响启动
  ///
  ///[platform] 传 'android' / 'harmony'，由调用方按当前平台决定。
  static Future<AppReleaseInfo> check(String versionName,
      {String platform = 'android'}) async {
    try {
      return await MyNewApiByAppRelease().request(RequestParams(
        showDefaultLoading: false,
        data: <String, dynamic>{
          'platform': platform,
          'versionName': versionName,
        },
      ));
    } catch (e) {
      return none;
    }
  }

  @override
  AppReleaseInfo covertToModel(DartTypeModel data, RequestParams param) {
    if (jsonFieldOf(data, 'data')
        case final Map<String, dynamic> map) {
      final info = AppReleaseInfo.fromJson(map);
      return info.latestVersion.isEmpty ? none : info;
    }
    return none;
  }
}
