import 'dart:convert';

import '../../widgets/app_refresh.dart';
import 'package:dd_js_util/dd_js_util.dart';
import 'package:dd_js_util/model/models.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:loading_more_list_fast/loading_more_list_fast.dart';
import 'package:loading_more_list_library_fast/loading_more_list_library_fast.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../api/new/part.dart';
import '../../modals/dd/product.dart';
import '../../service/background_json.dart';
import '../../widgets/index.dart';
import '../../widgets/loading/custom_loading_more_widget.dart';
import '../index.dart' as pages;
import '../../widgets/immersive_status_bar.dart';

/// 大额券热卖清单(参考 yhzu 活动页样式重做):
/// 紫色渐变头(banner:大额券热卖清单/每日领神券最高省千元) + 白底分类 tab
/// + 单列横卡(左图右文: 店铺角标+标题 / 紫色券额标 / 大红活动价+划线原价 /
/// 橙色热销条 + 紫色"马上抢"按钮)。数据: 大淘客 /goods 按券额排序(sort=3)
class BigCouponIndex extends StatefulWidget {
  const BigCouponIndex({super.key});

  @override
  State<BigCouponIndex> createState() => _BigCouponIndexState();
}

class _BigCouponTabType {
  final String title;
  final String cid;

  ///排序: 12=销量 4=券额(与好单库运营站配置一致)
  final String sortType;

  ///券额/销量下限(运营站部分分类有门槛)
  final String? minCouponPrice;
  final String? minSales;

  const _BigCouponTabType(this.title, this.cid, this.sortType,
      {this.minCouponPrice, this.minSales});
}

///分类与参数 1:1 取自好单库运营站"大额券热卖清单"栏目配置
const _bigCouponTabs = <_BigCouponTabType>[
  _BigCouponTabType('美食', '6', '12'),
  _BigCouponTabType('居家日用', '4', '12'),
  _BigCouponTabType('女装', '1', '12'),
  _BigCouponTabType('美妆', '3', '4', minCouponPrice: '100', minSales: '100'),
  _BigCouponTabType('鞋品', '5', '4', minCouponPrice: '100'),
  _BigCouponTabType('内衣', '10', '4', minCouponPrice: '100', minSales: '100'),
  _BigCouponTabType('家装家纺', '14', '4', minCouponPrice: '100', minSales: '50'),
  _BigCouponTabType('户外运动', '13', '4', minCouponPrice: '100'),
  _BigCouponTabType('数码家电', '8', '12'),
  _BigCouponTabType('文娱车品', '7', '4', minCouponPrice: '21'),
  _BigCouponTabType('母婴', '2', '4', minCouponPrice: '100', minSales: '100'),
  _BigCouponTabType('男装', '9', '4', minCouponPrice: '100'),
  _BigCouponTabType('箱包', '11', '4', minCouponPrice: '100'),
  _BigCouponTabType('配饰', '12', '4', minCouponPrice: '100'),
];

class _BigCouponIndexState extends State<BigCouponIndex>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  late final _tabController =
      TabController(length: _bigCouponTabs.length, vsync: this);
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
    return ImmersiveStatusBar(
      color: const Color(0xFF5B1EB8),
      darkIcons: false,
      transparent: true,
      child: Scaffold(
      backgroundColor: context.isDarkModel ? const Color(0xFF121212) : const Color(0xFFF5F6F9),
      body: Column(
        children: [
          // 紫色渐变头(状态栏+导航+banner)
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF5B1EB8), Color(0xFF8B3DF0)],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
            ),
            child: Column(
              children: [
                SizedBox(height: MediaQuery.of(context).padding.top),
                // 导航行
                SizedBox(
                  height: 44,
                  child: Stack(children: [
                    const Positioned(
                        left: 2, top: 0, bottom: 0, child: BackButton(color: Colors.white)),
                    Center(
                      child: Text('大额券热卖清单',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.bold)),
                    ),
                  ]),
                ),
                _banner(),
              ],
            ),
          ),
          // 分类 tab(白底,选中紫色+下划线)
          Container(
            color: (Colors.white),
            height: 44,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                children: [
                  for (var i = 0; i < _bigCouponTabs.length; i++)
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
                              _bigCouponTabs[i].title,
                              style: TextStyle(
                                fontSize: 15,
                                color: i == _tabIndex
                                    ? const Color(0xFF7C3AED)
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
                                    ? const Color(0xFF7C3AED)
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
          // 分类列表
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children:
                  _bigCouponTabs.map(_BigCouponTab.new).toList(),
            ),
          ),
        ],
      ),
    ));
  }

  /// banner 区(整图素材: 金色大字+金条金币礼盒装饰+白胶囊副标)
  Widget _banner() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(14, 6, 14, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(
              color: Color(0x334C1D95),
              blurRadius: 10,
              offset: Offset(0, 4)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.asset('assets/images/bigcoupon-banner.png',
            width: double.infinity, fit: BoxFit.fitWidth),
      ),
    );
  }

  @override
  bool get wantKeepAlive => true;
}

/// 单个分类 tab 的列表
class _BigCouponTab extends StatefulWidget {
  final _BigCouponTabType type;

  const _BigCouponTab(this.type);

  @override
  State<_BigCouponTab> createState() => _BigCouponTabState();
}

class _BigCouponTabState extends State<_BigCouponTab>
    with AutomaticKeepAliveClientMixin {
  late final _repository = _BigCouponRepository(widget.type.cid,
      sortType: widget.type.sortType,
      minCouponPrice: widget.type.minCouponPrice,
      minSales: widget.type.minSales);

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
              itemBuilder: (ctx, item, index) => _BigCouponCard(item),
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
                      crossAxisCount: 1))),
        ],
      ),
    );
  }

  @override
  bool get wantKeepAlive => true;
}

class _BigCouponRepository extends LoadingMoreBase<Product> {
  final String cid;
  final String sortType;
  final String? minCouponPrice;
  final String? minSales;

  _BigCouponRepository(this.cid,
      {this.sortType = '12', this.minCouponPrice, this.minSales});

  int _page = 1;
  bool _hasMore = true;
  bool _bypassCache = false;

  ///本地首屏缓存有效期:30 分钟(热卖清单变化不快,命中直接秒显)
  static const _cacheTtlMs = 30 * 60 * 1000;
  String get _cacheKey => 'bigcoupon_list_cache_v1_$cid'
      '${sortType}_${minCouponPrice ?? ''}_${minSales ?? ''}';

  @override
  Future<bool> refresh([bool notifyStateChanged = false]) {
    _page = 1;
    _hasMore = true;
    //框架首次自动加载走 refresh()(无参),允许缓存;
    //用户下拉刷新/失败重试走 refresh(true),强制走网络
    if (notifyStateChanged) _bypassCache = true;
    return super.refresh(notifyStateChanged);
  }

  Future<List<Product>?> _readCache() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final raw = sp.getString(_cacheKey);
      if (raw == null || raw.isEmpty) return null;
      final cached = await decodeCachedListSmart(raw);
      if (cached == null) return null;
      if (DateTime.now().millisecondsSinceEpoch - cached.ts > _cacheTtlMs) {
        return null;
      }
      final list = cached.list
          .map((e) => Product.fromJson(
              e is Map<String, dynamic> ? e : <String, dynamic>{}))
          .where((p) => p.goodsId.isNotEmpty || p.title.isNotEmpty)
          .toList();
      return list.isEmpty ? null : list;
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeCache(List<Product> list) async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(_cacheKey, jsonEncode({
        'ts': DateTime.now().millisecondsSinceEpoch,
        'list': list.map((e) => e.toJson()).toList(),
      }));
    } catch (_) {}
  }

  @override
  Future<bool> loadData([bool isLoadMoreAction = false]) async {
    if (_page == 1) clear();
    //首屏缓存优先:命中且未过期时直接渲染缓存第 1 页,翻页从第 2 页继续
    if (_page == 1 && !_bypassCache) {
      final cached = await _readCache();
      if (cached != null) {
        addAll(cached);
        _page = 2;
        _hasMore = true;
        return true;
      }
    }
    _bypassCache = false;
    try {
      //与好单库运营站"大额券热卖清单"同源:服务端代理 cmsopenapi 商品搜索
      final list = await MyNewApiBySimpleGoodsList(
              '/tkapi/api/v1/dtk/apis/ffquan-search')
          .request(RequestParams(showDefaultLoading: false, data: {
        'cids': cid,
        'sortType': sortType,
        'searchType': '1',
        'goods_type': 'platform-goods',
        if (minCouponPrice != null) 'minCouponPrice': minCouponPrice!,
        if (minSales != null) 'minSales': minSales!,
        'pageId': '$_page',
      }));
      if (list.isNotEmpty) {
        addAll(list);
        if (_page == 1) _writeCache(list);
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

/// 大额券横卡(左图右文,点击直接走自己的转链API跳淘宝,不进详情页)
class _BigCouponCard extends ConsumerWidget {
  final Product product;

  const _BigCouponCard(this.product);

  String _fmtPrice(num v) {
    final s = v.toString();
    return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
  }

  /// 热销文案:1 万以上显示 x万+
  String get _salesText {
    final v = product.monthSales;
    if (v >= 10000) return '${(v / 10000).floor()}万+';
    return '${v.round()}';
  }

  void _openGoods(BuildContext context, WidgetRef ref) {
    //跳过详情页:直接用自己的转链API(好单库PID+relationId)生成带佣金链接跳淘宝
    //有券优先用券链接(可领券),goodsId为大淘客加密新商品id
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
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: (Colors.white),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 左侧主图
            SizedBox(
              width: 118,
              height: 118,
              child: SimpleImage(
                url: product.mainPic,
                radius: BorderRadius.circular(6),
              ),
            ),
            const SizedBox(width: 10),
            // 右侧内容
            Expanded(
              child: SizedBox(
                height: 118,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 标题(带店铺角标)
                    Row(
                      children: [
                        _shopBadge(),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            product.dtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF262626)),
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
                            Color(0xFF8B3DF0),
                            Color(0xFF7C3AED)
                          ]),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text('券${_fmtPrice(product.couponPrice)}元',
                            style: const TextStyle(
                                color: Colors.white, fontSize: 11)),
                      ),
                    const Spacer(),
                    // 价格行
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text('¥',
                            style: TextStyle(
                                fontSize: 13,
                                color: const Color(0xFFFA2C19),
                                fontWeight: FontWeight.bold)),
                        Text(_fmtPrice(product.actualPrice),
                            style: const TextStyle(
                                fontSize: 22,
                                color: Color(0xFFFA2C19),
                                fontWeight: FontWeight.bold)),
                        const SizedBox(width: 5),
                        const Text('活动价',
                            style: TextStyle(
                                fontSize: 11, color: Color(0xFF7C3AED))),
                        const SizedBox(width: 5),
                        Text('¥${_fmtPrice(product.originalPrice)}',
                            style: TextStyle(
                                fontSize: 12,
                                color: const Color(0xFF999999),
                                decoration: TextDecoration.lineThrough,
                                decorationColor: const Color(0xFF999999))),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // 热销条 + 马上抢
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF3E8),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Row(
                            children: [
                              Text('🔥',
                                  style: const TextStyle(fontSize: 11)),
                              const SizedBox(width: 2),
                              Text('热销$_salesText件',
                                  style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFFFF6E26))),
                            ],
                          ),
                        ),
                        const Spacer(),
                        GestureDetector(
                          // 直接走自己的转链API,不能直接开原始couponLink(那是数据源站的链接,佣金不归自己)
                          onTap: () => _openGoods(context, ref),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 18, vertical: 7),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(colors: [
                                Color(0xFF8B3DF0),
                                Color(0xFF7C3AED)
                              ]),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text('马上抢',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold)),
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
