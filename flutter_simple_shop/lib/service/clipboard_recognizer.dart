import 'package:dd_js_util/model/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../api/new/part.dart';
import '../index.dart';
import 'taobao_launcher.dart';

///剪贴板淘系内容识别(大淘客淘系万能解析)
///
///用户在微信/淘宝等 App 复制了淘口令或商品链接后打开本应用时:
///读取剪贴板 → 正则匹配淘系特征 → 调用大淘客解析接口(tb-parse-content)
///→ 弹出商品卡片,点击直接进入商品详情页(复用 goodsDetail 路由,
///转链归到本应用的推广位,下单佣金归属不变)。
class ClipboardRecognizer {
  ClipboardRecognizer._();

  ///本次会话是否已检查过(每次启动最多识别一次,避免反复打扰)
  static bool _checkedThisSession = false;

  ///上次提示过的剪贴板原文(回前台时内容没变就不重复提示)
  static String _lastPromptedText = '';

  ///淘口令:兼容多种新版格式
  ///旧版紧凑:￥RYpU6V44RVB￥
  ///新版两段式:18￥ CZ028 RYpU6V44RVB￥ / ￥CZ3457abcdefghijk￥(场景码+口令体)
  ///emoji 分隔:7👈 CZ3457 eYvceXuFhZ1👉 / ₤xxxx₤
  static final RegExp _tklPattern = RegExp(
      r'[￥¥€$₤👈👉]\s*[0-9A-Za-z]{0,10}\s*[0-9A-Za-z]{8,15}\s*[￥¥€$₤👈👉]');

  ///括号版口令:(1TCq6Vnj5fB)/ HU9901 —— 括号内数字+口令体,斜杠后跟随机码
  static final RegExp _tklParenPattern =
      RegExp(r'[(（]\s*[0-9A-Za-z]{8,15}\s*[)）]\s*/\s*[0-9A-Za-z]{2,10}');

  ///新版淘口令:g~z ~【淘宝】https://e.tb.cn/h.xxxx?tk=xxxx MF937 「标题」
  ///口令码形如 MF937 / dHG46UIVG4U,无 ￥ 包裹,旧正则完全匹配不到
  static final RegExp _newTklPattern =
      RegExp(r'(tk=[A-Za-z0-9]{4,}|【淘宝】|点击链接直接打开)');

  ///淘系链接:淘宝/天猫商品页、优惠券二合一、短链、跳转链、活动会场
  ///注意:新版淘口令短链域名是 e.tb.cn(不是 m.tb.cn),必须一起匹配
  static final RegExp _taoUrlPattern = RegExp(
      r'(https?://)?((m|e)\.tb\.cn|tb\.cn|item\.taobao\.com|detail\.tmall\.com|h5\.m\.taobao\.com|uland\.taobao\.com|s\.click\.taobao\.com|tbk\.cn|taobao\.com|tmall\.com)[^\s，,。；、】]*');

  ///剪贴板内容是否值得送去解析
  static bool looksLikeTaobaoContent(String text) =>
      _tklPattern.hasMatch(text) ||
      _tklParenPattern.hasMatch(text) ||
      _newTklPattern.hasMatch(text) ||
      _taoUrlPattern.hasMatch(text);

  ///首页启动后调用:读取剪贴板自动识别(Web 端也尝试,失败则静默,靠搜索框粘贴兜底)
  static Future<void> checkAndPrompt(BuildContext context) async {
    if (_checkedThisSession) return;
    _checkedThisSession = true;
    await _detectAndPrompt(context);
  }

  ///App 回前台时的补充识别(用户可能在后台复制了新口令;只做静默检查,内容变化才提示)
  static Future<void> checkOnResumed(BuildContext context) async {
    //Web 没有 App 生命周期,由 didChangeAppLifecycleState 只在原生触发
    await _detectAndPrompt(context);
  }

  ///读取剪贴板 → 匹配淘系特征 → 解析商品 → 弹卡片
  static Future<void> _detectAndPrompt(BuildContext context) async {
    try {
      final text = await Clipboard.getData(Clipboard.kTextPlain)
          .then((value) => value?.text ?? '');
      if (text.isEmpty ||
          text == _lastPromptedText ||
          !looksLikeTaobaoContent(text)) {
        return;
      }
      await _parseAndPrompt(context, text);
    } catch (_) {
      //剪贴板识别是增值体验,读剪贴板失败/解析失败都静默跳过
    }
  }

  ///供搜索框粘贴调用:任意平台,传入文本直接解析弹卡片
  static Future<void> detectFromText(BuildContext context, String text) async {
    if (text.isEmpty || !looksLikeTaobaoContent(text)) return;
    if (text == _lastPromptedText) return;
    await _parseAndPrompt(context, text);
  }

  static Future<void> _parseAndPrompt(
      BuildContext context, String text) async {
    try {
      var goods = await MyNewApiByTbParseContent().request(
        RequestParams(
          showDefaultLoading: false,
          data: <String, dynamic>{'content': text},
        ),
      );
      if (!goods.hasGoods) return;
      //识别查券增强:万能解析只给商品id,没有价格。用同一个加密 goodsId
      //查大淘客单品详情,补全券后价/原价/券额/月销/店铺,弹窗直接展示。
      //详情失败不影响弹商品卡,价格留空兜底。
      if (goods.goodsId.isNotEmpty) {
        try {
          final detail = await MyNewApiByTbDetail()
              .request(RequestParams(
                showDefaultLoading: false,
                data: <String, dynamic>{'goodsId': goods.goodsId},
              ))
              .timeout(const Duration(seconds: 6));
          goods = goods.mergeDetail(detail);
        } catch (_) {
          //静默:详情接口异常时仍用解析结果弹卡片
        }
      }
      _lastPromptedText = text;
      if (!context.mounted) return;
      _showGoodsPrompt(context, goods);
    } catch (_) {
      //静默
    }
  }

  ///「查看详情」:直接用解析出的商品数据进应用内详情页,首屏秒开(不再提前
  ///探测大淘客详情接口,那是一次多余的慢网络请求);详情页面会在后台静默补全
  ///券链接和相似商品。库外商品也能正常渲染,绝不唤起淘宝。
  static Future<void> _viewDetail(
      BuildContext context, TbParseContentResult goods) async {
    if (!context.mounted) return;
    final extra = DetailExtra(
      product: goods.toProduct(),
      couponLink: goods.toCouponLink(),
    );
    context.push(pagerUtil.goodsDetail.routername, extra: extra);
  }

  ///「优惠购买」:先走服务端转链生成绑定本应用PID的优惠券/推广链接,再唤起淘宝。
  ///
  ///解析接口自带的 shortUrl/couponLongUrl 是上游(别人)的PID,打开只会落到通用
  ///「优惠券」页;必须像正常商品购买那样调 /api/hdk/convert 转链,拿到自己的
  ///券二合一链接,淘宝App里才会以「粉丝福利购」(商品+立即领券)形态打开。
  ///实测多数口令解析结果没有 couponSupered*(超级券)字段,因此不能依赖 fanLiLink。
  static Future<void> _buyViaTaobao(
      BuildContext context, TbParseContentResult goods) async {
    var link = '';
    try {
      final converted = await MyNewApiByHdkConvert().request(
        RequestParams(
          showDefaultLoading: false,
          data: <String, dynamic>{
            if (goods.detailLink.isNotEmpty) 'url': goods.detailLink,
            if (goods.goodsId.isNotEmpty) 'itemid': goods.goodsId,
            //解析接口走大淘客链路,转链平台保持一致
            'source': 'dtk',
          },
        ),
      );
      link = converted.url.isNotEmpty ? converted.url : converted.itemUrl;
    } catch (_) {
      //转链失败(商品失效/未配置PID/接口异常):回退到解析结果里的链接
    }
    if (link.isEmpty) {
      link = goods.fanLiLink.isNotEmpty
          ? goods.fanLiLink
          : (goods.couponLink.isNotEmpty
              ? goods.couponLink
              : (goods.shortUrl.isNotEmpty
                  ? goods.shortUrl
                  : goods.detailLink));
    }
    if (link.isNotEmpty) {
      final ok = await TaobaoLauncher.open(link);
      if (ok) return;
    }
    if (context.mounted) {
      final extra = DetailExtra(
        product: goods.toProduct(),
        couponLink: goods.toCouponLink(),
      );
      context.push(pagerUtil.goodsDetail.routername, extra: extra);
    }
  }

  ///弹出商品卡片(仿主流淘客App样式:橙色渐变头部+白底商品行+双按钮+底部圆形关闭)
  static void _showGoodsPrompt(
      BuildContext context, TbParseContentResult goods) {
    const pink = Color(0xFFFF2D55);
    showDialog(
      context: context,
      barrierColor: Colors.black54,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding:
            const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            //主卡片
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Material(
                color: Colors.white,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    //橙色渐变头部
                    Container(
                      width: double.maxFinite,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFFFF9A3C), Color(0xFFFF5252)],
                        ),
                      ),
                      child: Column(
                        children: [
                          const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.content_paste_search,
                                  color: Colors.white, size: 20),
                              SizedBox(width: 6),
                              Text('发现剪贴板商品',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 19,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 1)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text('已为你查到券后价，打开更划算',
                              style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.9),
                                  fontSize: 13)),
                        ],
                      ),
                    ),
                    //商品行:左图右文
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.network(
                              goods.pic,
                              width: 96,
                              height: 96,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                width: 96,
                                height: 96,
                                color: Colors.grey.shade200,
                                alignment: Alignment.center,
                                child: const Icon(Icons.image_outlined,
                                    size: 32, color: Colors.grey),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  goods.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 15,
                                      color: Colors.black87,
                                      height: 1.3),
                                ),
                                const SizedBox(height: 6),
                                //券后价:大淘客单品详情补全,和原价一起展示
                                if (goods.couponPrice > 0) ...[
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.baseline,
                                    textBaseline: TextBaseline.alphabetic,
                                    children: [
                                      const Text('券后',
                                          style: TextStyle(
                                              color: pink,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600)),
                                      const SizedBox(width: 3),
                                      Text(
                                          '¥${goods.couponPrice.toStringAsFixed(2)}',
                                          style: const TextStyle(
                                              color: pink,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 21)),
                                      if (goods.originalPrice >
                                          goods.couponPrice) ...[
                                        const SizedBox(width: 6),
                                        Text(
                                            '¥${goods.originalPrice.toStringAsFixed(2)}',
                                            style: const TextStyle(
                                                color: Colors.grey,
                                                fontSize: 11,
                                                decoration:
                                                    TextDecoration.lineThrough)),
                                      ],
                                    ],
                                  ),
                                ] else ...[
                                  const Text('券后价以页面为准',
                                      style: TextStyle(
                                          color: Colors.grey, fontSize: 12)),
                                ],
                                //券面额与门槛
                                if (goods.couponAmount > 0) ...[
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                            color: const Color(0xFFFFECEF),
                                            borderRadius:
                                                BorderRadius.circular(4)),
                                        child: Text(
                                            '券 ¥${goods.couponAmount.toStringAsFixed(0)}',
                                            style: const TextStyle(
                                                color: pink,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600)),
                                      ),
                                      if (goods.couponCondition.isNotEmpty) ...[
                                        const SizedBox(width: 6),
                                        Text('满${goods.couponCondition}可用',
                                            style: const TextStyle(
                                                color: Colors.grey,
                                                fontSize: 11)),
                                      ],
                                    ],
                                  ),
                                ],
                                //店铺与月销
                                if (goods.shopName.isNotEmpty ||
                                    goods.monthSales.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    [
                                      if (goods.shopName.isNotEmpty)
                                        goods.shopName,
                                      if (goods.monthSales.isNotEmpty)
                                        '月销${goods.monthSales}',
                                    ].join(' · '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: Colors.grey, fontSize: 11),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    //双按钮
                    Padding(
                      padding:
                          const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () {
                                Navigator.pop(dialogContext);
                                _viewDetail(context, goods);
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: pink,
                                side: const BorderSide(color: pink, width: 1.2),
                                shape: const StadiumBorder(),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 11),
                              ),
                              child: const Text('查看详情',
                                  style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600)),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xFFFF5E7E), pink],
                                ),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: TextButton(
                                onPressed: () {
                                  Navigator.pop(dialogContext);
                                  _buyViaTaobao(context, goods);
                                },
                                style: TextButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 11),
                                ),
                                child: const Text('优惠购买',
                                    style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            //卡片下方圆形关闭按钮
            const SizedBox(height: 18),
            GestureDetector(
              onTap: () => Navigator.pop(dialogContext),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.25),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white38, width: 1),
                ),
                child: const Icon(Icons.close, color: Colors.white, size: 22),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
