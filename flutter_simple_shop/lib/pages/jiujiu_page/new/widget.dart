import 'dart:convert';

import 'package:dd_js_util/dd_js_util.dart';
import 'package:dd_js_util/model/models.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:loading_more_list_fast/loading_more_list_fast.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../api/new/part.dart';
import '../../../index.dart';
import '../../../widgets/app_refresh.dart';
import '../../../widgets/index.dart';
import '../../../widgets/loading/custom_loading_more_widget.dart';
import 'repository.dart';
import '../../../widgets/immersive_status_bar.dart';

/// 9块9包邮(参考 ffquan 源码1:1还原):
/// 橙色渐变椭圆头 + 黄色"9"标题图 + 一级分类横滑(接口下发) + 二级分类横滑
/// + 近1小时疯抢横滑(真实top接口) + "为您精选"分隔图 + 双列商品卡(券后价/券额/已售/评论)
class JiuJiuIndex extends ConsumerStatefulWidget {
  const JiuJiuIndex({super.key});

  @override
  ConsumerState<JiuJiuIndex> createState() => _JiuJiuIndexState();
}

class _JiuJiuIndexState extends ConsumerState<JiuJiuIndex>
    with AutomaticKeepAliveClientMixin, SingleTickerProviderStateMixin {
  List<NineCategory> _categories = const [];
  TabController? _tabController;
  int _tabIndex = 0;
  bool _loaded = false;

  ///接口失败时的兜底分类(保证页面永远能用)
  static const _fallback = [
    NineCategory(id: 2, title: '推荐', subList: []),
    NineCategory(id: 9, title: '3.9元区', subList: []),
    NineCategory(id: 16, title: '9.9元区', subList: []),
    NineCategory(id: 23, title: '19.9元区', subList: []),
  ];

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    //缓存优先:分类几乎不变,命中直接渲染,后台再刷新
    List<NineCategory>? cached;
    try {
      final sp = await SharedPreferences.getInstance();
      final raw = sp.getString('nine_cate_cache_v1');
      if (raw != null && raw.isNotEmpty) {
        cached = (await decodeJsonSmart(raw) as List)
            .map(NineCategory.fromJson)
            .where((c) => c.title.isNotEmpty)
            .toList();
      }
    } catch (_) {
      cached = null;
    }
    if (!mounted) return;
    if (cached != null && cached.isNotEmpty) {
      setState(() {
        _categories = cached!;
        _initTabController();
      });
    }
    try {
      final list = await NineCateApi().request(
          const RequestParams(showDefaultLoading: false));
      if (!mounted) return;
      if (list.isNotEmpty) {
        setState(() {
          _categories = list;
          _initTabController();
        });
        //分类缓存有效期长(内容几乎不变),静默回写
        SharedPreferences.getInstance().then((sp) {
          sp.setString(
              'nine_cate_cache_v1', jsonEncode(list.map((e) => e.toJson()).toList()));
        }).catchError((_) {});
      } else if (cached == null) {
        setState(() {
          _categories = _fallback;
          _initTabController();
        });
      }
    } catch (_) {
      if (!mounted) return;
      if (_categories.isEmpty) {
        setState(() {
          _categories = _fallback;
          _initTabController();
        });
      }
    }
  }

  void _initTabController() {
    _tabController = TabController(length: _categories.length, vsync: this);
    _tabController!.addListener(() {
      if (_tabController!.indexIsChanging ||
          _tabController!.index != _tabIndex) {
        if (mounted) setState(() => _tabIndex = _tabController!.index);
      }
    });
    _loaded = true;
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final topH = 44.0 + 82.0 + MediaQuery.of(context).padding.top;
    return ImmersiveStatusBar(
      color: const Color(0xFFFF9032),
      darkIcons: false,
      transparent: true,
      child: Scaffold(
      backgroundColor: context.isDarkModel ? const Color(0xFF121212) : const Color(0xFFF5F5F5),
      body: Stack(
        children: [
          //橙色曲线背景(商品卡下方为灰底) 源码 #appMain:before
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: Container(
              height: topH + 150,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFFA033), Color(0xFFFF8030)],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                borderRadius: BorderRadius.vertical(
                    bottom: Radius.elliptical(
                        MediaQuery.of(context).size.width * 0.9, 70)),
              ),
            ),
          ),
          //内容(顶部让出固定头)
          if (_loaded)
            Positioned(
              left: 0,
              right: 0,
              top: topH,
              bottom: 0,
              child: TabBarView(
                controller: _tabController,
                children: _categories
                    .map((c) => _NineTab(
                        category: c, showHot: c.id == _categories.first.id))
                    .toList(),
              ),
            )
          else
            const Positioned.fill(
                child: Center(child: CircularProgressIndicator(color: Colors.white))),
          _header(context),
        ],
      ),
    ));
  }

  /// 固定头部:返回 + "9"标题图 + 一级/二级分类 tab
  Widget _header(BuildContext context) {
    final cat = _loaded && _tabIndex < _categories.length
        ? _categories[_tabIndex]
        : null;
    return Positioned(
      left: 0,
      right: 0,
      top: 0,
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
                    child: BackButton(color: Colors.white)),
                Center(
                  child: Image.asset('assets/images/nine_title.png',
                      height: 30, fit: BoxFit.contain),
                ),
              ],
            ),
          ),
          //一级分类 tab(源码 nav)
          SizedBox(
            height: 40,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  for (var i = 0; i < _categories.length; i++)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _tabController?.animateTo(i),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        alignment: Alignment.center,
                        child: Text(
                          _categories[i].title,
                          style: TextStyle(
                            color: i == _tabIndex
                                ? Colors.white
                                : Colors.white.withValues(alpha: .62),
                            fontSize: 15,
                            fontWeight: i == _tabIndex
                                ? FontWeight.bold
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          //二级分类 tab(源码 twoNav,仅在有数据时显示)
          if (cat != null && cat.subList.isNotEmpty)
            SizedBox(
              height: 42,
              child: _SubCategoryBar(category: cat, tabIndex: _tabIndex),
            ),
        ],
      ),
    );
  }

  @override
  bool get wantKeepAlive => true;
}

///二级分类横滑条:每个一级分类独立管理选中项
class _SubCategoryBar extends StatefulWidget {
  final NineCategory category;
  final int tabIndex;
  const _SubCategoryBar({required this.category, required this.tabIndex});

  @override
  State<_SubCategoryBar> createState() => _SubCategoryBarState();
}

class _SubCategoryBarState extends State<_SubCategoryBar> {
  int _selected = 0; //0=全部

  @override
  Widget build(BuildContext context) {
    final items = <NineSubCategory>[
      const NineSubCategory(id: 0, title: '全部'),
      ...widget.category.subList,
    ];
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(width: 8),
      itemBuilder: (context, i) {
        final active = i == _selected;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _selected = i),
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                color: active
                    ? Colors.white.withValues(alpha: .28)
                    : Colors.transparent,
                border: active
                    ? Border.all(color: Colors.white.withValues(alpha: .8))
                    : null,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(items[i].title,
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: active ? FontWeight.bold : FontWeight.normal)),
            ),
          ),
        );
      },
    );
  }
}

///单个一级分类页:疯抢横滑 + 为您精选分隔 + 双列卡片
class _NineTab extends ConsumerStatefulWidget {
  final NineCategory category;
  final bool showHot;
  const _NineTab({required this.category, required this.showHot});

  @override
  ConsumerState<_NineTab> createState() => _NineTabState();
}

class _NineTabState extends ConsumerState<_NineTab>
    with AutomaticKeepAliveClientMixin {
  late final JiujiuRepository _repository;

  @override
  void initState() {
    super.initState();
    _repository = JiujiuRepository(cid: widget.category.id);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListenableBuilder(
      listenable: _repository,
      builder: (context, _) {
        return AppRefresh(
          onRefresh: () async {
            await _repository.refresh(true);
          },
          child: LoadingMoreCustomScrollView(
            slivers: [
              if (widget.showHot) SliverToBoxAdapter(child: _hotSection()),
              SliverToBoxAdapter(child: _logoDivider()),
              LoadingMoreSliverList(SliverListConfig<NineGoods>(
                  itemBuilder: (ctx, item, index) => _NineGoodsCard(item),
                  sourceList: _repository,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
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
                      SliverWaterfallFlowDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8))),
            ],
          ),
        );
      },
    );
  }

  /// 近1小时疯抢(真实top接口数据,缓存优先秒显)
  Widget _hotSection() {
    return const _HotSection();
  }

  /// "为您精选"分隔图(源码 h3bt 切图)
  Widget _logoDivider() {
    return SizedBox(
      height: 54,
      child: Center(
        child: Image.asset('assets/images/nine_divider.png', height: 44),
      ),
    );
  }

  @override
  bool get wantKeepAlive => true;
}

///近1小时疯抢区:缓存优先(30 分钟内直接秒显),后台拉新后覆盖
class _HotSection extends StatefulWidget {
  const _HotSection();

  @override
  State<_HotSection> createState() => _HotSectionState();
}

class _HotSectionState extends State<_HotSection> {
  NineTopData _data = NineTopData.empty;
  bool _fetched = false;

  static const _cacheKey = 'nine_top_cache_v1';
  static const _cacheTtlMs = 30 * 60 * 1000;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    //1)缓存优先
    try {
      final sp = await SharedPreferences.getInstance();
      final raw = sp.getString(_cacheKey);
      if (raw != null && raw.isNotEmpty) {
        final m = await decodeJsonSmart(raw) as Map<String, dynamic>;
        final ts = (m['ts'] as num?)?.toInt() ?? 0;
        if (DateTime.now().millisecondsSinceEpoch - ts <= _cacheTtlMs) {
          final cached = NineTopData.fromJson(m);
          if (mounted && cached.goodsList.isNotEmpty && _data.goodsList.isEmpty) {
            setState(() => _data = cached);
          }
        }
      }
    } catch (_) {}
    //2)网络拉新
    try {
      final fresh = await NineTopApi()
          .request(const RequestParams(showDefaultLoading: false));
      if (!mounted) return;
      _fetched = true;
      if (fresh.goodsList.isNotEmpty) {
        setState(() => _data = fresh);
        SharedPreferences.getInstance().then((sp) {
          sp.setString(_cacheKey, jsonEncode({
            'ts': DateTime.now().millisecondsSinceEpoch,
            //fromJson 走 _ninePayload,取的是 data 字段,所以包一层
            'data': {
              'robbingNum': fresh.robbingNum,
              'goodsList': fresh.goodsList.map((e) => e.toJson()).toList(),
            },
          }));
        }).catchError((_) {});
      }
    } catch (_) {
      _fetched = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data.goodsList.isEmpty) {
      //无缓存且没拉到网络数据:网络请求中显示占位高度,失败静默隐藏
      return SizedBox(
          height: _fetched ? 0 : 176, child: _fetched ? null : const SizedBox.shrink());
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
          child: Row(
            children: [
              const Text('近1小时疯抢',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.bold)),
              const SizedBox(width: 8),
              const Icon(Icons.local_fire_department,
                  size: 14, color: Color(0xFFFFF0B0)),
              Text('${_fmtNum(data.robbingNum)}人正在抢',
                  style: const TextStyle(
                      color: Color(0xFFFFF0B0), fontSize: 11)),
            ],
          ),
        ),
        SizedBox(
          height: 176,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
            itemCount: data.goodsList.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, i) => _HotCard(data.goodsList[i]),
          ),
        ),
      ],
    );
  }
}

///横滑爆款卡:图 + 疯抢X件角标 + 标题 + 价
class _HotCard extends StatelessWidget {
  final NineGoods p;
  const _HotCard(this.p);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      //DetailExtra 秒开:列表数据直接渲染详情首屏,后台再补券链
      onTap: () =>
          context.push('/goods', extra: DetailExtra(product: p.toProduct())),
      child: Container(
        width: 116,
        padding: const EdgeInsets.all(5),
        decoration:
            BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: SizedBox(
                    width: 106,
                    height: 106,
                    child: SimpleImage(url: p.pic.isNotEmpty ? '${p.pic}_310x310.jpg' : p.pic),
                  ),
                ),
                if (p.special.isNotEmpty)
                  Positioned(
                    left: 0,
                    top: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      color: const Color(0xFFFE3738),
                      child: Text(p.special,
                          style: const TextStyle(color: Colors.white, fontSize: 8)),
                    ),
                  ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: -8,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                            colors: [Color(0xFFFFBE50), Color(0xFFFF570C)]),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text('疯抢${_fmtNum(p.sales)}件',
                          style: const TextStyle(color: Colors.white, fontSize: 9)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(p.dtitle.isEmpty ? p.title : p.dtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFF333333), fontSize: 11)),
            const SizedBox(height: 2),
            Text.rich(TextSpan(children: [
              const TextSpan(
                  text: '¥',
                  style: TextStyle(
                      color: Color(0xFFFE3738),
                      fontSize: 11,
                      fontWeight: FontWeight.bold)),
              TextSpan(
                  text: '${_fmtPrice(p.finalPrice)}',
                  style: const TextStyle(
                      color: Color(0xFFFE3738),
                      fontSize: 15,
                      fontWeight: FontWeight.bold)),
              TextSpan(
                  text: '  ¥${_fmtPrice(p.originPrice)}',
                  style: const TextStyle(
                      color: Color(0xFF999999),
                      fontSize: 9,
                      decoration: TextDecoration.lineThrough)),
            ])),
          ],
        ),
      ),
    );
  }
}

///双列白色商品卡(参考站 listTmp)
class _NineGoodsCard extends StatelessWidget {
  final NineGoods p;
  const _NineGoodsCard(this.p);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      //DetailExtra 秒开:同上
      onTap: () =>
          context.push('/goods', extra: DetailExtra(product: p.toProduct())),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(8)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
                aspectRatio: 1,
                child: SimpleImage(
                    url: p.pic.isNotEmpty ? '${p.pic}_310x310.jpg' : p.pic)),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 7, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  //标题(带店铺标)
                  Row(
                    children: [
                      _shopTag(p.shopType),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(p.dtitle.isEmpty ? p.title : p.dtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Color(0xFF333333), fontSize: 13)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  //券后价 + 划线原价
                  Text.rich(TextSpan(children: [
                    const TextSpan(
                        text: '券后',
                        style:
                            TextStyle(color: Color(0xFF666666), fontSize: 10)),
                    const TextSpan(
                        text: ' ¥',
                        style: TextStyle(
                            color: Color(0xFFFE3738),
                            fontSize: 11,
                            fontWeight: FontWeight.bold)),
                    TextSpan(
                        text: '${_fmtPrice(p.finalPrice)}',
                        style: const TextStyle(
                            color: Color(0xFFFE3738),
                            fontSize: 17,
                            fontWeight: FontWeight.bold)),
                    TextSpan(
                        text: '  ¥${_fmtPrice(p.originPrice)}',
                        style: const TextStyle(
                            color: Color(0xFF999999),
                            fontSize: 10,
                            decoration: TextDecoration.lineThrough)),
                  ])),
                  const SizedBox(height: 5),
                  //券标 + 一级标签
                  Row(
                    children: [
                      if (p.coupon > 0)
                        Container(
                          height: 17,
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(colors: [
                              Color(0xFFFF8873),
                              Color(0xFFFF4F4F)
                            ]),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text('券 ${_fmtPrice(p.coupon)}元',
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 9.5)),
                        ),
                      if (p.labelOne.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Text(p.labelOne,
                            style: const TextStyle(
                                color: Color(0xFFFF3560), fontSize: 9.5)),
                      ],
                    ],
                  ),
                  const SizedBox(height: 5),
                  //已售 + 评论(源码 scale 行)
                  Row(
                    children: [
                      Text('已售${_fmtNum(p.sales)}',
                          style: const TextStyle(
                              color: Color(0xFF888888), fontSize: 9.5)),
                      const SizedBox(width: 8),
                      Text('评论${_fmtNum(p.comment)}',
                          style: const TextStyle(
                              color: Color(0xFF888888), fontSize: 9.5)),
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

  Widget _shopTag(int type) {
    if (type == 1) return _tag('T', const Color(0xFFFF0036));
    if (type == 3) return _tag('P', const Color(0xFFFF5B00));
    return _tag('淘', const Color(0xFFFF8800));
  }

  Widget _tag(String text, Color color) {
    return Container(
      width: 14,
      height: 14,
      alignment: Alignment.center,
      decoration:
          BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
      child: Text(text,
          style: const TextStyle(
              color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
    );
  }
}

///数值缩写:源码 digitalAbbNumber,1万以上显示 x.x万
String _fmtNum(num v) {
  if (v >= 10000) {
    final w = v / 10000;
    return w == w.roundToDouble() ? '${w.round()}万' : '${w.toStringAsFixed(1)}万';
  }
  return '${v.round()}';
}

///价格格式化:去掉无意义的小数末尾0
String _fmtPrice(double v) {
  if (v == v.roundToDouble()) return '${v.round()}';
  return v.toStringAsFixed(2).replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
}
