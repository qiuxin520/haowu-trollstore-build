part of '../../index.dart';

/// 「全网搜」风格搜索页共享组件(视觉参考 super_search.html)
/// 注意:只做 UI 改版,数据对接仍走原有的 SearchRepository / MySearchKeyWordApi / Suggest。

const _ssRed = Color(0xFFDA2702); //页面红底
const _ssOrange = Color(0xFFFF522C); //列表区橙红
const _ssGold = Color(0xFFFFC148); //平台tab未选中字色
const _ssPillBg = Color(0xFFC42302); //热词胶囊底
const _ssPillText = Color(0xFFFFAB48); //热词胶囊字
const _ssPriceRed = Color(0xFFF23015); //券后价红

/// 平台 tab(全部 + 四平台)。"全部"用空串表示不过滤,对应原聚合接口行为。
const List<({String label, String key})> kSuperPlatformTabs = [
  (label: '综合', key: ''),
  (label: '淘宝', key: 'taobao'),
  (label: '京东', key: 'jd'),
  (label: '拼多多', key: 'pdd'),
  (label: '唯品会', key: 'vip'),
];

/// 平台 tab 选中态右下角水印图(参考站每个 tab 的水印字:省/狗/拼/唯)。
/// 综合(index 0)无水印。
String? _ssTabWatermark(int index) {
  switch (index) {
    case 1:
      return 'assets/images/tab_tb.png';
    case 2:
      return 'assets/images/tab_jd.png';
    case 3:
      return 'assets/images/tab_pdd.png';
    case 4:
      return 'assets/images/tab_vip.png';
    default:
      return null;
  }
}

/// 顶部搜索头:banner + 白色搜索框 + 热词胶囊 + 平台 tab。
/// [showBanner] 入口页展示整张 banner;结果页滚动时只保留搜索框/tab(更紧凑)。
/// 热词与平台点击都通过回调回到页面,页面负责跳转/过滤,数据源不变。
class SuperSearchHeader extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final void Function(String keyword) onSearch;
  final void Function(String text) onInputChanged;
  final List<String> hotKeys;
  final int activePlatform;
  final ValueChanged<int> onPlatformChanged;
  final bool showBanner;
  /// 是否在搜索框左侧显示返回键(结果页需要,入口页不需要)
  final bool showBack;
  /// 是否显示热词胶囊行(入口页下方已有"搜索发现",可不显示)
  final bool showHotKeys;
  final String hint;
  /// 入口页从首页搜索框进入时自动聚焦、直接弹出输入法(结果页复用组件不要聚焦)
  final bool autoFocus;

  const SuperSearchHeader({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onSearch,
    required this.onInputChanged,
    required this.hotKeys,
    required this.activePlatform,
    required this.onPlatformChanged,
    this.showBanner = true,
    this.showBack = false,
    this.showHotKeys = true,
    this.hint = '搜索更多优惠',
    this.autoFocus = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _ssRed,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showBanner)
            AspectRatio(
              aspectRatio: 750 / 334,
              child: Image.asset('assets/images/search-banner.png',
                  fit: BoxFit.cover),
            ),
          //搜索框(白色圆角 + 浅粉"搜索"按钮);返回键在框外红底上
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Row(
              children: [
                if (showBack)
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: const Padding(
                      padding: EdgeInsets.only(right: 6),
                      child: Icon(Icons.arrow_back_ios,
                          size: 18, color: Colors.white),
                    ),
                  ),
                Expanded(
                  child: Container(
                    height: 36,
                    decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6)),
                    padding: const EdgeInsets.only(left: 10, right: 3),
                    child: Row(
                      children: [
                        const Icon(Icons.search, size: 17, color: Color(0xFF929292)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextField(
                            controller: controller,
                            focusNode: focusNode,
                            autofocus: autoFocus,
                            textInputAction: TextInputAction.search,
                            onSubmitted: onSearch,
                            onChanged: onInputChanged,
                            style: const TextStyle(
                                fontSize: 13, color: Color(0xFF444444)),
                            decoration: InputDecoration(
                              hintText: hint,
                              hintStyle: const TextStyle(
                                  fontSize: 13, color: Color(0xFFB0B0B0)),
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: () => onSearch(controller.text),
                          child: Container(
                            height: 30,
                            padding:
                                const EdgeInsets.symmetric(horizontal: 14),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                                color: const Color(0xFFFFE3DD),
                                borderRadius: BorderRadius.circular(5)),
                            child: const Text('搜索',
                                style: TextStyle(
                                    color: Color(0xFFFD471F),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          //热词胶囊行(横向滚动)
          if (showHotKeys && hotKeys.isNotEmpty)
            SizedBox(
              height: 34,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: hotKeys.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final key = hotKeys[index];
                  final active = controller.text.trim() == key;
                  return GestureDetector(
                    onTap: () {
                      controller.text = key;
                      onSearch(key);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: active ? const Color(0xFFFD471F) : _ssPillBg,
                        borderRadius: BorderRadius.circular(14),
                        border: active
                            ? Border.all(color: Colors.white, width: 1)
                            : null,
                      ),
                      child: Text(key,
                          style: TextStyle(
                              fontSize: 11,
                              color: active ? Colors.white : _ssPillText)),
                    ),
                  );
                },
              ),
            ),
          //平台 tab(滑动指示块)
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 8),
            child: SizedBox(
              height: 30,
              child: LayoutBuilder(builder: (context, constraints) {
                final total = constraints.maxWidth;
                final tabW = total / kSuperPlatformTabs.length;
                return Stack(
                  children: [
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOut,
                      left: activePlatform * tabW,
                      top: 0,
                      width: tabW,
                      height: 30,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          //选中橙红圆角块(参考站 .bg,#ff522c,圆角10)
                          Container(
                            decoration: BoxDecoration(
                                color: _ssOrange,
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          //右下角平台水印字(参考站 li.active 的背景图)
                          Positioned(
                            right: 1,
                            bottom: 0,
                            child: IgnorePointer(
                              child: () {
                                final wm = _ssTabWatermark(activePlatform);
                                return wm == null
                                    ? const SizedBox.shrink()
                                    : Image.asset(wm,
                                        height: 26, fit: BoxFit.contain);
                              }(),
                            ),
                          ),
                          //底部居中的向下小三角指针(参考站 .bg:after)
                          Positioned(
                            left: tabW / 2 - 5,
                            bottom: -5,
                            child: CustomPaint(
                              size: const Size(10, 5),
                              painter: _DownTrianglePainter(_ssOrange),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Row(
                      children: kSuperPlatformTabs.asMap().entries.map((entry) {
                        final i = entry.key;
                        final tab = entry.value;
                        final active = i == activePlatform;
                        return SizedBox(
                          width: tabW,
                          child: GestureDetector(
                            onTap: () => onPlatformChanged(i),
                            child: Center(
                              child: Text(tab.label,
                                  style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: active
                                          ? FontWeight.w600
                                          : FontWeight.normal,
                                      color: active ? Colors.white : _ssGold)),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

/// 横排商品卡(左图 + 右侧标题/月销/券后价/券/下单)。
/// 点击卡片仍走原有 _openItem 跳转逻辑。
class SuperGoodsCard extends StatelessWidget {
  final ProductModel item;
  final VoidCallback onTap;
  const SuperGoodsCard({super.key, required this.item, required this.onTap});

  static String _salesText(num n) {
    if (n >= 10000) return '${(n / 10000).toStringAsFixed(2)}万';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}千';
    return n.toInt().toString();
  }

  @override
  Widget build(BuildContext context) {
    final platform =
        ProductPlatformRegistry.platformOf(item.goodsId, item.title, item.mainPic);
    final title = item.dtitle.isNotEmpty ? item.dtitle : item.title;
    final price = item.actualPrice;
    final origin = item.originalPrice;
    final coupon = item.couponPrice;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(10)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                width: 92,
                height: 92,
                child: SimpleImage(url: item.mainPic),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: 92,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    //标题(平台小图标 + 单行标题)
                    Row(
                      children: [
                        PlatformMiniIcon(platform, size: 14),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFF222222)),
                            ),
                        ),
                        const SizedBox(width: 4),
                        SavingsEntryButton(keyword: title),
                      ],
                    ),
                    const SizedBox(height: 6),
                    //月销胶囊
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFFEEEE), Color(0xFFFFFFFF)],
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text('🔥 月销 ${_salesText(item.monthSales)}',
                          style: const TextStyle(
                              fontSize: 11, color: Color(0xFFB0361E))),
                    ),
                    const Spacer(),
                    //券后价 + 原价 + 券
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        const Text('券后价￥',
                            style: TextStyle(
                                fontSize: 11,
                                color: _ssPriceRed,
                                fontWeight: FontWeight.w600)),
                        Text(price.toStringAsFixed(price % 1 == 0 ? 0 : 2),
                            style: const TextStyle(
                                fontSize: 20,
                                color: _ssPriceRed,
                                fontWeight: FontWeight.bold)),
                        if (origin > price) ...[
                          const SizedBox(width: 5),
                          Text('￥${origin.toStringAsFixed(origin % 1 == 0 ? 0 : 2)}',
                              style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFFB9B9B9),
                                  decoration: TextDecoration.lineThrough)),
                        ],
                        const Spacer(),
                        if (coupon > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFFFF753C), Color(0xFFFF4B42)],
                              ),
                              borderRadius: BorderRadius.circular(2),
                            ),
                            child: Text('券￥${coupon.toInt()}',
                                style: const TextStyle(
                                    fontSize: 11, color: Colors.white)),
                          ),
                      ],
                    ),
                    const Spacer(),
                    //立即下单
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        GestureDetector(
                          onTap: onTap,
                          child: Container(
                            width: 82,
                            height: 25,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFFFE3A3F), Color(0xFFFAA450)],
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text('立即下单',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 平台 tab 选中块底部的向下小三角(参考站 .bg:after 的 CSS 三角)。
class _DownTrianglePainter extends CustomPainter {
  final Color color;
  const _DownTrianglePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _DownTrianglePainter old) => old.color != color;
}
