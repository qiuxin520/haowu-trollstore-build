import '../../widgets/app_refresh.dart';
import 'package:dd_js_util/dd_js_util.dart';
import 'package:dd_js_util/model/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:loading_more_list_fast/loading_more_list_fast.dart';
import 'package:loading_more_list_library_fast/loading_more_list_library_fast.dart';

import '../../api/new/part.dart';
import '../../modals/dd/product.dart';
import '../../widgets/index.dart';
import '../../widgets/loading/custom_loading_more_widget.dart';
import '../index.dart' as pages;
import '../../widgets/immersive_status_bar.dart';

/// 百亿补贴(参考 ffquan 单页样式重做):
/// 红色 banner 头(#f52157) + 灰底(#f5f5f5) + 单列横向卡(左图右文,
/// 标题带店铺角标/补贴标签,已补贴X元|已售X件,底部"补贴抢购价"大红字 +
/// 右侧金色"去抢购"半圆胶囊) + 底部固定"立即分享"按钮 + 返回顶部悬浮钮
class ByBtIndex extends StatefulWidget {
  final int activityId;

  const ByBtIndex({super.key, this.activityId = 268});

  @override
  State<ByBtIndex> createState() => _ByBtIndexState();
}

class _ByBtIndexState extends State<ByBtIndex> {
  final _scrollController = ScrollController();

  ///列表数据源(必须在 initState 创建一次!
  ///若在 build 里 new,滚动 230px 触发返回顶部按钮 setState 重建时
  ///会换掉已加载数据的 sourceList,导致列表变成整屏灰)
  late final _ByBtGoodsRepository _repository;

  bool _showBackTop = false;

  // 设计稿基准 750,按屏幕宽等比缩放
  double get _r => MediaQuery.of(context).size.width / 750;
  double _d(num v) => v * _r;

  @override
  void initState() {
    super.initState();
    _repository = _ByBtGoodsRepository(widget.activityId);
    _scrollController.addListener(() {
      final show = _scrollController.position.pixels >= 230;
      if (show != _showBackTop && mounted) {
        setState(() => _showBackTop = show);
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repository = _repository;
    return ImmersiveStatusBar(
      color: const Color(0xFFF52157),
      darkIcons: false,
      transparent: true,
      child: Scaffold(
      backgroundColor: context.isDarkModel ? const Color(0xFF121212) : const Color(0xfff5f5f5),
      body: Column(
        children: [
          // 固定沉浸式红色头部(状态栏+标题栏),与其他宫格一样延伸"到顶"
          _header(),
          Expanded(
            child: Stack(
              children: [
                AppRefresh(
                  onRefresh: () async {
                    await repository.refresh(true);
                  },
                  child: LoadingMoreCustomScrollView(
                    controller: _scrollController,
                    slivers: [
                      SliverToBoxAdapter(child: _banner()),
                      LoadingMoreSliverList(SliverListConfig<Product>(
                          itemBuilder: (ctx, item, index) => Consumer(
                                builder: (context, ref, _) => _ByBtCard(
                                  item,
                                  d: _d,
                                  onTap: () => _openGoods(context, ref, item),
                                ),
                              ),
                          sourceList: repository,
                          padding: EdgeInsets.fromLTRB(
                              _d(25), _d(24), _d(25), _d(30)),
                          indicatorBuilder: (context, status) {
                            return CustomLoadingMoreWidgetWithSliver(
                              context,
                              status,
                              retry: () {
                                repository.refresh(true);
                              },
                            );
                          },
                          extendedListDelegate:
                              const SliverWaterfallFlowDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 1))),
                    ],
                  ),
                ),
                _backTop(),
              ],
            ),
          ),
        ],
      ),
    ));
  }

  /// 沉浸式头部:红色渐变延伸到状态栏(与其他宫格一致"到顶"),返回键+标题
  Widget _header() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xfff52157), Color(0xffe01b4b)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(height: MediaQuery.of(context).padding.top),
          SizedBox(
            height: 44,
            child: Stack(
              children: [
                const Positioned(
                  left: 2,
                  top: 0,
                  bottom: 0,
                  child: BackButton(color: Colors.white),
                ),
                const Center(
                  child: Text(
                    '百亿补贴',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// banner 图(红色底+圆角,接在沉浸式头部下方)
  Widget _banner() {
    return Container(
      color: const Color(0xfff52157),
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(14, 6, 14, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: const Color(0xfff52157).withValues(alpha: .2),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.asset('assets/images/bybt-banner.png',
              width: double.infinity, fit: BoxFit.fitWidth),
        ),
      ),
    );
  }

  /// 点击卡片跳过详情页,直接走用户自己的转链API(好单库PID+relationId)跳淘宝
  void _openGoods(BuildContext context, WidgetRef ref, Product product) {
    final url = product.couponLink.trim().isNotEmpty
        ? product.couponLink
        : product.itemLink;
    pages.hdkOpenUrl(context, ref, url,
        itemId: product.goodsId, source: 'dtk', title: product.dtitle);
  }

  /// 返回顶部悬浮钮
  Widget _backTop() {
    if (!_showBackTop) return const SizedBox.shrink();
    return Positioned(
      right: _d(30),
      bottom: _d(150),
      child: GestureDetector(
        onTap: () {
          _scrollController.animateTo(0,
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOut);
        },
        child: Container(
          width: _d(60),
          height: _d(60),
          decoration: const BoxDecoration(
              color: Color(0x80000000), shape: BoxShape.circle),
          child: Icon(Icons.arrow_upward,
              color: Colors.white, size: _d(30)),
        ),
      ),
    );
  }

  /// 底部固定"立即分享"按钮(点击复制分享文案,暂隐藏)
  // ignore: unused_element
  Widget _shareBar() {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: GestureDetector(
        onTap: () async {
          await Clipboard.setData(const ClipboardData(
              text:
                  '聚划算发补贴福利了,大牌正品,买贵必赔,小伙伴们快来抢购吧~'));
          toast('复制成功,快分享给小伙伴吧~');
        },
        child: Container(
          padding: EdgeInsets.symmetric(vertical: _d(13)),
          child: Container(
            height: _d(80),
            margin: EdgeInsets.symmetric(horizontal: _d(56)),
            decoration: BoxDecoration(
              color: const Color(0xffff6a37),
              borderRadius: BorderRadius.circular(_d(43)),
            ),
            alignment: Alignment.center,
            child: Text('立即分享',
                style: TextStyle(
                    color: const Color(0xffffeddf),
                    fontSize: _d(32),
                    fontWeight: FontWeight.w600)),
          ),
        ),
      ),
    );
  }
}

class _ByBtGoodsRepository extends LoadingMoreBase<Product> {
  final int activityId;

  _ByBtGoodsRepository(this.activityId);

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
    final list = await MyNewApiByDtkActivityGoods().request(RequestParams(
        showDefaultLoading: false,
        data: {
          "activityId": "$activityId",
          "pageId": "$_page",
          "pageSize": "20"
        }));
    if (list.isNotEmpty) {
      addAll(list);
      _page++;
      _hasMore = list.length >= 20;
      return true;
    }
    //空数据也视为加载成功(显示"暂时没有数据"),而不是报错
    _hasMore = false;
    return true;
  }

  @override
  bool get hasMore => _hasMore;
}

/// 单列横向商品卡(图左文右)
class _ByBtCard extends StatelessWidget {
  final Product product;
  final void Function() onTap;

  // 750 设计稿换算函数
  final double Function(num) d;

  const _ByBtCard(this.product, {required this.d, required this.onTap});

  String _fmtPrice(num v) {
    final s = v.toString();
    return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
  }

  /// 已补贴金额:券额优先,其次一口价与到手价差;都为 0 时返回 null
  num? get _subsidy {
    if (product.couponPrice > 0) return product.couponPrice;
    final diff = product.originalPrice - product.actualPrice;
    if (diff > 0) return diff;
    return null;
  }

  /// 已售件数(万以上缩写)
  String get _salesText {
    final v = product.monthSales;
    if (v >= 10000) {
      final w = v / 10000;
      return w == w.roundToDouble()
          ? '${w.round()}万'
          : '${w.toStringAsFixed(1)}万';
    }
    return '${v.round()}';
  }

  @override
  Widget build(BuildContext context) {
    final picSize = d(272);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: EdgeInsets.only(bottom: d(25)),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(d(8)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 左侧主图
            SizedBox(
              width: picSize,
              height: picSize,
              child: SimpleImage(
                url: product.mainPic,
                radius: BorderRadius.circular(d(8)),
              ),
            ),
            // 右侧内容
            Expanded(
              child: SizedBox(
                height: picSize,
                child: Stack(
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                          d(17), d(18), 0, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 标题(前带店铺角标)
                          Row(
                            children: [
                              _shopBadge(),
                              SizedBox(width: d(10)),
                              Expanded(
                                child: Text(
                                  product.dtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: d(26),
                                      color: const Color(0xff17233d)),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: d(16)),
                          // 补贴标签
                          Row(children: _tags()),
                          SizedBox(height: d(20)),
                          // 已补贴 | 已售
                          Row(
                            children: [
                              Text(
                                _subsidy != null
                                    ? '已补贴${_fmtPrice(_subsidy!)}元'
                                    : '百亿补贴正品保障',
                                style: TextStyle(
                                    fontSize: d(24),
                                    color: const Color(0xff333333)),
                              ),
                              Container(
                                width: d(2),
                                height: d(24),
                                margin:
                                    EdgeInsets.symmetric(horizontal: d(24)),
                                color: const Color(0xffd8d8d8),
                              ),
                              Text('已售$_salesText件',
                                  style: TextStyle(
                                      fontSize: d(24),
                                      color: const Color(0xff333333))),
                            ],
                          ),
                        ],
                      ),
                    ),
                    // 底部:补贴抢购价 + 去抢购
                    Positioned(
                      left: d(17),
                      right: 0,
                      bottom: d(22),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('补贴抢购价',
                                    style: TextStyle(
                                        fontSize: d(24),
                                        color: const Color(0xff333333))),
                                Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.baseline,
                                  textBaseline: TextBaseline.alphabetic,
                                  children: [
                                    Text('¥',
                                        style: TextStyle(
                                            fontSize: d(26),
                                            color: const Color(0xffff4443),
                                            fontWeight: FontWeight.bold)),
                                    Text(_fmtPrice(product.actualPrice),
                                        style: TextStyle(
                                            fontSize: d(40),
                                            color: const Color(0xffff4443),
                                            fontWeight: FontWeight.bold)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          _goButton(),
                        ],
                      ),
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

  /// 店铺角标(天猫红/淘宝橙)
  Widget _shopBadge() {
    final isTmall = product.shopType != 0;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: d(6), vertical: d(2)),
      decoration: BoxDecoration(
          color: isTmall ? const Color(0xfffc364a) : const Color(0xffff6a37),
          borderRadius: BorderRadius.circular(d(3))),
      child: Text(isTmall ? '天猫' : '淘宝',
          style: TextStyle(color: Colors.white, fontSize: 9)),
    );
  }

  /// 补贴标签组
  List<Widget> _tags() {
    Widget tag(String text) => Container(
          padding: EdgeInsets.symmetric(horizontal: d(10)),
          height: d(30),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xfffff2ed),
            border: Border.all(color: const Color(0xffffccba), width: d(1)),
            borderRadius: BorderRadius.circular(d(3)),
          ),
          child: Text(text,
              style: TextStyle(
                  fontSize: d(24), color: const Color(0xffff4400))),
        );
    return [
      tag('百亿补贴'),
      SizedBox(width: d(10)),
      tag('买贵必赔'),
    ];
  }

  /// 金色"去抢购"半圆胶囊(贴卡片右缘)
  Widget _goButton() {
    // 走自己的转链API,不能直接开列表原始链接(未绑定PID,佣金不归自己)
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: d(145),
        height: d(66),
        alignment: Alignment.centerLeft,
        padding: EdgeInsets.only(left: d(28)),
        decoration: BoxDecoration(
            color: const Color(0xffffd676),
            borderRadius:
                BorderRadius.horizontal(left: Radius.circular(d(66)))),
        child: Text('去抢购',
            style: TextStyle(
                color: const Color(0xff8f2121),
                fontSize: d(28),
                fontWeight: FontWeight.bold)),
      ),
    );
  }
}
