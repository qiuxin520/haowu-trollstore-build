// Flutter imports:
import '../../widgets/sheep_loading_widget.dart';
import 'package:dd_js_util/dd_js_util.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../modals/dd/product.dart';
import '../../util/index.dart';
import '../../widgets/index.dart';
import 'riverpod.dart';
import '../../widgets/app_refresh.dart';
import '../../widgets/immersive_status_bar.dart';

///折上折页(参考 ffquan「折上折」单页 1:1 重做):
///紫色标题栏(#8e00d7) + banner图 + 品红"全网更新"胶囊 + 横滑分类tab
///+ 推荐位"今日必抢"横滑(双拼色角标: 淘抢购+折上X折) + "为你精选"单列横卡
class ZheIndex extends ConsumerStatefulWidget {
  const ZheIndex({super.key});

  @override
  ZheIndexState createState() => ZheIndexState();
}

class ZheIndexState extends ConsumerState<ZheIndex> {
  ///设计稿 750px → 实际宽度 换算
  double d(num v) => v * context.screenWidth / 750;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      ref.read(zheRiverpod).onTabChange(0, force: true);
      ref.read(zheRiverpod).loadToday();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(zheRiverpod);
    final tabNames = <String>['推荐', ...kZheCates.map((e) => e.$2)];
    return ImmersiveStatusBar(
      color: const Color(0xff8e00d7),
      darkIcons: false,
      child: Scaffold(
      backgroundColor: const Color(0xfff5f5f9),
      body: Column(
        children: [
          _ZheTitleBar(d: d),
          _ZheTabBar(
            d: d,
            names: tabNames,
            current: state.tabIndex,
            onTap: (i) => ref.read(zheRiverpod).onTabChange(i),
          ),
          Expanded(
            child: AppRefresh(
              onRefresh: () => ref.read(zheRiverpod).refresh(),
              child: NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  if (n.metrics.pixels >=
                      n.metrics.maxScrollExtent - 300) {
                    ref.read(zheRiverpod).nextPage();
                  }
                  return false;
                },
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(child: _banner()),
                    if (state.tabIndex == 0) ..._todaySection(state),
                    SliverToBoxAdapter(
                        child: _choiceTitle(state.tabIndex == 0)),
                    _buildGoods(state),
                    if (!state.loading && !state.hasMore)
                      const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Center(
                              child: Text('— 没有更多了 —',
                                  style: TextStyle(
                                      fontSize: 12, color: Colors.grey))),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ));
  }

  ///banner大图 + 白色大字标题 + 底部品红"全网更新"胶囊
  Widget _banner() {
    final w = context.screenWidth;
    return SizedBox(
      width: w,
      height: d(336),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/zsz-banner.png', fit: BoxFit.cover),
          //大字标题(参考图样式)
          Positioned(
            top: d(126),
            left: d(20),
            right: d(20),
            child: Center(
              child: Text('精选聚划算爆品  领券再享折上折',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: d(40),
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1)),
            ),
          ),
          Positioned(
            bottom: d(45),
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                height: d(40),
                padding: EdgeInsets.symmetric(horizontal: d(20)),
                decoration: BoxDecoration(
                  color: const Color(0xffff19e0),
                  borderRadius: BorderRadius.circular(d(20)),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Image.asset('assets/images/zsz-clock.png',
                      width: d(22), height: d(22)),
                  SizedBox(width: d(4)),
                  Text(ref.read(zheRiverpod).updateText,
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: d(24),
                          fontWeight: FontWeight.w400)),
                ]),
              ),
            ),
          ),
        ],
      ),
    );
  }

  ///"今日必抢"(火焰标题 + 灰色副标) + 横滑小卡
  List<Widget> _todaySection(ZheState state) {
    return [
      SliverToBoxAdapter(child: _todayHeader()),
      SliverToBoxAdapter(child: _todayList(state.todayList)),
    ];
  }

  Widget _todayHeader() {
    return Container(
      height: d(72),
      padding: EdgeInsets.only(left: d(50)),
      alignment: Alignment.centerLeft,
      child: Row(children: [
        Image.asset('assets/images/zsz-flare.png',
            width: d(24), height: d(32)),
        SizedBox(width: d(10)),
        Text('今日必抢',
            style: TextStyle(
                fontSize: d(30),
                fontWeight: FontWeight.bold,
                color: const Color(0xff333333))),
        SizedBox(width: d(10)),
        Text('折上再省不止5折',
            style: TextStyle(fontSize: d(22), color: const Color(0xff888888))),
      ]),
    );
  }

  ///今日必抢横滑卡: 白底圆角(图+标题+价格) + 双拼色"淘抢购|折上X折"角标
  Widget _todayList(List<Product> list) {
    if (list.isEmpty) return const SizedBox(height: 10);
    return SizedBox(
      height: d(368),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: d(14)),
        itemCount: list.length,
        separatorBuilder: (_, __) => SizedBox(width: d(10)),
        itemBuilder: (context, i) {
          final g = list[i];
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => NavigatorUtil.gotoGoodsDetailPage(
                context, g.id.toString(), product: g),
            child: Container(
              width: d(220),
              padding: EdgeInsets.all(d(10)),
              decoration: BoxDecoration(
                color: (Colors.white),
                borderRadius: BorderRadius.circular(d(16)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(d(8)),
                    child: SizedBox(
                      width: d(200),
                      height: d(200),
                      child: SimpleImage(url: g.mainPic),
                    ),
                  ),
                  SizedBox(height: d(8)),
                  SizedBox(
                    height: d(32),
                    child: Text(g.dtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: d(22),
                            color: const Color(0xff333333),
                            height: 1.4)),
                  ),
                  SizedBox(height: d(2)),
                  //价格行
                  Text.rich(
                      TextSpan(children: [
                        TextSpan(
                            text: '¥',
                            style: TextStyle(
                                fontSize: d(22),
                                color: const Color(0xfffe3738),
                                fontWeight: FontWeight.w500)),
                        TextSpan(
                            text: _fmt(g.actualPrice),
                            style: TextStyle(
                                fontSize: d(32),
                                color: const Color(0xfffe3738),
                                fontWeight: FontWeight.bold)),
                        const TextSpan(text: '  '),
                        TextSpan(
                            text: '¥${_fmt(g.originalPrice)}',
                            style: TextStyle(
                                fontSize: d(20),
                                color: const Color(0xffa7a7a7),
                                decoration: TextDecoration.lineThrough)),
                      ]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  SizedBox(height: d(2)),
                  //双拼角标: 左"淘抢购"粉紫渐变 + 右"折上X折"紫渐变
                  _doubleDiscountBadge(g),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  ///双拼色折扣角标(参考站样式: 左下粉紫渐变"淘抢购" + 右侧紫渐变"折上X折")
  Widget _doubleDiscountBadge(Product g) {
    return SizedBox(
      height: d(42),
      width: d(200),
      child: Stack(
        children: [
          //右侧"折上X折"
          Positioned(
            right: 0,
            top: d(10),
            child: Container(
              height: d(34),
              padding: EdgeInsets.only(left: d(76), right: d(10)),
              alignment: Alignment.centerRight,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [
                  Color(0xff9c00ff),
                  Color(0xffc110ff),
                ]),
                boxShadow: [
                  BoxShadow(
                      color: const Color(0xffe000ff).withValues(alpha: .31),
                      blurRadius: d(8),
                      offset: Offset(0, d(2))),
                ],
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(d(18)),
                  topRight: Radius.circular(d(18)),
                  bottomRight: Radius.circular(d(18)),
                ),
              ),
              child: Text('折上${_zhe(g)}折',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: d(20),
                      fontWeight: FontWeight.w500)),
            ),
          ),
          //左下"淘抢购"
          Positioned(
            left: 0,
            bottom: 0,
            child: Container(
              height: d(42),
              padding: EdgeInsets.symmetric(horizontal: d(10)),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xffff80fd), Color(0xffff59fe), Color(0xfff600ff)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  stops: [0, .29, 1],
                ),
                borderRadius: BorderRadius.only(
                  topRight: Radius.circular(d(22)),
                  bottomRight: Radius.circular(d(16)),
                ),
              ),
              child: Text('淘抢购',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: d(20),
                      fontWeight: FontWeight.w500)),
            ),
          ),
        ],
      ),
    );
  }

  ///折扣: discounts 0.77 → 7.7
  String _zhe(Product g) {
    if (g.discounts <= 0 || g.discounts >= 1) return '--';
    final v = g.discounts * 10;
    return v == v.roundToDouble()
        ? v.round().toString()
        : v.toStringAsFixed(1);
  }

  ///"为你精选"图(推荐位显示,分类位留空占位)
  Widget _choiceTitle(bool show) {
    return Container(
      color: const Color(0xfff6f6f6),
      height: show ? d(88) : d(6),
      alignment: Alignment.center,
      child: show
          ? Image.asset('assets/images/zsz-choice.png',
              width: d(166), height: d(70))
          : null,
    );
  }

  Widget _buildGoods(ZheState state) {
    if (state.loading && state.products.isEmpty) {
      return const SliverToBoxAdapter(
        child: SizedBox(
          height: 240,
          child: Center(child: SheepLoading()),
        ),
      );
    }
    //加载失败且无数据:错误占位 + 点击重试(重拉当前 tab)
    if (state.loadError && state.products.isEmpty) {
      return SliverToBoxAdapter(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => ref
              .read(zheRiverpod)
              .onTabChange(state.tabIndex, force: true),
          child: SizedBox(
            height: 240,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.cloud_off, size: 36, color: Colors.grey[400]),
                const SizedBox(height: 8),
                const Text('折上折加载失败,点击重试',
                    style: TextStyle(fontSize: 13, color: Colors.grey)),
              ],
            ),
          ),
        ),
      );
    }
    if (state.products.isEmpty) {
      return SliverToBoxAdapter(
        child: SizedBox(
          height: 240,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.inventory_2_outlined, size: 36, color: Colors.grey[400]),
              const SizedBox(height: 8),
              const Text('该分类暂无折上折商品,下拉刷新试试',
                  style: TextStyle(fontSize: 13, color: Colors.grey)),
            ],
          ),
        ),
      );
    }
    return SliverList.builder(
      itemCount: state.products.length,
      itemBuilder: (context, i) => _ChoiceCard(
          d: d, goods: state.products[i], updateText: state.updateText),
    );
  }

  String _fmt(num v) =>
      v == v.roundToDouble() ? v.round().toString() : '$v';
}

///顶部紫色标题栏: #8e00d7 纯色 + 居中 logo 图 + 左返回
class _ZheTitleBar extends StatelessWidget {
  final double Function(num) d;

  const _ZheTitleBar({required this.d});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xff8e00d7),
      child: SizedBox(
        height: context.paddingTop + d(90),
        width: double.infinity,
        child: Stack(
          alignment: Alignment.center,
          children: [
            //标题 logo
            Positioned(
              bottom: d(18),
              child: Image.asset('assets/images/zsz-title.png',
                  height: d(36), fit: BoxFit.contain),
            ),
            //返回按钮
            Positioned(
              left: d(24),
              bottom: d(24),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(context).maybePop(),
                child: Icon(Icons.arrow_back_ios_new,
                    color: Colors.white, size: d(36)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

///分类 tab: 横滑,选中紫色渐变胶囊白字
class _ZheTabBar extends StatelessWidget {
  final double Function(num) d;
  final List<String> names;
  final int current;
  final ValueChanged<int> onTap;

  const _ZheTabBar(
      {required this.d,
      required this.names,
      required this.current,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: d(88),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: d(10)),
        itemCount: names.length,
        separatorBuilder: (_, __) => SizedBox(width: d(4)),
        itemBuilder: (context, i) {
          final active = i == current;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onTap(i),
            child: Center(
              child: Container(
                height: d(48),
                padding: EdgeInsets.symmetric(horizontal: d(20)),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: active
                      ? const LinearGradient(
                          colors: [Color(0xff8e00ff), Color(0xffb20aff)])
                      : null,
                  borderRadius: BorderRadius.circular(d(24)),
                ),
                child: Text(names[i],
                    style: TextStyle(
                        fontSize: d(30),
                        color: active ? Colors.white : const Color(0xff333333),
                        fontWeight: FontWeight.w500)),
              ),
            ),
          );
        },
      ),
    );
  }
}

///"为你精选"单列横卡: 白底 2.2rem 高,左图右信息
///(店铺标+标题 / 券额胶囊 / 价格+聚划算价 / 已抢+马上抢)
class _ChoiceCard extends StatelessWidget {
  final double Function(num) d;
  final Product goods;
  final String updateText;

  const _ChoiceCard(
      {required this.d, required this.goods, required this.updateText});

  @override
  Widget build(BuildContext context) {
    final hasCoupon = goods.couponPrice > 0;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () =>
          NavigatorUtil.gotoGoodsDetailPage(context, goods.id.toString(), product: goods),
      child: Container(
        height: d(220),
        margin: EdgeInsets.only(left: d(20), right: d(20), top: d(20)),
        padding: EdgeInsets.all(d(10)),
        decoration: BoxDecoration(
          color: (Colors.white),
          borderRadius: BorderRadius.circular(d(16)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            //左图
            ClipRRect(
              borderRadius: BorderRadius.circular(d(10)),
              child: SizedBox(
                width: d(200),
                height: d(200),
                child: SimpleImage(url: goods.mainPic),
              ),
            ),
            SizedBox(width: d(10)),
            //右侧信息
            Expanded(
              child: SizedBox(
                height: d(200),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    //店铺标 + 标题
                    SizedBox(
                      height: d(40),
                      child: Row(children: [
                        Image.asset('assets/images/zsz-shoplabel.png',
                            height: d(26), fit: BoxFit.contain),
                        SizedBox(width: d(6)),
                        Expanded(
                          child: Text(goods.dtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: d(28),
                                  color: const Color(0xff333333))),
                        ),
                      ]),
                    ),
                    SizedBox(height: d(6)),
                    //券额胶囊
                    if (hasCoupon)
                      Container(
                        height: d(24),
                        padding: EdgeInsets.fromLTRB(d(2), 0, d(6), 0),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [
                            Color(0xffff8873),
                            Color(0xffff4f4f),
                          ]),
                          borderRadius: BorderRadius.circular(d(4)),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: d(4)),
                            decoration: BoxDecoration(
                              color: (Colors.white),
                              borderRadius: BorderRadius.only(
                                topLeft: Radius.circular(d(2)),
                                bottomLeft: Radius.circular(d(2)),
                              ),
                            ),
                            child: Text('券',
                                style: TextStyle(
                                    fontSize: d(18),
                                    color: const Color(0xffff5351))),
                          ),
                          SizedBox(width: d(6)),
                          Text('${_fmt(goods.couponPrice)}元',
                              style: TextStyle(
                                  fontSize: d(19), color: Colors.white)),
                        ]),
                      ),
                    SizedBox(height: d(10)),
                    //价格行
                    Text.rich(
                        TextSpan(children: [
                          TextSpan(
                              text: '¥',
                              style: TextStyle(
                                  fontSize: d(24),
                                  color: const Color(0xfffe3738),
                                  fontWeight: FontWeight.w500)),
                          TextSpan(
                              text: _fmt(goods.actualPrice),
                              style: TextStyle(
                                  fontSize: d(32),
                                  color: const Color(0xfffe3738),
                                  fontWeight: FontWeight.bold)),
                          const TextSpan(text: '  '),
                          TextSpan(
                              text: '聚划算价 ¥${_fmt(goods.originalPrice)}',
                              style: TextStyle(
                                  fontSize: d(22),
                                  color: const Color(0xff777777))),
                        ]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    const Spacer(),
                    //底部右对齐: 已抢 + 马上抢
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Padding(
                          padding: EdgeInsets.only(bottom: d(12)),
                          child: Text('已抢${_sales(goods.monthSales)}',
                              style: TextStyle(
                                  fontSize: d(20),
                                  color: const Color(0xfffa40fd))),
                        ),
                        SizedBox(width: d(10)),
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          // 走详情页转链,不能直接开列表原始链接(未绑定PID,佣金不归自己)
                          onTap: () => NavigatorUtil.gotoGoodsDetailPage(
                              context, goods.id.toString(), product: goods),
                          child: Container(
                            width: d(136),
                            height: d(40),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xffff4afc), Color(0xffda00ff)],
                                begin: Alignment.centerRight,
                                end: Alignment.centerLeft,
                              ),
                              boxShadow: [
                                BoxShadow(
                                    color: const Color(0xffff27fc)
                                        .withValues(alpha: .43),
                                    blurRadius: d(6),
                                    offset: Offset(0, d(2))),
                              ],
                              borderRadius: BorderRadius.circular(d(20)),
                            ),
                            child: Text('马上抢',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: d(22),
                                    fontWeight: FontWeight.w500)),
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

  String _fmt(num v) =>
      v == v.roundToDouble() ? v.round().toString() : '$v';

  String _sales(num v) {
    if (v < 10000) return '$v件';
    final w = v / 10000;
    if (w >= 10) return '${w.round()}万+件';
    return w == w.roundToDouble()
        ? '${w.round()}万+件'
        : '${w.toStringAsFixed(1)}万+件';
  }
}
