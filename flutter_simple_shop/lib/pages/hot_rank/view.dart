import '../../widgets/app_refresh.dart';
import 'dart:async';
import 'dart:convert';

import 'package:dd_js_util/dd_js_util.dart';
import 'package:dd_js_util/model/models.dart';
import 'package:flutter/material.dart';
import 'package:loading_more_list_fast/loading_more_list_fast.dart';
import 'package:loading_more_list_library_fast/loading_more_list_library_fast.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../api/new/part.dart';
import '../../../index.dart';
import '../../../modals/dd/product.dart';
import '../../../widgets/loading/custom_loading_more_widget.dart';
import '../../widgets/immersive_status_bar.dart';

///疯抢榜页面(参考站/crazyrobbery样式):橙色主题+榜单更新倒计时+TOP1-3领奖台+TOP4以后热度值列表
///数据来自大淘客top榜单API:rankType 1实时榜 2全天榜;cid 大淘客一级分类
class HotRankPage extends StatefulWidget {
  final int initialRank;

  const HotRankPage({super.key, this.initialRank = 1});

  @override
  State<HotRankPage> createState() => _HotRankPageState();
}

class _HotRankPageState extends State<HotRankPage>
    with SingleTickerProviderStateMixin {
  ///(rankType, cid, 标签) — 分类与参考站/crazyrobbery 的 page-goods-ranking-cate 一致
  static const _tabs = <(int, String, String)>[
    (1, '', '实时榜'),
    (2, '', '全天榜'),
    (1, '4', '居家日用'),
    (1, '6', '美食'),
    (1, '2', '母婴'),
    (1, '3', '美妆'),
    (1, '1', '女装'),
    (1, '8', '数码家电'),
    (1, '7', '文娱车品'),
    (1, '10', '内衣'),
    (1, '14', '家装家纺'),
    (1, '5', '鞋品'),
    (1, '9', '男装'),
    (1, '12', '配饰'),
    (1, '13', '户外运动'),
    (1, '11', '箱包'),
  ];

  late final TabController _tabController = TabController(
      length: _tabs.length,
      vsync: this,
      initialIndex: _tabs
          .indexWhere((e) => e.$1 == widget.initialRank)
          .clamp(0, _tabs.length - 1));

  @override
  Widget build(BuildContext context) {
    //参考站 1:1:顶部整块背景图(橙红渐变+同心圆光环,底部白色圆弧),
    //标题艺术字 + 横滑分类tab + 倒计时胶囊 + 榜单内容全部叠在背景图上
    return ImmersiveStatusBar(
      color: const Color(0xFFFF7E33),
      darkIcons: false,
      transparent: true,
      child: Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        foregroundColor: Colors.white,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(context).maybePop(),
            child: Center(
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.black26.withValues(alpha: .3),
                ),
                child: const Icon(Icons.chevron_left, color: Colors.white, size: 26),
              ),
            ),
          ),
        ),
      ),
      body: Stack(
        children: [
          //整页背景:上部橙色渐变,底部转浅灰(参考站榜单卡片区背景)
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFFF7E33), Color(0xFFFFA45B), Color(0xFFFFA45B)],
                    stops: [0, 0.45, 1]),
              ),
            ),
          ),
          //顶部装饰背景图(只占顶部,底部白色圆弧衔接榜单卡片区)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Image.asset('assets/images/rank_header_bg.png',
                width: double.infinity, fit: BoxFit.fill,
                height: MediaQuery.of(context).size.width * 0.693),
          ),
          //内容:标题图 + tab + 榜单
          Positioned.fill(
            child: Column(
              children: [
                //状态栏 + 标题艺术字(参考站 .tit-img 居中)
                SizedBox(height: MediaQuery.of(context).padding.top),
                SizedBox(
                  height: 52,
                  child: Center(
                    child: Image.asset('assets/images/rank_title.png',
                        height: 30, fit: BoxFit.contain),
                  ),
                ),
                //横滑分类tab:半透明白字 + 选中白色下划线(参考站 .top-nav)
                TabBar(
                  controller: _tabController,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  indicatorColor: Colors.white,
                  indicatorWeight: 2,
                  indicatorSize: TabBarIndicatorSize.label,
                  dividerColor: Colors.transparent,
                  labelColor: Colors.white,
                  unselectedLabelColor: Colors.white60,
                  labelStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                  unselectedLabelStyle: const TextStyle(fontSize: 15),
                  tabs: _tabs.map((e) => Tab(text: e.$3)).toList(),
                ),
                //榜单内容
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children:
                        _tabs.map((e) => _RankItem(rankType: e.$1, cid: e.$2)).toList(),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ));
  }
}

class _RankItem extends StatefulWidget {
  final int rankType;
  final String cid;

  const _RankItem({required this.rankType, required this.cid});

  @override
  State<_RankItem> createState() => _RankItemState();
}

class _RankItemState extends State<_RankItem>
    with AutomaticKeepAliveClientMixin {
  late final _repository = _HotRankRepository(widget.rankType, widget.cid);

  Timer? _timer;
  Duration _remaining = const Duration(minutes: 10);
  int? _refreshedNode; // 已触发过刷新次的节点(Buffer),避免归零期间重复拉数据

  @override
  void initState() {
    super.initState();
    _tick();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  ///榜单更新倒计时:与线上 /crazyrobbery 完全一致,10分钟一轮。
  ///线上 app.js 真实算法(getNowTime):
  ///  minute   = now.getMinutes()
  ///  nextNode = 10*floor(minute/10) + 9        // 09/19/29/39/49/59 分
  ///  now.setMinutes(nextNode, 59, 0); target = now + 1s  // 即下一个10分钟整点
  ///  nowTime = target - now; 每秒递减,显示 分/秒
  ///注意:本地旧 HTML 源码里是 20 分钟算法(ceil/20),线上已改 10 分钟,以线上为准。
  void _tick() {
    final now = DateTime.now();
    final nextNode = 10 * (now.minute ~/ 10) + 9; // 09/19/29/39/49/59
    // setMinutes(nextNode, 59, 0) + 1s = 下一个10分钟整点
    final target = DateTime(now.year, now.month, now.day, now.hour, nextNode, 59)
        .add(const Duration(seconds: 1));
    var diff = target.difference(now);
    if (diff.isNegative) diff = Duration.zero;
    if (mounted) {
      setState(() => _remaining = diff);
    }
    // 倒计时归零:重新拉榜单(网站此时 getGoodsList + 重新计时),同一节点只触发一次
    if (diff == Duration.zero && _refreshedNode != nextNode) {
      _refreshedNode = nextNode;
      _repository.refresh(true);
    }
  }

  String get _remainingText {
    final m = _remaining.inMinutes;
    final s = _remaining.inSeconds % 60;
    return '$m 分 ${s.toString().padLeft(2, '0')} 秒';
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return AppRefresh(
      onRefresh: () async {
        await _repository.refresh(true);
      },
      child: LoadingMoreCustomScrollView(
        slivers: [
          //榜单更新倒计时
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 4),
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFF58146).withValues(alpha: .9),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text('距离下次排名更新还有 $_remainingText',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w500)),
              ),
            ),
          ),
        ),
        LoadingMoreSliverList(SliverListConfig<Product>(
          itemBuilder: (ctx, item, index) {
            //首行渲染TOP1-3领奖台(展示榜单前三:左2中1右3)
            if (index == 0) {
              if (_repository.length >= 3) {
                return _TopThree(
                    second: _repository[0],
                    first: _repository[1],
                    third: _repository[2]);
              }
              return const SizedBox.shrink();
            }
            if (index <= 2) return const SizedBox.shrink();
            return _CrazyCard(item, rank: index + 1);
          },
          sourceList: _repository,
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          indicatorBuilder: (context, status) {
            return CustomLoadingMoreWidgetWithSliver(
              context,
              status,
              //空态给一个可用的重新加载按钮(替代无效的"浏览购物")
              emptyChild: FilledButton(
                onPressed: () {
                  _repository.refresh(true);
                },
                child: const Text('重新加载'),
              ),
              retry: () {
                _repository.refresh(true);
              },
            );
          },
        )),
      ],
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  bool get wantKeepAlive => true;
}

class _HotRankRepository extends LoadingMoreBase<Product> {
  final int rankType;
  final String cid;

  _HotRankRepository(this.rankType, this.cid);

  int _page = 1;
  bool _hasMore = true;
  bool _bypassCache = false;

  ///本地首屏缓存有效期:10 分钟(榜单数据时效性强)
  static const _cacheTtlMs = 10 * 60 * 1000;
  String get _cacheKey => 'hotrank_cache_v1_${rankType}_$cid';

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
    //大淘客上游在榜单刷新窗口偶发返回空列表或瞬时失败(参考站也存在),首页最多自动重试2次再定论
    final maxAttempts = _page == 1 ? 3 : 1;
    List<Product> list = [];
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      final isLast = attempt == maxAttempts;
      try {
        list = await MyNewApiByTopGoods().request(RequestParams(
            showDefaultLoading: false,
            data: {
              "rankType": "$rankType",
              if (cid.isNotEmpty) "cid": cid,
              "pageId": "$_page",
              "pageSize": "20"
            }));
        if (isLast || _page != 1 || list.isNotEmpty) break;
        //首页返回空列表:等待片刻重试,避免榜单刷新瞬间误显示"暂时没有数据"
        await Future.delayed(const Duration(milliseconds: 1200));
      } catch (e) {
        if (isLast) rethrow;
        await Future.delayed(Duration(milliseconds: 1200 * attempt));
      }
    }
    if (list.isNotEmpty) {
      addAll(list);
      if (_page == 1) _writeCache(list);
      _page++;
      _hasMore = list.length >= 20;
      return true;
    }
    //空数据也视为加载成功(显示"暂时没有数据"和重新加载按钮),而不是报错
    _hasMore = false;
    return true;
  }

  @override
  bool get hasMore => _hasMore;
}

String _fmtPrice(num v) => v % 1 == 0 ? v.toInt().toString() : v.toString();

///TOP1-3领奖台:左(TOP2) 中(TOP1,稍大) 右(TOP3)
class _TopThree extends StatelessWidget {
  final Product first;
  final Product second;
  final Product third;

  const _TopThree(
      {required this.first, required this.second, required this.third});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(child: _podiumCard(context, second, 2, 86)),
          const SizedBox(width: 8),
          Expanded(child: _podiumCard(context, first, 1, 118)),
          const SizedBox(width: 8),
          Expanded(child: _podiumCard(context, third, 3, 86)),
        ],
      ),
    );
  }

  Widget _podiumCard(BuildContext context, Product item, int rank,
      double imageHeight) {
    return GestureDetector(
      onTap: () {
        NavigatorUtil.gotoGoodsDetailPage(context, item.id.toString(),
            newViewPage: true, product: item);
      },
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: context.isDarkModel
              ? const Color(0xFF242631)
              : Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                SizedBox(
                  width: double.infinity,
                  height: imageHeight,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SimpleImage(
                      url: MImageUtils.magesProcessor(item.mainPic),
                      radius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                Positioned(
                  top: -4,
                  left: -6,
                  child: _topBadge(rank, small: false),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                      colors: [Color(0xFFFF5B23), Color(0xFFFF9A3D)]),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('2小时热度值${item.twoHoursSales.toInt()}',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              item.dtitle.trim().isNotEmpty ? item.dtitle.trim() : item.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: context.isDarkModel
                      ? Colors.white
                      : const Color(0xFF333333)),
            ),
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text('¥${_fmtPrice(item.actualPrice)}',
                    style: const TextStyle(
                        color: Color(0xFFE4002B),
                        fontSize: 16,
                        fontWeight: FontWeight.bold)),
                const SizedBox(width: 2),
                const Text('券后',
                    style: TextStyle(color: Color(0xFFE4002B), fontSize: 10)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

///TOP角标(橙色绶带)
Widget _topBadge(int rank, {bool small = true}) {
  return Container(
    padding: EdgeInsets.symmetric(
        horizontal: small ? 5 : 7, vertical: small ? 2 : 3),
    decoration: const BoxDecoration(
      gradient: LinearGradient(colors: [Color(0xFFFF3D00), Color(0xFFFF7A1F)]),
      borderRadius: BorderRadius.only(
        topLeft: Radius.circular(8),
        bottomRight: Radius.circular(8),
      ),
    ),
    child: Text('TOP\n${rank.toString().padLeft(2, '0')}',
        textAlign: TextAlign.center,
        style: TextStyle(
            color: Colors.white,
            fontSize: small ? 9 : 11,
            fontWeight: FontWeight.bold,
            height: 1.1)),
  );
}

///TOP4以后的列表卡片:左图 + TOP角标/标题 + 券 + 券后价 + 热度值条 + 立即抢
class _CrazyCard extends StatelessWidget {
  final Product item;
  final int rank;

  const _CrazyCard(this.item, {required this.rank});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        NavigatorUtil.gotoGoodsDetailPage(context, item.id.toString(),
            newViewPage: true, product: item);
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: context.isDarkModel
              ? const Color(0xFF242631)
              : Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 104,
              height: 104,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SimpleImage(
                  url: MImageUtils.magesProcessor(item.mainPic),
                  radius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _topBadge(rank),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          item.dtitle.trim().isNotEmpty
                              ? item.dtitle.trim()
                              : item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: context.isDarkModel
                                  ? Colors.white
                                  : const Color(0xFF333333)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (item.couponPrice > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xFFE4002B)),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text('券 ${_fmtPrice(item.couponPrice)}元',
                          style: const TextStyle(
                              color: Color(0xFFE4002B), fontSize: 10)),
                    ),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text('¥${_fmtPrice(item.actualPrice)}',
                          style: const TextStyle(
                              color: Color(0xFFE4002B),
                              fontSize: 18,
                              fontWeight: FontWeight.bold)),
                      const SizedBox(width: 2),
                      const Text('券后',
                          style: TextStyle(
                              color: Color(0xFFE4002B), fontSize: 11)),
                      const SizedBox(width: 6),
                      if (item.originalPrice > item.actualPrice)
                        Text('¥${_fmtPrice(item.originalPrice)}',
                            style: TextStyle(
                                color: Colors.grey[500],
                                fontSize: 12,
                                decoration: TextDecoration.lineThrough)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 30,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(colors: [
                              Color(0xFFFF5B23),
                              Color(0xFFFF9A3D)
                            ]),
                            borderRadius: BorderRadius.circular(15),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                              '近2小时热度值 ${item.twoHoursSales.toInt()}',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        height: 30,
                        padding:
                            const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [
                            Color(0xFFFF4D00),
                            Color(0xFFFF9500)
                          ]),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        alignment: Alignment.center,
                        child: const Text('立即抢',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold)),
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
}
