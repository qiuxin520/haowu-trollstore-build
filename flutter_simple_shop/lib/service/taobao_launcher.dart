import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// 淘宝 App 内「返回小把手」回跳 scheme。
/// 已注册在 AndroidManifest / iOS Info.plist 的 MainActivity / CFBundleURLTypes 上，
/// 同时作为链接 backUrl 参数值（官方文档允许自定义 scheme）。
const String kTaobaoBackScheme = 'haowuanli://back';

/// 是否淘宝系链接：商品页、券二合一页、s.click 短链、tb.cn 短链、店铺/会场页、taobao:// scheme。
/// 京东 / 拼多多 / 支付宝 / 普通网页一律返回 false，保持原有打开方式。
bool isTaobaoLink(String url) {
  final u = url.trim();
  if (u.isEmpty) return false;
  if (u.startsWith('taobao://') || u.startsWith('tmall://')) return true;
  final uri = Uri.tryParse(u);
  if (uri == null) return false;
  final host = uri.host.toLowerCase();
  if (host.isEmpty) {
    return u.contains('taobao.com') || u.contains('tmall.com');
  }
  return host.endsWith('taobao.com') ||
      host.endsWith('tmall.com') ||
      host.endsWith('tb.cn') ||
      host.endsWith('taobao.cn') ||
      host.endsWith('tmall.hk');
}

/// 给链接追加回跳参数（大小写两种都带，兼容淘宝不同版本页面）。
/// 只追加、不重新编码原链接，避免破坏券链里 e= 加密串与联盟签名。
String withTaobaoBackUrl(String link) {
  if (link.trim().isEmpty) return link;
  if (link.contains('backUrl=') || link.contains('backurl=')) return link;
  final sep = link.contains('?') ? '&' : '?';
  final back = Uri.encodeComponent(kTaobaoBackScheme);
  return '$link${sep}backUrl=$back&backurl=$back';
}

String _toTaobaoScheme(String link) {
  if (link.startsWith('https://')) return link.replaceFirst('https://', 'taobao://');
  if (link.startsWith('http://')) return link.replaceFirst('http://', 'taobao://');
  return link;
}

/// iOS 上淘宝 App 真正能识别的唤起地址（按成功率从高到低）。
///
/// 背景：淘宝在 iOS 只注册了 taobao / tbopen / tmall 三个 scheme，
/// 且对「淘客 h5 链接」(s.click.taobao.com / uland.taobao.com / 券二合一页)
/// 直接把 https 换成 taobao:// 是打不开的——淘宝 App 不认这种裸 host。
/// 正确做法是把整条 h5 链接 URL 编码后塞进官方 tbopen 容器页的 h5Url 参数，
/// 由容器页在淘宝内解析并落到商品/会场页。
///
/// 只有 item.taobao.com / detail.tmall.com 这类原生商品页，
/// 才可以直接用 taobao://<原域名路径> 的形式唤起。
List<String> iOSLaunchCandidates(String link) {
  final backLinked = withTaobaoBackUrl(link);
  final enc = Uri.encodeComponent(backLinked);
  final candidates = <String>[
    // ① taobao scheme + 官方 tbopen 容器页：h5 / 券链 / 短链成功率最高
    'taobao://m.taobao.com/tbopen/index.html?h5Url=$enc',
    // ② tbopen scheme（同一个容器页，某些淘宝版本只认 tbopen）
    'tbopen://m.taobao.com/tbopen/index.html?h5Url=$enc',
  ];
  // ③ 原生商品/会场直链：把 https 换成 taobao://，淘宝能直接路由到原生页
  candidates.add(withTaobaoBackUrl(_toTaobaoScheme(link)));
  return candidates;
}

/// 全站唯一的「打开链接」入口。
///
/// 淘宝系链接在 Android 上优先走「百川电商 SDK openByUrl」（AlibcShowParams
/// Native + backUrl 返回小把手 + taoke pid 归单，SDK 保证小把手与佣金归单）；
/// SDK 失败/超时再逐级回退：原生显式包名唤端（Intent.ACTION_VIEW + setPackage
/// 淘宝/天猫）→ taobao:// scheme → https 外部打开 → 调用方的应用内 WebView。
/// iOS 侧没有原生桥接，走官方 tbopen 容器页（taobao:// 与 tbopen:// 两种 scheme
/// + 原生商品直链）逐级尝试，避免裸 https→taobao 替换导致淘宝 App 不认。
/// 非淘宝系（京东 / 拼多多 / 支付宝 / 普通网页）保持原有的外部打开行为。
class TaobaoLauncher {
  TaobaoLauncher._();

  static const MethodChannel _channel = MethodChannel('haowuanli/app_update');

  /// 最近一次打开的失败原因，设置页「关于好物安利」里可以看到并复制。
  static String lastError = '';

  /// 百川 SDK openByUrl 唤端（原生 openTaobao）。
  /// 返回 {ok: bool, reason: String}；Web / 非 Android 返回 null。
  static Future<Map<String, dynamic>?> _openByAlibc(String url) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      final res = await _channel
          .invokeMethod<dynamic>('openTaobao', {'url': url});
      if (res is Map) return Map<String, dynamic>.from(res);
    } catch (e) {
      lastError = '百川唤端异常: $e';
    }
    return null;
  }

  /// 原生显式包名唤端：直接把链接交给淘宝 / 天猫 App。
  /// 这是纯 Android 标准 API，作为百川 SDK 失败后的兜底。
  static Future<bool> _forceOpenTaobao(String url) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await _channel
              .invokeMethod<bool>('forceOpenTaobao', {'url': url}) ==
          true;
    } catch (e) {
      lastError = '原生唤端异常: $e';
      return false;
    }
  }

  /// 读取原生侧唤起诊断信息（百川 init/安全图/签名/淘宝是否安装等）。
  static Future<Map<String, dynamic>> diagnostics() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return {'platform': kIsWeb ? 'web' : defaultTargetPlatform.name};
    }
    try {
      final res = await _channel.invokeMethod<dynamic>('getDiagnostics');
      if (res is Map) return Map<String, dynamic>.from(res);
    } catch (e) {
      return {'error': e.toString()};
    }
    return {};
  }

  static Future<bool> open(String url) async {
    final link = url.trim();
    if (link.isEmpty) {
      lastError = '链接为空';
      return false;
    }

    // Web 预览：浏览器新标签打开，不参与原生逻辑
    if (kIsWeb) {
      try {
        return await launchUrl(Uri.parse(link), webOnlyWindowName: '_blank');
      } catch (e) {
        lastError = 'Web 打开失败: $e';
        return false;
      }
    }

    // 非淘宝系（京东 / 拼多多 / 支付宝 / 普通网页 / APK 下载）：保持原有外部打开行为
    if (!isTaobaoLink(link)) {
      try {
        return await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
      } catch (e) {
        lastError = '外部打开失败: $e';
        return false;
      }
    }

    // ① 百川 SDK openByUrl：返回小把手（backUrl）与佣金归单（pid）由 SDK 保证
    if (defaultTargetPlatform == TargetPlatform.android) {
      final res = await _openByAlibc(link);
      if (res != null && res['ok'] == true) {
        lastError = '';
        return true;
      }
      if (res != null) {
        lastError = '百川唤端未成功(${res['reason']})，尝试原生兜底';
      }
    }

    // ② 原生显式包名唤端：绕过 url_launcher 的 canLaunchUrl 机型差异，
    // 直接把链接交给淘宝 / 天猫 App
    if (defaultTargetPlatform == TargetPlatform.android) {
      if (await _forceOpenTaobao(link)) {
        return true;
      }
    }

    // ③ iOS：按淘宝真正能识别的格式逐个尝试（tbopen 容器页优先）。
    //    白名单 taobao/tbopen/tmall 已在 Info.plist 声明，可直接检测+拉起。
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      for (final scheme in iOSLaunchCandidates(link)) {
        final uri = Uri.parse(scheme);
        try {
          if (await canLaunchUrl(uri) &&
              await launchUrl(uri,
                  mode: LaunchMode.externalNonBrowserApplication)) {
            lastError = 'iOS 已唤起淘宝 (${uri.scheme})';
            return true;
          }
        } catch (e) {
          lastError = 'iOS scheme 唤端失败: $e';
        }
      }
    }

    // ④ Android：taobao:// scheme 直接唤端（带 backUrl，淘宝部分版本会显示小把手）
    final scheme = withTaobaoBackUrl(_toTaobaoScheme(link));
    try {
      if (await launchUrl(Uri.parse(scheme),
          mode: LaunchMode.externalNonBrowserApplication)) {
        lastError = '已用 scheme 唤端';
        return true;
      }
    } catch (e) {
      lastError = 'scheme 唤端失败: $e';
    }

    // ④ https 外部打开：淘宝注册了 App Links 时仍会被淘宝接管
    try {
      if (await launchUrl(Uri.parse(withTaobaoBackUrl(link)),
          mode: LaunchMode.externalApplication)) {
        lastError = '已用 https 外部打开';
        return true;
      }
    } catch (e) {
      lastError = 'https 打开失败: $e';
    }
    return false;
  }

  /// 外卖活动链接直接跳对应 App（美团 / 饿了么·淘宝闪购）。
  ///
  /// - Web：新标签打开（浏览器环境无法唤起原生 App）
  /// - Android：走原生显式包名唤端，把带 CPS 推广参数的链接直接交给
  ///   美团 / 饿了么 App；未安装时返回 false，由调用方降级到浏览器
  /// - iOS：用 imeituan:// / eleme:// scheme 尝试拉起，失败降级
  ///
  /// [platform] 'mt'=美团，其他=饿了么/淘宝闪购。
  /// 返回是否成功唤起原生 App（Web 恒视为已处理）。
  static Future<bool> openTakeoutApp(String url, String platform) async {
    final link = url.trim();
    if (link.isEmpty) {
      lastError = '链接为空';
      return false;
    }
    if (kIsWeb) {
      try {
        return await launchUrl(Uri.parse(link), webOnlyWindowName: '_blank');
      } catch (e) {
        lastError = 'Web 打开失败: $e';
        return false;
      }
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        final ok = await _channel.invokeMethod<bool>('forceOpenTakeout', {
              'url': link,
              'platform': platform,
            }) ??
            false;
        if (ok) {
          lastError = '';
          return true;
        }
        lastError = '未检测到已安装的美团/饿了么 App，已用浏览器打开';
      } catch (e) {
        lastError = '外卖唤端异常: $e';
      }
      // 降级：浏览器打开（H5 页仍会尝试唤起 App）
      try {
        return await launchUrl(Uri.parse(link),
            mode: LaunchMode.externalApplication);
      } catch (e) {
        lastError = '浏览器打开失败: $e';
        return false;
      }
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final schemes = platform == 'mt'
          ? ['imeituan://', 'meituan://']
          : ['eleme://'];
      for (final s in schemes) {
        try {
          final uri = Uri.parse(s);
          if (await canLaunchUrl(uri) &&
              await launchUrl(uri,
                  mode: LaunchMode.externalNonBrowserApplication)) {
            lastError = '';
            return true;
          }
        } catch (_) {}
      }
      // iOS 降级：https 通用链接（配置了 Universal Link 会被 App 接管）
      try {
        return await launchUrl(Uri.parse(link),
            mode: LaunchMode.externalApplication);
      } catch (e) {
        lastError = 'iOS 打开失败: $e';
        return false;
      }
    }
    return false;
  }

  /// 淘口令场景：只需唤起淘宝 App 首页，剪贴板口令由淘宝自动识别。
  static Future<bool> openHome() => open('https://m.taobao.com/');
}
