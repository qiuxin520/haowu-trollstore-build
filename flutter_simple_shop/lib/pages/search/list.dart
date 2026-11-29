part of '../index.dart';

/// 搜索结果页面(视觉参考 super_search.html「全网搜」)
/// 红色主题 + 紧凑搜索头 + 平台tab + 排序栏 + 横排商品卡。
/// 数据对接保持原样:SearchRepository / AggregateSearchPageApi 不变。
class SearchListIndex extends ConsumerStatefulWidget {
  final String value;
  /// 入口页平台tab带入的初始筛选(key 对应 kSuperPlatformTabs,空=综合)
  final String platform;

  const SearchListIndex({
    super.key,
    required this.value,
    this.platform = '',
  });

  @override
  ConsumerState<SearchListIndex> createState() => _SearchListIndexState();
}

class _SearchListIndexState extends ConsumerState<SearchListIndex> {
  late final _repository = SearchRepository(widget.value);
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  List<String> _hotKeys = const [];

  /// 当前平台 tab 索引,初始按入口页带入的 platform 定位
  late int _activePlatform = kSuperPlatformTabs.indexWhere((t) => t.key == widget.platform) < 0
      ? 0
      : kSuperPlatformTabs.indexWhere((t) => t.key == widget.platform);

  @override
  void initState() {
    super.initState();
    _controller.text = widget.value;
    // 入口带入的平台筛选写回 repository(仍是原有的 platformFilter 字段),
    // 初始分页加载会带上该筛选,无需额外 reload
    if (widget.platform.isNotEmpty) {
      _repository.platformFilter = {widget.platform};
    }
    _loadHotKeys();
  }

  Future<void> _loadHotKeys() async {
    try {
      final result = await MySearchKeyWordApi()
          .request(const RequestParams(showDefaultLoading: false));
      if (mounted && result.isNotEmpty) {
        setState(() => _hotKeys = result.take(10).toList());
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  /// 平台 tab 切换:改 repository 的 platformFilter 并从头加载,接口不变
  void _onPlatformChanged(int i) {
    setState(() => _activePlatform = i);
    final key = kSuperPlatformTabs[i].key;
    _apply(() => _repository.platformFilter = key.isEmpty ? <String>{} : {key});
  }

  void _doSearch(String keyword) {
    final key = keyword.trim();
    if (key.isEmpty) return;
    _focusNode.unfocus();
    // 同页内换词:pop 回入口重新带词搜索,保持原有 SearchListIndex 数据流
    context.navToWidget(to: SearchListIndex(value: key));
  }

  /// 应用一个排序/筛选变更:改状态 -> 从第1页重新请求服务端 -> 刷新排序栏高亮
  Future<void> _apply(void Function() change) async {
    change();
    await _repository.reloadFromStart();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // 红底页面:状态栏用白色图标(深色模式下系统默认黑底图标会和红底冲突);
    // 顶部 SafeArea 避免搜索框被状态栏裁切(真机才暴露,Web 预览无状态栏看不出)。
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: _ssRed,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: _ssRed,
        body: SafeArea(
          top: true,
          bottom: false,
          child: Stack(
            children: [
              Column(
                children: [
                  //紧凑搜索头(无banner,保留搜索框/热词/平台tab)
                  SuperSearchHeader(
                    controller: _controller,
                    focusNode: _focusNode,
                    onSearch: _doSearch,
                    onInputChanged: (_) {},
                    hotKeys: _hotKeys,
                    activePlatform: _activePlatform,
                    onPlatformChanged: _onPlatformChanged,
                    showBanner: false,
                    showBack: true,
                  ),
                  _buildSortBar(),
                  Expanded(
                    child: Container(
                      color: _ssOrange,
                      child: AppRefresh(
                        onRefresh: () async {
                          await _repository.refresh(true);
                        },
                        child: MyLoadingMoreList(MyListConfig<ProductModel>(
                            itemBuilder: _itemBuilder,
                            sourceList: _repository,
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            indicatorBuilder:
                                CustomLoadingMoreWidget.defaultWidget,
                            extendedListDelegate:
                                SliverWaterfallFlowDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 1,
                                    mainAxisSpacing: 0,
                                    crossAxisSpacing: 0))),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 顶部排序栏:人气 | 热销 | 价格(升/降) | ○优惠券 | 筛选
  /// 参考站橙红底 + 白字
  Widget _buildSortBar() {
    final s = _repository.sortType;
    return Container(
      height: 42,
      color: _ssOrange,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          _sortText('人气',
              active: s == SearchSortType.popularity,
              onTap: () => _apply(
                  () => _repository.sortType = SearchSortType.popularity)),
          _sortText('热销',
              active: s == SearchSortType.sales,
              onTap: () =>
                  _apply(() => _repository.sortType = SearchSortType.sales)),
          _priceSort(),
          const Spacer(),
          _couponFilter(),
          const SizedBox(width: 4),
          _filterButton(),
        ],
      ),
    );
  }

  Widget _sortText(String text,
      {required bool active, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 14,
            color: active ? Colors.white : const Color(0xFFFFD9CC),
            fontWeight: active ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  /// 价格:默认->升序->降序循环,箭头指示当前方向
  Widget _priceSort() {
    final s = _repository.sortType;
    final asc = s == SearchSortType.priceAsc;
    final desc = s == SearchSortType.priceDesc;
    final active = asc || desc;
    return InkWell(
      onTap: () => _apply(() => _repository.sortType =
          asc ? SearchSortType.priceDesc : SearchSortType.priceAsc),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '价格',
              style: TextStyle(
                fontSize: 14,
                color: active ? Colors.white : const Color(0xFFFFD9CC),
                fontWeight: active ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
            const SizedBox(width: 1),
            Icon(Icons.arrow_upward,
                size: 13, color: asc ? Colors.white : const Color(0xFFFFD9CC)),
            Icon(Icons.arrow_downward,
                size: 13, color: desc ? Colors.white : const Color(0xFFFFD9CC)),
          ],
        ),
      ),
    );
  }

  /// 优惠券:勾选后只看有券商品
  Widget _couponFilter() {
    final on = _repository.couponOnly;
    return InkWell(
      onTap: () => _apply(() => _repository.couponOnly = !_repository.couponOnly),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(on ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 16, color: on ? Colors.white : const Color(0xFFFFD9CC)),
          const SizedBox(width: 4),
          Text(
            '优惠券',
            style: TextStyle(
                fontSize: 14,
                color: on ? Colors.white : const Color(0xFFFFD9CC)),
          ),
        ],
      ),
    );
  }

  /// 筛选:弹出平台 + 券后价区间面板
  Widget _filterButton() {
    final active = _repository.hasActiveFilter;
    return InkWell(
      onTap: _showFilterSheet,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '筛选',
              style: TextStyle(
                  fontSize: 14,
                  color: active ? Colors.white : const Color(0xFFFFD9CC)),
            ),
            const SizedBox(width: 2),
            Icon(Icons.filter_list,
                size: 16, color: active ? Colors.white : const Color(0xFFFFD9CC)),
          ],
        ),
      ),
    );
  }

  /// 筛选底部弹窗:平台多选 + 券后价区间
  void _showFilterSheet() async {
    const platforms = ['taobao', 'jd', 'pdd', 'vip'];
    final selected = Set<String>.from(_repository.platformFilter);
    final minCtrl =
        TextEditingController(text: _repository.minPrice?.toString() ?? '');
    final maxCtrl =
        TextEditingController(text: _repository.maxPrice?.toString() ?? '');

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text('筛选',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const Spacer(),
                  InkWell(
                    onTap: () => Navigator.pop(ctx, false),
                    child: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text('平台',
                  style: TextStyle(fontSize: 13, color: Colors.grey)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: platforms.map((p) {
                  final on = selected.contains(p);
                  return ChoiceChip(
                    label: Text(productPlatformLabel(p)),
                    selected: on,
                    selectedColor: const Color.fromRGBO(252, 54, 74, 0.15),
                    onSelected: (v) => setSheetState(() {
                      if (v) {
                        selected.add(p);
                      } else {
                        selected.remove(p);
                      }
                    }),
                  );
                }).toList(),
              ),
              const SizedBox(height: 18),
              const Text('券后价区间(元)',
                  style: TextStyle(fontSize: 13, color: Colors.grey)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: minCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: '最低价',
                          border: OutlineInputBorder(),
                          isDense: true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: maxCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: '最高价',
                          border: OutlineInputBorder(),
                          isDense: true),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => setSheetState(() {
                        selected.clear();
                        minCtrl.clear();
                        maxCtrl.clear();
                      }),
                      child: const Text('重置'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('确定'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmed == true && mounted) {
      _apply(() {
        _repository.platformFilter = selected;
        _repository.minPrice = double.tryParse(minCtrl.text.trim());
        _repository.maxPrice = double.tryParse(maxCtrl.text.trim());
      });
    }
  }

  Widget _itemBuilder(BuildContext context, ProductModel item, int index) {
    return SuperGoodsCard(item: item, onTap: () => _openItem(item));
  }

  /// 京东/拼多多/唯品会优先唤起对应App；唤起失败一律用浏览器打开真实商品页
  /// （系统浏览器 → App 内 WebView），只有连浏览器都打不开才回退应用内详情。
  /// 淘宝/天猫仍走原详情链路（大淘客走详情接口，其余库内渲染）。
  Future<void> _openItem(Product item) async {
    final platform = ProductPlatformRegistry.platformOf(
        item.goodsId, item.title, item.mainPic);
    final realLink = ProductPlatformRegistry.linkOf(
        item.goodsId, item.title, item.mainPic);
    final convertKey = ProductPlatformRegistry.convertKeyOf(
        item.goodsId, item.title, item.mainPic);
    if (PlatformAppLauncher.shouldTakeOver(platform)) {
      final ok = await PlatformAppLauncher.open(
        platform,
        item.goodsId,
        realLink: realLink,
        convertKey: convertKey,
        linkResolver: convertCrossPlatformLink,
      );
      if (ok) return;
      // 京东唤起失败直接 App 内渲染(不提示频控页);其他平台失败才提示
      if (!mounted) return;
      if (!PlatformAppLauncher.shouldRenderInAppOnFail(platform)) {
        toast('跳转${productPlatformLabel(platform)}失败，已打开应用内详情');
      }
    }
    if (item.id > 0 || item.goodsId.isNotEmpty) {
      NavigatorUtil.gotoGoodsDetailPage(context, item.id.toString(),
          newViewPage: true, product: item);
      return;
    }
    context.push(
      pagerUtil.goodsDetail.routername,
      extra: DetailExtra(product: item),
    );
  }
}
