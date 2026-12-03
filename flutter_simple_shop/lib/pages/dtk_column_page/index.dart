import '../../widgets/app_refresh.dart';
import 'package:dd_js_util/model/models.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:loading_more_list_fast/loading_more_list_fast.dart';
import 'package:loading_more_list_library_fast/loading_more_list_library_fast.dart';

import '../../api/new/part.dart';
import '../../modals/dd/product.dart';
import '../../widgets/index.dart';
import '../../widgets/loading/custom_loading_more_widget.dart';
import '../index.dart' as pages;
import '../../widgets/immersive_status_bar.dart';

/// 大淘客栏目通用页(与 xszaa.yhzu.cn 活动页同源):
/// 渐变头(返回键+标题+banner图) + 白底楼层tab + 双列瀑布流商品卡
/// 数据: dd_server /ffquan-search 代理(支持 api_path 切换大淘客端点)
/// 商品点击跳过详情页,直接走用户自己的转链API(/api/hdk/convert)跳淘宝
class DtkColumnPage extends StatefulWidget {
  final String title;
  final String bannerUrl;

  ///主题色(头部渐变/tab选中色)
  final Color themeColor;
  final List<DtkColumnTab> tabs;

  const DtkColumnPage({
    super.key,
    required this.title,
    required this.bannerUrl,
    required this.themeColor,
    required this.tabs,
  });

  @override
  State<DtkColumnPage> createState() => _DtkColumnPageState();
}

class DtkColumnTab {
  final String title;

  ///楼层参数(1:1取自栏目配置),可含 api_path 切换端点
  final Map<String, String> params;

  const DtkColumnTab(this.title, this.params);
}

class _DtkColumnPageState extends State<DtkColumnPage>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  late final _tabController =
      TabController(length: widget.tabs.length, vsync: this);
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabController.addListener(() {
      if (_tabController.indexIsChanging ||
          _tabController.index != _tabIndex) {
        if (mounted) setState(() => _tabIndex = _tabController.index);
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = widget.themeColor;
    return ImmersiveStatusBar(
      color: widget.themeColor,
      darkIcons: false,
      transparent: true,
      child: Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF121212) : const Color(0xFFF5F6F9),
      body: Column(
        children: [
          // 渐变头(状态栏+导航+banner)
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [theme, Color.lerp(theme, Colors.black, .12)!],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
            ),
            child: Column(
              children: [
                SizedBox(height: MediaQuery.of(context).padding.top),
                SizedBox(
                  height: 44,
                  child: Stack(children: [
                    const Positioned(
                        left: 2, top: 0, bottom: 0, child: BackButton(color: Colors.white)),
                    Center(
                      child: Text(widget.title,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.bold)),
                    ),
                  ]),
                ),
                //banner
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(14, 6, 14, 12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                          color: theme.withValues(alpha: .2),
                          blurRadius: 10,
                          offset: const Offset(0, 4)),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(widget.bannerUrl,
                        width: double.infinity,
                        fit: BoxFit.fitWidth,
                        errorBuilder: (_, __, ___) => const SizedBox(height: 80)),
                  ),
                ),
              ],
            ),
          ),
          // 楼层 tab
          Container(
            color: (Theme.of(context).brightness == Brightness.dark ? const Color(0xFF121212) : Colors.white),
            height: 44,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                children: [
                  for (var i = 0; i < widget.tabs.length; i++)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _tabController.animateTo(i),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        alignment: Alignment.center,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              widget.tabs[i].title,
                              style: TextStyle(
                                fontSize: 15,
                                color: i == _tabIndex
                                    ? theme
                                    : const Color(0xFF333333),
                                fontWeight: i == _tabIndex
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Container(
                              width: 20,
                              height: 3,
                              decoration: BoxDecoration(
                                color: i == _tabIndex
                                    ? theme
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          // 楼层列表
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: widget.tabs.map(_DtkColumnTabView.new).toList(),
            ),
          ),
        ],
      ),
    ));
  }

  @override
  bool get wantKeepAlive => true;
}

/// 单个楼层的瀑布流列表
class _DtkColumnTabView extends StatefulWidget {
  final DtkColumnTab tab;

  const _DtkColumnTabView(this.tab);

  @override
  State<_DtkColumnTabView> createState() => _DtkColumnTabViewState();
}

class _DtkColumnTabViewState extends State<_DtkColumnTabView>
    with AutomaticKeepAliveClientMixin {
  late final _repository = _DtkColumnRepository(widget.tab.params);

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return AppRefresh(
      onRefresh: () async {
        await _repository.refresh(true);
      },
      child: LoadingMoreCustomScrollView(
        slivers: [
          LoadingMoreSliverList(SliverListConfig<Product>(
              itemBuilder: (ctx, item, index) => _DtkColumnCard(item),
              sourceList: _repository,
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 16),
              indicatorBuilder: (context, status) {
                return CustomLoadingMoreWidgetWithSliver(
                  context,
                  status,
                  retry: () {
                    _repository.refresh(true);
                  },
                );
              },
              extendedListDelegate:
                  const SliverWaterfallFlowDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10))),
        ],
      ),
    );
  }

  @override
  bool get wantKeepAlive => true;
}

class _DtkColumnRepository extends LoadingMoreBase<Product> {
  final Map<String, String> params;

  _DtkColumnRepository(this.params);

  int _page = 1;
  bool _hasMore = true;

  @override
  Future<bool> refresh([bool notifyStateChanged = false]) {
    _page = 1;
    _hasMore = true;
    return super.refresh(notifyStateChanged);
  }

  @override
  Future<bool> loadData([bool isLoadMoreAction = false]) async {
    if (_page == 1) clear();
    try {
      //与大淘客运营站栏目同源:服务端代理 cmsopenapi(固定token+site_id)
      final list = await MyNewApiBySimpleGoodsList(
              '/tkapi/api/v1/dtk/apis/ffquan-search')
          .request(RequestParams(showDefaultLoading: false, data: {
        ...params,
        'pageId': '$_page',
      }));
      if (list.isNotEmpty) {
        addAll(list);
        _page++;
        _hasMore = list.length >= 100;
        return true;
      }
      _hasMore = false;
      return true;
    } catch (e) {
      _hasMore = false;
      return isLoadMoreAction;
    }
  }

  @override
  bool get hasMore => _hasMore;
}

/// 双列商品卡(跳过详情页,直接走用户自己的转链API跳淘宝)
class _DtkColumnCard extends ConsumerWidget {
  final Product product;

  const _DtkColumnCard(this.product);

  String _fmtPrice(num v) {
    final s = v.toString();
    return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
  }

  String get _salesText {
    final v = product.monthSales;
    if (v >= 10000) return '${(v / 10000).floor()}万+';
    return '${v.round()}';
  }

  void _openGoods(BuildContext context, WidgetRef ref) {
    //跳过详情页:直接用自己的转链API(好单库PID+relationId)生成带佣金链接跳淘宝
    //有券优先用券链接(可领券),否则用商品链接;goodsId为大淘客加密新商品id,
    //buydance端点是纯数字id时服务端自动回退万能解析
    final url = product.couponLink.trim().isNotEmpty
        ? product.couponLink
        : product.itemLink;
    pages.hdkOpenUrl(context, ref, url,
        itemId: product.goodsId, source: 'dtk', title: product.dtitle);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GestureDetector(
      onTap: () => _openGoods(context, ref),
      child: Container(
        decoration: BoxDecoration(
          color: (Theme.of(context).brightness == Brightness.dark ? const Color(0xFF121212) : Colors.white),
          borderRadius: BorderRadius.circular(8),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 主图
            AspectRatio(
              aspectRatio: 1,
              child: SimpleImage(url: product.mainPic),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 标题(带店铺角标)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _shopBadge(),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          product.dtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Theme.of(context).brightness == Brightness.dark
                                  ? Colors.white
                                  : const Color(0xFF262626),
                              height: 1.3),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  // 券额标
                  if (product.couponPrice > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [
                          Color(0xFFFF6A37),
                          Color(0xFFFA2C19)
                        ]),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text('券${_fmtPrice(product.couponPrice)}元',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 11)),
                    ),
                  const SizedBox(height: 6),
                  // 价格行
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      const Text('券后¥',
                          style: TextStyle(
                              fontSize: 12, color: Color(0xFFFA2C19))),
                      Text(_fmtPrice(product.actualPrice),
                          style: const TextStyle(
                              fontSize: 20,
                              color: Color(0xFFFA2C19),
                              fontWeight: FontWeight.bold)),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                            '¥${_fmtPrice(product.originalPrice)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF999999),
                                decoration: TextDecoration.lineThrough,
                                decorationColor: Color(0xFF999999))),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  // 已售 + 马上抢
                  Row(
                    children: [
                      Expanded(
                        child: Text('已售$_salesText件',
                            style: const TextStyle(
                                fontSize: 11, color: Color(0xFF999999))),
                      ),
                      GestureDetector(
                        onTap: () => _openGoods(context, ref),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(colors: [
                              Color(0xFFFF6A37),
                              Color(0xFFFA2C19)
                            ]),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text('马上抢',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 店铺角标(天猫红 T/淘宝橙)
  Widget _shopBadge() {
    final isTmall = product.shopType != 0;
    if (isTmall) {
      return Container(
        width: 15,
        height: 15,
        alignment: Alignment.center,
        decoration: BoxDecoration(
            color: const Color(0xFFFC364A),
            borderRadius: BorderRadius.circular(3)),
        child: const Text('T',
            style: TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.bold)),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
      decoration: BoxDecoration(
          color: const Color(0xFFFF6A37),
          borderRadius: BorderRadius.circular(3)),
      child: const Text('淘',
          style: TextStyle(color: Colors.white, fontSize: 9)),
    );
  }
}
