import 'dart:convert';

import 'package:url_launcher/url_launcher.dart';

/// 转链回调：传入平台原始链接（如 https://item.jd.com/{加密id}.html），
/// 返回服务端转链后的真实推广链接；返回空表示转链失败。
/// [convertKey] 为平台加密转链标识：拼多多=goods_sign、唯品会=goodsid，京东可忽略。
typedef LinkResolver = Future<String> Function(String originalUrl, {String convertKey});

/// 非淘宝系商品卡唤端：京东 / 拼多多 / 唯品会。
///
/// 分平台策略（依据好单库数据特性实测）：
/// - 京东：skuid 是加密串，既不能拼 item.jd.com 也不能拼 scheme；先用服务端转成
///   u.jd.com 短链，再交给京东 App；唤起失败则用浏览器打开该短链（后端已修复频控）。
/// - 拼多多：goods_id 是纯数字，优先唤起 App，失败打开 m.yangkeduo.com 真实商品页。
/// - 唯品会：goodsid 必须配 brandid，优先唤起 App，失败打开后端下发的 itemurl 真实页。
///
/// 浏览器兜底顺序：系统浏览器 → App 内 WebView。只要能打开真实 H5 就返回 true，
/// 绝不再静默落回淘宝风格的商品详情模板。
class PlatformAppLauncher {
  const PlatformAppLauncher._();

  /// [realLink] 为后端聚合结果下发的平台真实商品链接（唯品会 itemurl / 拼多多 H5）。
  /// [convertKey] 为转链加密标识（拼多多 goods_sign / 唯品会 goodsid）。
  /// 返回 true 表示已在外部（App 或浏览器）打开；false 表示调用方应走 App 内详情渲染。
  static Future<bool> open(
    String platform,
    String goodsId, {
    String realLink = '',
    String convertKey = '',
    LinkResolver? linkResolver,
  }) async {
    final id = goodsId.trim();
    final p = platform.trim().toLowerCase();

    // 京东：加密 skuid 无法拼 scheme，先用服务端转链拿 u.jd.com 短链，
    // 再通过京东通用 scheme 把短链交给 App 内部打开。
    // 唤起 App 失败时用浏览器打开该短链——后端修正 material_id 后，短链在
    // 手机浏览器里也已实测正常落地 item.m.jd.com 真实商品页（不再频控）。
    if (p == 'jd' && linkResolver != null && id.isNotEmpty) {
      String short = '';
      try {
        short = (await linkResolver('https://item.jd.com/$id.html')).trim();
      } catch (_) {}
      if (short.isNotEmpty) {
        final stripped = short.replaceFirst(RegExp(r'^https?://'), '');
        final params = Uri.encodeComponent(jsonEncode(<String, dynamic>{
          'category': 'jump',
          'des': 'getCoupon',
          'url': stripped,
        }));
        for (final scheme in <String>[
          'openapp.jdmobile://virtual?params=$params',
          'openjd://virtual?params=$params',
        ]) {
          try {
            final uri = Uri.parse(scheme);
            if (await canLaunchUrl(uri)) {
              final launched =
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
              if (launched) return true;
            }
          } catch (_) {}
        }
        // 没装京东 App：浏览器打开真实商品短链（不频控），不再落进淘宝详情页模板。
        final web = short.startsWith('http') ? short : 'https://$short';
        return await _openBrowser(web);
      }
      // 转链失败：没有可用链接，交给调用方兜底。
      return false;
    }

    // 拼多多/唯品会：先走服务端转链拿「带自己PID的推广短链」,这是佣金归单的关键。
    // 转链短链(p.pinduoduo.com / t.vip.com)在手机上会自动唤起对应App并携带推广参数;
    // 直接在代码里拼的原始 scheme 不带PID,下单不算佣金,所以只在转链失败时才用它兜底。
    String promoLink = '';
    if ((p == 'pdd' || p == 'vip') && linkResolver != null) {
      final src = realLink.trim().isNotEmpty
          ? realLink.trim()
          : _fallbackWebUrl(p, id);
      if (src.isNotEmpty) {
        try {
          promoLink = (await linkResolver(src, convertKey: convertKey)).trim();
        } catch (_) {}
      }
    }
    final openLink = promoLink.startsWith('http') ? promoLink : '';

    // 有推广短链就直接用浏览器打开（短链会自动唤起App并带佣金），不落进淘宝详情页模板。
    if (openLink.isNotEmpty) {
      return await _openBrowser(openLink);
    }

    // 转链失败：尝试用原始 scheme 唤起对应 App（不带佣金，但至少能打开商品）。
    if (p != 'jd') {
      for (final scheme in _buildSchemes(p, id)) {
        try {
          final uri = Uri.parse(scheme);
          if (await canLaunchUrl(uri)) {
            final launched =
                await launchUrl(uri, mode: LaunchMode.externalApplication);
            if (launched) return true;
          }
        } catch (_) {
          // 继续尝试下一个候选 scheme
        }
      }
    }

    // 未唤起 App：用后端下发的真实链接走浏览器兜底（不落进淘宝详情页模板）。
    switch (p) {
      case 'jd':
      case 'pdd':
      case 'vip':
        // 有后端下发的真实链接就直接打开；没有时按平台拼一个可用的 H5 兜底地址。
        final web = realLink.trim().isNotEmpty
            ? realLink.trim()
            : _fallbackWebUrl(p, id);
        if (web.isEmpty) return false;
        return await _openBrowser(web);
      default:
        return false;
    }
  }

  /// 唤起 App 失败、后端又没下发真实链接时的最后兜底地址。
  /// 唯品会 goodsid 单独不足以拼出商品页（需 brandid），退而求其次打开站内搜索页，
  /// 至少让用户落在唯品会 H5 而不是淘宝详情模板。
  static String _fallbackWebUrl(String platform, String id) {
    switch (platform) {
      case 'pdd':
        return RegExp(r'^\d+$').hasMatch(id)
            ? 'https://mobile.yangkeduo.com/goods.html?goods_id=$id'
            : '';
      case 'vip':
        return id.isNotEmpty
            ? 'https://category.vip.com/suggest.php?keyword=${Uri.encodeComponent(id)}'
            : '';
      default:
        return '';
    }
  }

  /// 浏览器兜底：优先系统浏览器，失败降级到 App 内 WebView。
  /// 返回 true 表示真实 H5 已被打开，调用方不应再进应用内商品详情模板。
  static Future<bool> _openBrowser(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || !uri.hasScheme) return false;
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        return true;
      }
    } catch (_) {
      // 继续尝试 App 内 WebView
    }
    try {
      return await launchUrl(uri, mode: LaunchMode.inAppWebView);
    } catch (_) {
      return false;
    }
  }

  /// 用「已转链好的京东短链」直接唤起京东 App。
  /// 线报页/小编推荐等场景在 hdkOpenUrl 里已经调服务端转好链,无需再走 linkResolver 重复转链。
  /// 返回 true 表示已唤起京东 App;false 表示未安装或唤起失败,调用方可用应用内 WebView 打开该短链
  /// (后端修复后短链落地真实商品页,不再频控)。
  static Future<bool> openJdShortLink(String shortUrl) async {
    final stripped = shortUrl.trim().replaceFirst(RegExp(r'^https?://'), '');
    if (stripped.isEmpty) return false;
    final params = Uri.encodeComponent(jsonEncode(<String, dynamic>{
      'category': 'jump',
      'des': 'getCoupon',
      'url': stripped,
    }));
    for (final scheme in <String>[
      'openapp.jdmobile://virtual?params=$params',
      'openjd://virtual?params=$params',
    ]) {
      try {
        final uri = Uri.parse(scheme);
        if (await canLaunchUrl(uri)) {
          final launched =
              await launchUrl(uri, mode: LaunchMode.externalApplication);
          if (launched) return true;
        }
      } catch (_) {}
    }
    return false;
  }

  /// 判断一个链接是否为京东域名(短链/推广链/商品页),用于 hdkOpenUrl 分流。
  static bool isJdLink(String url) {
    final u = url.toLowerCase();
    return u.contains('jd.com') ||
        u.contains('jd.hk') ||
        u.contains('union-click.jd.com') ||
        u.contains('3.cn') ||
        u.contains('jdc?');
  }

  /// 是否由该服务接管点击（淘宝/天猫继续走原有详情链路）
  static bool shouldTakeOver(String platform) {
    switch (platform.trim().toLowerCase()) {
      case 'jd':
      case 'pdd':
      case 'vip':
        return true;
      default:
        return false;
    }
  }

  /// 京东是否需要"唤起失败后 App 内渲染"：是（频控死结，不跳浏览器）。
  static bool shouldRenderInAppOnFail(String platform) =>
      platform.trim().toLowerCase() == 'jd';

  static List<String> _buildSchemes(String platform, String id) {
    switch (platform) {
      case 'pdd':
        final gid = Uri.encodeComponent(id);
        return <String>[
          'pinduoduo://com.xunmeng.pinduoduo/goods_detail.html?goods_id=$gid',
          'pinduoduo://com.xunmeng.pinduoduo/duo_coupon_landing.html?goods_id=$gid',
          'pinduoduo://goods_detail?goods_id=$gid',
        ];
      case 'vip':
        final vid = Uri.encodeComponent(id);
        return <String>[
          'vipshop://showGoodsDetail?pid=$vid&goodsId=$vid&goodsType=1&tra_from=tra%3Ahaowuanli',
          'vipshop://showGoodsDetail?goodsId=$vid',
        ];
      default:
        return const <String>[];
    }
  }
}
