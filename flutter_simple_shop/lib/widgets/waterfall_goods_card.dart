part of 'index.dart';

// 瀑布流商品卡片（参考站 wap 同款紧凑卡片，对齐截图图2）
// 商品图 → [绿色店铺标]单行标题 → 券后¥价(红大字)+划线原价 → 已售X
class WaterfallGoodsCard extends ConsumerWidget {
  final Product product;

  /// 自定义点击行为(不传则走默认:用大淘客数字id进详情接口)
  final VoidCallback? onTap;

  ///手动指定的线报到手价；不传时自动按商品匹配全局线报池。
  final double? xianbaoPrice;

  const WaterfallGoodsCard(this.product,
      {super.key, this.onTap, this.xianbaoPrice});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    //APP 内所有用到这张卡的地方都自动显示线报价格（首页/分类/详情推荐/收藏等）。
    final matchedXianbaoPrice = xianbaoPrice ??
        (() {
          final entries = ref.watch(homeXianbaoPriceEntriesProvider).maybeWhen(
                data: (v) => v,
                orElse: () => const <XianbaoPriceEntry>[],
              );
          final xb = matchXianbaoPrice(product, entries);
          if (xb == null) return null;
          //线报价不低于大淘客券后价时回退原价，不让线报覆盖反而更贵。
          final p = pickClosestXianbaoPrice(
            xb.prices,
            product.originalPrice,
            dtkPrice: product.actualPrice,
          );
          return p > 0 ? p : null;
        })();
    //线报价 ≥ 大淘客券后价时无优势，回退原价显示。
    final effectiveXianbaoPrice = matchedXianbaoPrice != null &&
            matchedXianbaoPrice > 0 &&
            product.actualPrice > 0 &&
            matchedXianbaoPrice >= product.actualPrice
        ? null
        : matchedXianbaoPrice;
    final hasXianbaoPrice =
        effectiveXianbaoPrice != null && effectiveXianbaoPrice > 0;
    final displayPrice =
        hasXianbaoPrice ? effectiveXianbaoPrice : product.actualPrice;
    return GestureDetector(
      onTap: onTap ??
          () {
            //预传已加载的商品数据,详情页首屏直接渲染(秒开),后台静默补全券链接
            NavigatorUtil.gotoGoodsDetailWithExtra(
              context,
              DetailExtra(product: product),
            );
          },
      child: Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _image(),
                const SizedBox(height: 8),

                // 第一行：绿色店铺标 + 单行标题（超出省略）
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      PlatformMiniIcon(
                        ProductPlatformRegistry.platformOf(
                            product.goodsId, product.title, product.mainPic),
                        size: 16,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          product.dtitle.isNotEmpty
                              ? product.dtitle
                              : product.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: context.isDarkModel
                                ? Colors.white
                                : const Color(0xFF333333),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),

                // 第二行：券后 ¥价(红大字) + 划线原价
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        hasXianbaoPrice ? '线报' : '券后',
                        style: const TextStyle(
                            fontSize: 11, color: Color(0xFF666666)),
                      ),
                      const SizedBox(width: 2),
                      const Text('¥',
                          style: TextStyle(
                              color: Color(0xFFFF2B22),
                              fontSize: 14,
                              fontWeight: FontWeight.bold)),
                      Text(
                        _fmtPrice(displayPrice),
                        style: const TextStyle(
                            color: Color(0xFFFF2B22),
                            fontSize: 20,
                            fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '¥${_fmtPrice(product.originalPrice)}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.grey,
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 5),

                // 标签行(参考站 wap 同款)：[券X元 红底] + [卖点文案 红框]
                if (_couponTag || _slogan != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                    child: Row(
                      children: [
                        // 券X元：红底白字 + 左侧「券」小方块
                        if (_couponTag)
                          Container(
                            margin: const EdgeInsets.only(right: 6),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 4, vertical: 1),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFF3B30),
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: Text(
                              '券${_fmtPrice(product.couponPrice)}元',
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 11),
                            ),
                          ),
                        // 卖点文案(如「16.99元7件」)：红框白底
                        if (_slogan != null)
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 5, vertical: 0),
                              decoration: BoxDecoration(
                                border: Border.all(
                                    color: const Color(0xFFFF0137), width: 1),
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: Text(
                                _slogan!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: Color(0xFFFE3560), fontSize: 11),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 5),

                // 已售X（月销换算）
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                  child: Text(
                    _soldText,
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                ),
              ],
            )),
      ),
    );
  }

  /// 是否显示「券X元」标签（券额>0 才显示）
  bool get _couponTag => product.couponPrice > 0;

  /// 卖点文案：接口 specialText[0]（兼容 String 和 {content:...} 两种格式）
  String? get _slogan {
    for (final e in product.specialText) {
      final s = e is String
          ? e.trim()
          : (e is Map ? (e['content']?.toString().trim() ?? '') : '');
      if (s.isNotEmpty) return s;
    }
    return null;
  }

  /// 价格格式化：整数不带小数点，小数保留两位
  String _fmtPrice(num v) {
    final s = v.toStringAsFixed(2);
    return s.endsWith('.00') ? s.substring(0, s.length - 3) : s;
  }

  /// 已售文案：1万以上显示「已售X万+」，否则「已售X+」
  String get _soldText {
    final v = product.monthSales;
    if (v >= 10000) {
      final w = v / 10000;
      final s = w.toStringAsFixed(w % 1 == 0 ? 0 : 1);
      return '已售${s}万+';
    }
    if (v > 0) return '已售${v.toInt()}+';
    return '已售${product.couponReceiveNum.toInt()}+';
  }

  // 商品卡片主图（左上角显示来源平台角标）
  Widget _image() {
    var img = product.mainPic;
    final platform = ProductPlatformRegistry.platformOf(
        product.goodsId, product.title, product.mainPic);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        return SizedBox(
          width: constraints.maxWidth,
          height: constraints.maxWidth,
          child: Stack(
            children: [
              Positioned.fill(
                child: SimpleImage(
                  url: img,
                  radius: const BorderRadius.only(
                      topLeft: Radius.circular(12),
                      topRight: Radius.circular(12)),
                ),
              ),
              if (platform.isNotEmpty)
                Positioned(
                  left: 0,
                  top: 0,
                  child: ProductPlatformBadge(platform),
                ),
              // 省钱助手入口:点开看省钱攻略/比价/百科(佣金走自己联盟)
              Positioned(
                right: 4,
                top: 4,
                child: SavingsEntryButton(
                    keyword: product.dtitle.isNotEmpty
                        ? product.dtitle
                        : product.title),
              ),
            ],
          ),
        );
      },
    );
  }
}
