part of '../index.dart';

/// 限时秒杀(咚咚抢)页(参考 ffquan 咚咚抢单页 1:1 重做):
/// 红色渐变图头部 + 用户播报气泡(竖向轮播) + "今日热抢|场次时间"双行 tab
/// + 单列横卡(左图带排名角标 / 右: 店铺标+标题+粉色卖点 / 券额胶囊 /
/// 大红价+划线原价 / 火焰月销 / 已抢进度条或绿色"即将开始")
/// 结构说明: 时间条必须下拉不移位,继续用外层 Stack 固定定位
class DdqIndexHome extends ConsumerStatefulWidget {
  const DdqIndexHome({super.key});

  @override
  DdqIndexHomeState createState() => DdqIndexHomeState();
}

class DdqIndexHomeState extends ConsumerState<DdqIndexHome> {
  ///用 read + 手动 addListener 监听(部分环境 watch 在异步 notify 后不重建)
  late final DdqProvider ddqProvider = ref.read(ddqRiverpod);

  ///是否处于"今日热抢"tab。默认 false:进入即定位到服务端当前场次,
  ///场次 tab 直接高亮显示「00:00 疯抢中」(参考站行为)
  bool hotMode = false;

  ///播报轮播下标
  int _broadcastIndex = 0;
  Timer? _broadcastTimer;

  @override
  void initState() {
    super.initState();
    ddqProvider.addListener(_onProviderChanged);
    //进入页面拉取场次与商品
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ddqProvider.loadData();
      _startBroadcast();
    });
  }

  void _onProviderChanged() {
    if (mounted) setState(() {});
  }

  void _startBroadcast() {
    _broadcastTimer?.cancel();
    _broadcastTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted) return;
      final msgs = _broadcastMessages();
      if (msgs.isEmpty) return;
      setState(() => _broadcastIndex = (_broadcastIndex + 1) % msgs.length);
    });
  }

  @override
  void dispose() {
    ddqProvider.removeListener(_onProviderChanged);
    _broadcastTimer?.cancel();
    super.dispose();
  }

  ///设计稿 750px → 实际宽度换算
  double d(num v) => v * context.screenWidth / 750;

  ///播报文案(从当前商品列表生成)
  List<String> _broadcastMessages() {
    final goods = ddqProvider.goodsList;
    if (goods.isEmpty) return const [];
    final rand = Random(7);
    return goods.take(12).map((g) {
      final name = g.dtitle.length > 14
          ? '${g.dtitle.substring(0, 14)}…'
          : g.dtitle;
      final phone =
          '1${3 + rand.nextInt(7)}****${1000 + rand.nextInt(9000)}';
      return '用户$phone 刚刚抢到了【$name】';
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final imgH = context.screenWidth * 0.528; //头图按原始比例(1125x594)的高度
    final headerH = context.paddingTop + imgH; //含状态栏的头部总高
    final tabH = d(96); //场次tab高
    return ImmersiveStatusBar(
      color: const Color(0xFFF51445),
      darkIcons: false,
      transparent: true,
      child: Scaffold(
        body: SizedBox(
      height: context.kBodyHeight + kToolbarHeight,
      width: context.screenWidth,
      child: Stack(
        children: [
          //页面底色
          const Positioned.fill(
              child: ColoredBox(color: Color(0xfff5f5f5))),
          //固定头部:原始头图 + 咚咚抢标题 + 返回 + 中奖播报(叠在图内)
          _header(headerH, imgH),
          //固定场次 tab(双行: 时间/状态,不移位)
          Positioned(
            top: headerH,
            left: 0,
            right: 0,
            height: tabH,
            child: _buildTabs(),
          ),
          //商品列表
          Positioned(
            top: headerH + tabH,
            left: 0,
            right: 0,
            bottom: 0,
            child: _buildScrollList(),
          ),
        ],
      ),
    )));
  }

  ///固定头部(1:1 还原参考站源码):
  ///整块背景 = 原站头图(红色渐变+整点限时抢大字+金币+底部卖点),
  ///顶部状态栏区叠「咚咚抢」标题图(居中)+返回圆钮(左),
  ///中奖播报气泡叠在头图底部白色圆角槽内。
  Widget _header(double headerH, double imgH) {
    final topPad = context.paddingTop;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        height: headerH,
        clipBehavior: Clip.antiAlias,
        decoration: const BoxDecoration(
          //原站 #appMain 与 .act_header 共用同一张背景图
          color: Color(0xfff51445),
        ),
        child: Stack(
          children: [
            //主视觉图:从状态栏下方开始铺满宽度,高度按原始比例
            Positioned(
              top: topPad,
              left: 0,
              right: 0,
              height: imgH,
              child: Image.asset('assets/images/ddq_header_bg.png',
                  width: double.infinity,
                  height: imgH,
                  fit: BoxFit.fill),
            ),
            //顶部状态栏区:原图顶部延伸上来的红色(用渐变衔接),放标题+返回
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: topPad + d(80),
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFF51445), Color(0x00F51445)],
                  ),
                ),
              ),
            ),
            //咚咚抢标题图(原站独立标题素材,居中)+ 返回圆钮
            Positioned(
              top: topPad,
              left: 0,
              right: 0,
              height: d(76),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Image.asset('assets/images/ddq_title.png',
                      width: d(130), fit: BoxFit.contain),
                  Positioned(
                    left: d(20),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => Navigator.of(context).maybePop(),
                      child: Container(
                        width: d(56),
                        height: d(56),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.black26.withValues(alpha: .32),
                        ),
                        child: const Icon(Icons.chevron_left,
                            color: Colors.white, size: 26),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            //中奖播报气泡:按源码 .bannerBox(padding-top 1.34rem)+.userBox(margin-top .85rem)
            //定位在头图约 55% 高度处,即「整点限时抢」大字下方、底部卖点上方
            Positioned(
              top: topPad + imgH * 0.55,
              left: 0,
              right: 0,
              child: _broadcastBox(),
            ),
          ],
        ),
      ),
    );
  }

  ///场次 tab: 左固定"今日热抢|实时爆款" + 横滑时间场次(双行)
  Widget _buildTabs() {
    return ColoredBox(
      color: const Color(0xfff5f5f5),
      child: Row(
        children: [
          //今日热抢
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => hotMode = true),
            child: Container(
              width: d(164),
              padding: EdgeInsets.only(left: d(10)),
              color: const Color(0xfff5f5f5),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('今日热抢',
                      style: TextStyle(
                          fontSize: d(30),
                          fontWeight: FontWeight.w500,
                          color: hotMode
                              ? const Color(0xfff92a54)
                              : const Color(0xff333333))),
                  SizedBox(height: d(4)),
                  Container(
                    width: d(124),
                    height: d(34),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: hotMode
                          ? const LinearGradient(
                              colors: [Color(0xffff2c76), Color(0xffff3f3e)])
                          : null,
                      boxShadow: hotMode
                          ? [
                              BoxShadow(
                                  color: const Color(0xffff3e40)
                                      .withValues(alpha: .4),
                                  offset: const Offset(0, 1),
                                  blurRadius: 3),
                            ]
                          : null,
                      borderRadius: BorderRadius.circular(d(17)),
                    ),
                    child: Text('实时爆款',
                        style: TextStyle(
                            fontSize: d(24),
                            color: hotMode
                                ? Colors.white
                                : const Color(0xff777777))),
                  ),
                ],
              ),
            ),
          ),
          //时间场次横滑(构建只消费预计算字符串,任何异常都有兜底,不再灰块)
          Expanded(
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: d(10)),
              itemCount: ddqProvider.roundsList.length,
              itemBuilder: (context, i) {
                final MyDdqRound round;
                try {
                  round = ddqProvider.roundsList[i];
                } catch (e) {
                  return Text('err:${e.toString().substring(0, e.toString().length.clamp(0, 40))}',
                      style: const TextStyle(fontSize: 10, color: Colors.red));
                }
                final active = !hotMode && ddqProvider.ddqTime == round.ddqTime;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    setState(() => hotMode = false);
                    ddqProvider.timeChange(round.ddqTime, round.status);
                  },
                  child: Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: d(10)),
                    color: const Color(0xfff5f5f5),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(round.timeText,
                            style: TextStyle(
                                fontSize: d(30),
                                fontWeight: FontWeight.w500,
                                color: active
                                    ? const Color(0xfff92a54)
                                    : const Color(0xff333333))),
                        SizedBox(height: d(4)),
                        Container(
                          width: d(124),
                          height: d(34),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            gradient: active
                                ? const LinearGradient(colors: [
                                    Color(0xffff2c76),
                                    Color(0xffff3f3e)
                                  ])
                                : null,
                            borderRadius:
                                BorderRadius.circular(d(17)),
                          ),
                          child: Text(round.statusText,
                              style: TextStyle(
                                  fontSize: d(24),
                                  color: active
                                      ? Colors.white
                                      : const Color(0xff777777))),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  ///滚动层: 商品列表(加载/失败/空态) + 结束语
  Widget _buildScrollList() {
    final List<Widget> items = <Widget>[];
    //加载中
    if (ddqProvider.loading) {
      items.add(const SizedBox(
        height: 220,
        child: Center(child: SheepLoading()),
      ));
    }
    //加载失败
    else if (ddqProvider.loadError) {
      items.add(GestureDetector(
        onTap: ddqProvider.loadData,
        child: SizedBox(
          height: 220,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.cloud_off, size: 36, color: Colors.grey[400]),
              const SizedBox(height: 8),
              Text('加载失败,点击重试',
                  style: TextStyle(fontSize: 13, color: Colors.grey[500])),
            ],
          ),
        ),
      ));
    }
    //空数据
    else if (ddqProvider.goodsList.isEmpty) {
      items.add(GestureDetector(
        onTap: ddqProvider.loadData,
        child: SizedBox(
          height: 220,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.inventory_2_outlined,
                  size: 36, color: Colors.grey[400]),
              const SizedBox(height: 8),
              Text('本场次暂无抢购商品,点击刷新',
                  style: TextStyle(fontSize: 13, color: Colors.grey[500])),
            ],
          ),
        ),
      ));
    }
    //商品列表(今日热抢=按月销排行,场次=接口顺序)
    else {
      var list = ddqProvider.goodsList;
      if (hotMode) {
        final sorted = [...list]..sort((a, b) => b.monthSales.compareTo(a.monthSales));
        list = sorted;
      }
      for (var i = 0; i < list.length; i++) {
        items.add(DdqGoodsItem(
          goodsItem: list[i],
          width: context.screenWidth,
          started: hotMode || ddqProvider.status != 2,
          rank: hotMode ? i + 1 : null,
        ));
      }
    }
    items.add(SizedBox(
      height: d(120),
      child: Center(
          child: Text('本场精选宝贝已为您全部加载完毕～',
              style: TextStyle(
                  fontSize: d(24), color: const Color(0xff999999)))),
    ));
    return AppRefresh(
      onRefresh: ddqProvider.loadData,
      child: ListView(children: items),
    );
  }

  ///播报气泡: 左头像(气泡底) + 金色渐变胶囊(竖向轮播文案)
  Widget _broadcastBox() {
    final msgs = _broadcastMessages();
    final text = msgs.isEmpty ? '全场限时开抢,先到先得~' : msgs[_broadcastIndex % msgs.length];
    return Container(
      margin: EdgeInsets.fromLTRB(d(18), d(10), d(36), d(10)),
      height: d(92),
      child: Row(children: [
        //头像气泡
        SizedBox(
          width: d(88),
          height: d(88),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Image.asset('assets/images/ddq-bubble.png',
                  width: d(88), height: d(88)),
              ClipOval(
                child: Image.asset('assets/images/ddq-user-head.png',
                    width: d(52), height: d(52)),
              ),
            ],
          ),
        ),
        Expanded(
          child: Container(
            height: d(44),
            margin: EdgeInsets.only(left: d(-10)),
            padding: EdgeInsets.only(left: d(24)),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [
                const Color(0xfffff4d2).withValues(alpha: .62),
                const Color(0xffffeea7),
              ]),
              borderRadius: BorderRadius.only(
                topRight: Radius.circular(d(22)),
                bottomRight: Radius.circular(d(22)),
              ),
            ),
            alignment: Alignment.centerLeft,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              transitionBuilder: (child, anim) => ClipRect(
                child: SlideTransition(
                  position: Tween<Offset>(
                          begin: const Offset(0, 0.6), end: Offset.zero)
                      .animate(anim),
                  child: FadeTransition(opacity: anim, child: child),
                ),
              ),
              child: Text(text,
                  key: ValueKey(text),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: d(24), color: const Color(0xffd1062f))),
            ),
          ),
        ),
      ]),
    );
  }
}

/// 限时秒杀商品卡片(参考稿样式): 灰底白卡,左图(排名角标)右侧信息
class DdqGoodsItem extends StatelessWidget {
  final ProductModel goodsItem;
  final bool started;
  final int? rank;

  ///调用方传入屏幕宽度(供设计稿换算)
  final double width;

  const DdqGoodsItem(
      {required this.goodsItem,
      required this.width,
      this.started = true,
      this.rank,
      super.key});

  ///设计稿 750px → 实际宽度换算
  double d(num v) => v * width / 750;

  @override
  Widget build(BuildContext context) {
    final hasCoupon = goodsItem.couponPrice > 0;
    return GestureDetector(
      onTap: () {
        NavigatorUtil.gotoGoodsDetailPage(context, goodsItem.id.toString(), product: goodsItem);
      },
      child: Container(
        color: const Color(0xfff5f5f5),
        padding: EdgeInsets.fromLTRB(d(20), 0, d(20), 0),
        child: Container(
          height: d(248),
          margin: EdgeInsets.only(top: d(20)),
          padding: EdgeInsets.all(d(10)),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(d(8)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // 商品图片(带排名角标)
              SizedBox(
                width: d(220),
                height: d(220),
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(d(10)),
                      child: SizedBox(
                          width: d(220),
                          height: d(220),
                          child: SimpleImage(
                            url: goodsItem.mainPic,
                          )),
                    ),
                    if (rank != null)
                      Positioned(
                        left: 0,
                        top: 0,
                        child: Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: d(10), vertical: d(2)),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                                colors: [Color(0xffff2c76), Color(0xffff3f3e)]),
                            borderRadius: BorderRadius.only(
                              topLeft: Radius.circular(d(10)),
                              bottomRight: Radius.circular(d(10)),
                            ),
                          ),
                          child: Text(rank! < 10 ? '0$rank' : '$rank',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: d(24),
                                  fontWeight: FontWeight.bold)),
                        ),
                      ),
                  ],
                ),
              ),
              SizedBox(width: d(20)),
              // 右侧信息
              Expanded(
                child: SizedBox(
                  height: d(220),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      //标题行(店铺标+标题)
                      SizedBox(
                        height: d(36),
                        child: Row(children: <Widget>[
                          _shopTag(),
                          SizedBox(width: d(6)),
                          Expanded(
                            child: Text(goodsItem.dtitle,
                                style: TextStyle(
                                    color: const Color(0xFF333333),
                                    fontSize: d(28)),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1),
                          ),
                        ]),
                      ),
                      SizedBox(height: d(5)),
                      //粉色卖点文案(参考站 newWords)
                      if (goodsItem.brandWenan.isNotEmpty)
                        Text(goodsItem.brandWenan,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: const Color(0xfffd1e60),
                                fontSize: d(22))),
                      SizedBox(height: d(10)),
                      //券额胶囊
                      if (hasCoupon)
                        _coupon(),
                      const Spacer(),
                      //价格行: 红¥+大价+划线原价
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text('¥',
                              style: TextStyle(
                                  color: const Color(0xfffd1e60),
                                  fontSize: d(24),
                                  fontWeight: FontWeight.bold)),
                          SizedBox(width: d(2)),
                          Text(_fmt(goodsItem.actualPrice),
                              style: TextStyle(
                                  color: const Color(0xfffd1e60),
                                  fontSize: d(36),
                                  fontWeight: FontWeight.bold)),
                          SizedBox(width: d(10)),
                          Text('¥${_fmt(goodsItem.originalPrice)}',
                              style: TextStyle(
                                  color: const Color(0xffbbbbbb),
                                  fontSize: d(22),
                                  decoration: TextDecoration.lineThrough)),
                        ],
                      ),
                      SizedBox(height: d(6)),
                      //销量行: 与线上一致「🔥 已抢X件」
                      Row(children: [
                        Image.asset('assets/images/ddq-fire.png',
                            width: d(22), height: d(22), fit: BoxFit.contain),
                        SizedBox(width: d(4)),
                        Text('已抢',
                            style: TextStyle(
                                fontSize: d(22),
                                color: const Color(0xff777777))),
                        Text(_sales(goodsItem.monthSales),
                            style: TextStyle(
                                fontSize: d(22),
                                color: const Color(0xffff6a00))),
                        Text('件',
                            style: TextStyle(
                                fontSize: d(22),
                                color: const Color(0xff777777))),
                        const Spacer(),
                        //右下按钮
                        started ? _onSale() : _willStart(),
                      ]),
                      SizedBox(height: d(4)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  ///已抢进度(参考稿: 已抢x件 + 细进度条)
  Widget _onSale() {
    final progress = (goodsItem.couponTotalNum > 0)
        ? (goodsItem.couponReceiveNum / goodsItem.couponTotalNum)
            .clamp(0.05, 1.0)
        : 0.3;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text('已抢${_sales(goodsItem.monthSales)}件',
            style: TextStyle(
                fontSize: d(22), color: const Color(0xff777777))),
        SizedBox(height: d(4)),
        Container(
          width: d(140),
          height: d(6),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: const Color(0xfff0f0f0),
            borderRadius: BorderRadius.circular(d(3)),
          ),
          child: FractionallySizedBox(
            widthFactor: progress,
            child: Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [Color(0xffff2c76), Color(0xffff3f3e)]),
                borderRadius: BorderRadius.circular(d(3)),
              ),
            ),
          ),
        ),
      ],
    );
  }

  ///未开始: 绿色"即将开始"
  Widget _willStart() {
    return Container(
      width: d(152),
      height: d(50),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xff2eb751), Color(0xff3bae59)]),
        boxShadow: [
          BoxShadow(
              color: const Color(0xff4abe2b).withValues(alpha: .4),
              offset: Offset(0, d(2)),
              blurRadius: d(4)),
        ],
        borderRadius: BorderRadius.circular(d(10)),
      ),
      child: Text('即将开始',
          style: TextStyle(color: Colors.white, fontSize: d(24))),
    );
  }

  ///券额胶囊(红渐变+白"券"字块)
  Widget _coupon() {
    return Container(
      height: d(24),
      padding: EdgeInsets.fromLTRB(d(2), 0, d(6), 0),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            colors: [Color(0xffff8873), Color(0xffff4f4f)]),
        borderRadius: BorderRadius.circular(d(4)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          padding: EdgeInsets.symmetric(horizontal: d(4)),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(d(2)),
              bottomLeft: Radius.circular(d(2)),
            ),
          ),
          child: Text('券',
              style: TextStyle(
                  fontSize: d(18), color: const Color(0xffff5351))),
        ),
        SizedBox(width: d(6)),
        Text('${_fmt(goodsItem.couponPrice)}元',
            style: TextStyle(fontSize: d(19), color: Colors.white)),
      ]),
    );
  }

  ///店铺标: 天猫红T/淘宝淘/拼多多P
  Widget _shopTag() {
    final t = goodsItem.shopType;
    if (t == 1) {
      return _tagBox('T', const Color(0xFFFF0036));
    }
    if (t == 3) {
      return _tagBox('P', const Color(0xFFFF5B00));
    }
    return _tagBox('淘', const Color(0xFFFF8800));
  }

  Widget _tagBox(String text, Color color) {
    return Container(
      width: d(26),
      height: d(26),
      alignment: Alignment.center,
      decoration: BoxDecoration(
          color: color, borderRadius: BorderRadius.circular(d(4))),
      child: Text(text,
          style: TextStyle(
              color: Colors.white,
              fontSize: d(18),
              fontWeight: FontWeight.bold)),
    );
  }

  String _fmt(num v) =>
      v == v.roundToDouble() ? v.round().toString() : '$v';

  ///与线上 digitalAbbNumber 一致:
  /// <100 原样; 100~9999 加"+"; >=1万 "X.X万+"(unit 固定 万+)
  String _sales(num v) {
    if (v < 100) return '$v';
    if (v < 10000) return '${v}+';
    final w = v / 10000;
    return '${w.toStringAsFixed(1)}万+';
  }
}
