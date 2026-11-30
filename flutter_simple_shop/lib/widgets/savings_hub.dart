part of 'index.dart';

/// 省钱助手聚合弹窗：商品卡上一个小入口，点开看三种省钱能力
/// - 省钱攻略：领券+满减+补贴的叠加路径（海纳好价真实数据）
/// - 跨平台比价：常卖价/历史最低/30天最低 + 多平台报价
/// - 选购攻略+百科：真人选购文章 + 参数口碑
/// 所有购买入口统一走「找我的优惠」→ 跳用户自己的联盟搜索页，佣金归用户。
class SavingsHubSheet {
  static void show(BuildContext context, String keyword) {
    final key = keyword.trim();
    if (key.isEmpty) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SavingsHubView(keyword: key),
    );
  }
}

/// 商品卡上的省钱入口小按钮（红色胶囊「省钱」）
class SavingsEntryButton extends StatelessWidget {
  final String keyword;
  final String? label;
  const SavingsEntryButton({super.key, required this.keyword, this.label});

  @override
  Widget build(BuildContext context) {
    // 外层 GestureDetector 消费点击,避免冒泡到商品卡的整卡跳转
    return GestureDetector(
      onTap: () {},
      behavior: HitTestBehavior.opaque,
      child: GestureDetector(
        onTap: () {
          // 只弹省钱助手,不进商品详情
          SavingsHubSheet.show(context, keyword);
        },
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFFF6B3D), Color(0xFFF5252B)],
            ),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.savings_outlined, color: Colors.white, size: 12),
              const SizedBox(width: 3),
              Text(label ?? '省钱',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

class _SavingsHubView extends ConsumerStatefulWidget {
  final String keyword;
  const _SavingsHubView({required this.keyword});

  @override
  ConsumerState<_SavingsHubView> createState() => _SavingsHubViewState();
}

class _SavingsHubViewState extends ConsumerState<_SavingsHubView>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  // 三种能力的数据（懒加载，进页面时并发拉取）
  HainaOffer? _offer;
  List<HainaPriceCard> _compareCards = const [];
  List<HainaArticleCard> _guideCards = const [];
  HainaInfoCard? _infoCard;
  bool _offerLoading = true;
  bool _offerFromXianbao = false;
  bool _compareLoading = true;
  bool _guideLoading = true;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _loadAll();
  }

  Future<void> _loadAll() async {
    final kw = widget.keyword;
    // 省钱攻略：什么值得买当天没有好价时，回退到同款线报的酷品推荐文案。
    HainaOfferApi.fetch(kw).then((v) async {
      if (!mounted) return;
      if (v != null && !v.isEmpty) {
        setState(() {
          _offer = v;
          _offerFromXianbao = false;
          _offerLoading = false;
        });
        return;
      }
      final fb = await _xianbaoOffer(kw);
      if (!mounted) return;
      setState(() {
        _offer = fb;
        _offerFromXianbao = fb != null;
        _offerLoading = false;
      });
    });
    // 跨平台比价（走 chat 的比价意图）
    AiGuideApi.chat('$kw多少钱', const []).then((v) {
      if (mounted)
        setState(() {
          _compareCards = v.compareCards;
          _compareLoading = false;
        });
    });
    // 选购攻略 + 百科
    AiGuideApi.chat('$kw怎么选', const []).then((v) {
      if (!mounted) return;
      final guides = v.guideCards;
      final info = v.infoCard;
      if (info == null) {
        // 攻略意图没带百科，补一次参数询问
        AiGuideApi.chat('$kw参数怎么样', const []).then((v2) {
          if (mounted)
            setState(() {
              _guideCards = guides;
              _infoCard = v2.infoCard;
              _guideLoading = false;
            });
        });
      } else {
        setState(() {
          _guideCards = guides;
          _infoCard = info;
          _guideLoading = false;
        });
      }
    });
  }

  ///什么值得买没有当天好价时，用同款线报的酷品推荐文案兜底。
  Future<HainaOffer?> _xianbaoOffer(String kw) async {
    try {
      final entries = await ref.read(homeXianbaoPriceEntriesProvider.future);
      final xb = matchXianbaoEntryByTitle(kw, entries);
      if (xb == null) return null;
      final price = xb.prices.isNotEmpty ? xb.prices.first : 0.0;
      return HainaOffer(
        title: kw,
        content: xb.displayText,
        savingTip: price > 0 ? '线报到手约 ¥${price.toStringAsFixed(2)}' : '',
        finalPrice: price,
        copyText: xb.displayText,
      );
    } catch (_) {
      return null;
    }
  }

  /// 找我的优惠：跳用户自己的联盟搜索页，佣金归用户
  void _findMyDeals(BuildContext context) {
    final key = widget.keyword;
    Navigator.of(context).pop();
    context.navToWidget(to: SearchListIndex(value: key));
  }

  /// 比价卡片点击：按该商品所属平台跳搜索页对应 tab，佣金归用户。
  static String _platformKey(String mall) {
    final m = mall.trim();
    if (m.contains('京东')) return 'jd';
    if (m.contains('拼多多') || m.contains('拼夕夕')) return 'pdd';
    if (m.contains('唯品')) return 'vip';
    if (m.contains('淘宝') || m.contains('天猫') || m.contains('淘'))
      return 'taobao';
    return ''; // 综合
  }

  void _openCompare(BuildContext context, HainaPriceCard c) {
    Navigator.of(context).pop(); // 先关省钱助手弹窗
    context.navToWidget(
        to: SearchListIndex(
      value: c.title.isNotEmpty ? c.title : widget.keyword,
      platform: _platformKey(c.mall),
    ));
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkModel;
    final bg = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    return Container(
      height: MediaQuery.of(context).size.height * 0.82,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          // 顶部拖拽条 + 标题
          Container(
            padding: const EdgeInsets.only(top: 10, left: 16, right: 16),
            child: Column(
              children: [
                Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                        color: Colors.grey.shade400,
                        borderRadius: BorderRadius.circular(2))),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.savings,
                        color: Color(0xFFF5252B), size: 20),
                    const SizedBox(width: 6),
                    Expanded(
                        child: Text('省钱助手 · ${widget.keyword}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 16, fontWeight: FontWeight.bold))),
                    IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(context).pop()),
                  ],
                ),
              ],
            ),
          ),
          TabBar(
            controller: _tabs,
            indicatorColor: const Color(0xFFF5252B),
            labelColor: const Color(0xFFF5252B),
            unselectedLabelColor: Colors.grey,
            labelStyle:
                const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            tabs: const [
              Tab(text: '省钱攻略'),
              Tab(text: '跨平台比价'),
              Tab(text: '选购攻略+百科'),
            ],
          ),
          const Divider(height: 1),
          Expanded(
            child: TabBarView(controller: _tabs, children: [
              _offerTab(context),
              _compareTab(context),
              _guideTab(context),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _loading() => const Center(
      child: Padding(
          padding: EdgeInsets.all(30),
          child: CircularProgressIndicator(color: Color(0xFFF5252B))));

  Widget _empty(String text) => Center(
      child: Padding(
          padding: const EdgeInsets.all(30),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.search_off, size: 40, color: Colors.grey.shade300),
            const SizedBox(height: 10),
            Text(text,
                style: const TextStyle(color: Colors.grey, fontSize: 13)),
          ])));

  /// 找我的优惠按钮（每个 tab 底部统一）
  Widget _findDealsBtn(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: SizedBox(
          width: double.infinity,
          height: 40,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFF5252B),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
            ),
            onPressed: () => _findMyDeals(context),
            icon: const Icon(Icons.local_offer, size: 16),
            label: const Text('找我的优惠 · 立省一笔',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
          ),
        ),
      );

  Widget _offerTab(BuildContext context) {
    if (_offerLoading) return _loading();
    final o = _offer;
    if (o == null || o.isEmpty)
      return _empty('暂时没找到「${widget.keyword}」的省钱方案，点下方按钮找我的优惠~');
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (o.savingTip.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF1F0),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFFFD5D0)),
            ),
            child: Text(o.savingTip,
                style: const TextStyle(
                    color: Color(0xFFF5252B),
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.5)),
          ),
        if (o.content.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(_offerFromXianbao ? '酷品推荐' : '优惠叠加路径',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: context.isDarkModel ? Colors.white : Colors.black87)),
          const SizedBox(height: 6),
          Text(o.content,
              style: TextStyle(
                  fontSize: 13,
                  height: 1.6,
                  color:
                      context.isDarkModel ? Colors.white70 : Colors.black54)),
        ],
        if (o.finalPrice > 0) ...[
          const SizedBox(height: 12),
          Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                const Text('到手约 ¥',
                    style: TextStyle(fontSize: 13, color: Color(0xFF666666))),
                Text(o.finalPrice.toStringAsFixed(2),
                    style: const TextStyle(
                        fontSize: 24,
                        color: Color(0xFFF5252B),
                        fontWeight: FontWeight.w800)),
              ]),
        ],
        const SizedBox(height: 6),
        _findDealsBtn(context),
      ],
    );
  }

  Widget _compareTab(BuildContext context) {
    if (_compareLoading) return _loading();
    if (_compareCards.isEmpty) return _empty('暂时没找到比价数据，点下方按钮找我的优惠~');
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _compareCards.length + 1,
      itemBuilder: (ctx, i) {
        if (i == _compareCards.length) return _findDealsBtn(context);
        final c = _compareCards[i];
        return _compareItem(context, c);
      },
    );
  }

  Widget _compareItem(BuildContext context, HainaPriceCard c) {
    return GestureDetector(
      onTap: () => _openCompare(context, c),
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: context.isDarkModel
              ? const Color(0xFF2A2A2A)
              : const Color(0xFFFAFAFA),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (c.image.isNotEmpty)
              ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.network(buildImgProxyUrl(c.image),
                      width: 56,
                      height: 56,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox(
                          width: 56,
                          height: 56,
                          child: Icon(Icons.image_not_supported, size: 24)))),
            const SizedBox(width: 10),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(c.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 13,
                          height: 1.35,
                          color: context.isDarkModel
                              ? Colors.white
                              : const Color(0xFF333333))),
                  const SizedBox(height: 4),
                  Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        const Text('¥',
                            style: TextStyle(
                                color: Color(0xFFF5252B),
                                fontSize: 12,
                                fontWeight: FontWeight.bold)),
                        Text(c.price > 0 ? c.price.toStringAsFixed(2) : '—',
                            style: const TextStyle(
                                color: Color(0xFFF5252B),
                                fontSize: 19,
                                fontWeight: FontWeight.w800)),
                        if (c.originalPrice > 0) ...[
                          const SizedBox(width: 6),
                          Text('¥${c.originalPrice.toStringAsFixed(2)}',
                              style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey,
                                  decoration: TextDecoration.lineThrough)),
                        ],
                      ]),
                ])),
          ]),
          if (c.priceTags.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
                spacing: 6,
                runSpacing: 4,
                children: c.priceTags
                    .map((t) => Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                              color: const Color(0xFFFFF1F0),
                              borderRadius: BorderRadius.circular(4)),
                          child: Text('${t.title} ¥${t.price}',
                              style: const TextStyle(
                                  fontSize: 10, color: Color(0xFFF5252B))),
                        ))
                    .toList()),
          ],
        ]),
      ),
    );
  }

  Widget _guideTab(BuildContext context) {
    if (_guideLoading) return _loading();
    if (_guideCards.isEmpty && _infoCard == null)
      return _empty('暂时没有选购攻略，点下方按钮找我的优惠~');
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_infoCard != null) ...[
          _buildInfoCard(context, _infoCard!),
          const SizedBox(height: 14),
        ],
        if (_guideCards.isNotEmpty) ...[
          Text('选购经验',
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: context.isDarkModel ? Colors.white : Colors.black87)),
          const SizedBox(height: 8),
          ..._guideCards.map((a) => _buildArticle(context, a)),
        ],
        _findDealsBtn(context),
      ],
    );
  }

  Widget _buildInfoCard(BuildContext context, HainaInfoCard info) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: const Color(0xFFF7F4FF),
          borderRadius: BorderRadius.circular(10)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
            '商品百科 · ${info.entityName.isNotEmpty ? info.entityName : widget.keyword}',
            style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Color(0xFF6A4FE0))),
        if (info.description.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(info.description,
              style: const TextStyle(
                  fontSize: 12, height: 1.6, color: Color(0xFF555555))),
        ],
        if (info.parameters.isNotEmpty) ...[
          const SizedBox(height: 10),
          const Text('规格参数',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF6A4FE0))),
          const SizedBox(height: 4),
          ...info.parameters.take(8).map((p) => Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                          width: 70,
                          child: Text(p.key,
                              style: const TextStyle(
                                  fontSize: 11, color: Colors.grey))),
                      Expanded(
                          child: Text(p.value,
                              style: TextStyle(
                                  fontSize: 11,
                                  color: context.isDarkModel
                                      ? Colors.white70
                                      : Colors.black87))),
                    ]),
              )),
        ],
        if (info.comments.isNotEmpty) ...[
          const SizedBox(height: 10),
          const Text('用户口碑',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF6A4FE0))),
          const SizedBox(height: 4),
          ...info.comments.take(4).map((c) => Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text('• ${c.attributeName}: ${c.attributeValue}',
                    style: TextStyle(
                        fontSize: 11,
                        color: context.isDarkModel
                            ? Colors.white70
                            : Colors.black87)),
              )),
        ],
      ]),
    );
  }

  Widget _buildArticle(BuildContext context, HainaArticleCard a) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: context.isDarkModel
            ? const Color(0xFF2A2A2A)
            : const Color(0xFFFAFAFA),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(a.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.4,
                color: context.isDarkModel
                    ? Colors.white
                    : const Color(0xFF333333))),
        if (a.context.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(a.context,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 11,
                  height: 1.5,
                  color:
                      context.isDarkModel ? Colors.white60 : Colors.black54)),
        ],
        if (a.source.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text('来源：${a.source}',
              style: const TextStyle(fontSize: 10, color: Colors.grey)),
        ],
      ]),
    );
  }
}
