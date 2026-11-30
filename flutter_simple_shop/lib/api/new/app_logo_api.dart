part of 'part.dart';

///首页左上角Logo配置项(服务端下发,后台管理可改文字/图片/头部颜色)
class AppLogoConfigItem {
  final String title;
  final String logoUrl;

  ///首页顶部头部颜色(hex,如 #FB2C50;空串用App默认红色渐变)
  final String headerColor;

  ///常用工具「QQ群」入口链接(后台可改;空串用默认群链接)
  final String qqGroupUrl;

  ///首页瀑布流「今日值得买」标题左侧图标url(后台可上传/填网址;空串用内置图标)
  final String sectionIconUrl;

  const AppLogoConfigItem({
    required this.title,
    required this.logoUrl,
    this.headerColor = '',
    this.qqGroupUrl = '',
    this.sectionIconUrl = '',
  });

  factory AppLogoConfigItem.fromJson(Map<String, dynamic> json) =>
      AppLogoConfigItem(
        title: (json['title'] as String?) ?? '',
        logoUrl: (json['logoUrl'] as String?) ?? '',
        headerColor: (json['headerColor'] as String?) ?? '',
        qqGroupUrl: (json['qqGroupUrl'] as String?) ?? '',
        sectionIconUrl: (json['sectionIconUrl'] as String?) ?? '',
      );

  bool get isDefault => title.isEmpty && logoUrl.isEmpty;

  ///头部自定义色是否为浅色(浅色背景要把 Logo/分类/引导条文字换成深色,否则看不清)。
  ///用相对亮度阈值判断:#F6F6F6 这类浅灰白约 0.9,默认红约 0.2。
  bool get isLightHeader {
    final c = headerColorValue;
    if (c == null) return false;
    return c.computeLuminance() > 0.6;
  }

  ///解析 hex 颜色(#RRGGBB / #AARRGGBB),失败返回 null
  Color? get headerColorValue {
    final raw = headerColor.trim();
    if (raw.isEmpty) return null;
    final hex = raw.replaceFirst('#', '').trim();
    final value = int.tryParse(hex, radix: 16);
    if (value == null) return null;
    if (hex.length == 6) return Color(0xFF000000 | value);
    if (hex.length == 8) return Color(value);
    return null;
  }
}

///获取首页Logo配置(公开接口,静态缓存一次)
class MyNewApiByAppLogo extends MyBaseApi<AppLogoConfigItem> {
  static AppLogoConfigItem? _cache;

  ///兜底配置:圆圈+"安利"文字
  static const AppLogoConfigItem fallback =
      AppLogoConfigItem(title: '安利', logoUrl: '');

  MyNewApiByAppLogo() : super('/api/app-logo');

  ///带缓存的获取,失败时返回兜底配置
  static Future<AppLogoConfigItem> loadConfig() async {
    final cached = _cache;
    if (cached != null) return cached;
    try {
      final item = await MyNewApiByAppLogo()
          .request(const RequestParams(showDefaultLoading: false));
      _cache = item;
      return item;
    } catch (e) {
      return fallback;
    }
  }

  @override
  AppLogoConfigItem covertToModel(DartTypeModel data, RequestParams param) {
    if (jsonFieldOf(data, 'data') case final Map<String, dynamic> map) {
      return AppLogoConfigItem.fromJson(map);
    }
    return fallback;
  }
}
