import 'dart:convert';

import 'package:dd_js_util/dd_js_util.dart';
import 'package:dd_js_util/model/models.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../api/new/part.dart';
import '../../modals/dd/product.dart';
import '../../service/background_json.dart';
import '../../widgets/component/goods_list_skeleton.dart';
import '../../util/index.dart';
import '../../widgets/index.dart';
import '../../widgets/app_refresh.dart';

///细分类目热销榜(大淘客 api/subdivision/get-rank-list,前20名)
///详情页疯抢榜横幅「查看」进入,如「鸭脖·热销榜」。
///整体 1:1 仿参考站 hotsale 页:红色 banner 头部 + 单列横向 TOP 卡片列表。
///参考站关键样式(设计稿 750 宽,1rem=100px@750,即 @375 数值减半):
///header 3.98rem=199px,内容区宽 7.1rem=355px 且 translateY(-1rem)=-50px 叠在 banner 上;
///卡片高 2.4rem=120px,圆角 .16rem=8,内边距 .1rem=5,图 2.2rem=110,TOP 角标 .56x.64rem=28x32。
class SubdivisionRankPage extends StatefulWidget {
  final String subdivisionId;
  final String subdivisionName;

  const SubdivisionRankPage(
      {super.key, required this.subdivisionId, this.subdivisionName = ''});

  @override
  State<SubdivisionRankPage> createState() => _SubdivisionRankPageState();
}

class _SubdivisionRankPageState extends State<SubdivisionRankPage> {
  List<Product> _goods = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    //缓存优先:10 分钟内直接秒显,后台拉新覆盖
    if (_goods.isEmpty) {
      try {
        final sp = await SharedPreferences.getInstance();
        final raw = sp.getString('subrank_cache_v1_${widget.subdivisionId}');
        if (raw != null && raw.isNotEmpty) {
          final cachedPayload = await decodeCachedListSmart(raw);
          if (cachedPayload != null &&
              DateTime.now().millisecondsSinceEpoch - cachedPayload.ts <=
                  10 * 60 * 1000) {
            final cached = cachedPayload.list
                .map((e) => Product.fromJson(
                    e is Map<String, dynamic> ? e : <String, dynamic>{}))
                .where((p) => p.goodsId.isNotEmpty || p.title.isNotEmpty)
                .toList();
            if (cached.isNotEmpty && mounted) {
              setState(() {
                _goods = cached;
                _loading = false;
              });
            }
          }
        }
      } catch (_) {}
    }
    try {
      final list = await MyNewApiBySubdivisionRank()
          .request(RequestParams(showDefaultLoading: false, data: {
            'subdivisionId': widget.subdivisionId,
          }));
      if (!mounted) return;
      setState(() {
        _goods = list;
        _loading = false;
      });
      if (list.isNotEmpty) {
        SharedPreferences.getInstance().then((sp) {
          sp.setString('subrank_cache_v1_${widget.subdivisionId}',
              jsonEncode({
                'ts': DateTime.now().millisecondsSinceEpoch,
                'list': list.map((e) => e.toJson()).toList(),
              }));
        }).catchError((_) {});
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        //已有缓存数据时不标错误,保持展示
        if (_goods.isEmpty) _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.isDarkModel ? const Color(0xFF121212) : const Color(0xFFF5F5F5),
      body: _loading
          ? const GoodsListSkeleton()
          : _error != null
              ? _buildError()
              : _goods.isEmpty
                  ? _buildEmpty()
                  : _buildList(),
    );
  }

  Widget _buildError() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('加载失败: $_error',
              style: const TextStyle(color: Colors.grey, fontSize: 12),
              textAlign: TextAlign.center),
          const SizedBox(height: 12),
          TextButton(onPressed: _load, child: const Text('重试')),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('暂时没有榜单数据', style: TextStyle(color: Colors.grey)),
          const SizedBox(height: 12),
          TextButton(onPressed: _load, child: const Text('重试')),
        ],
      ),
    );
  }

  Widget _buildList() {
    return AppRefresh(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 20),
        children: [
          _buildBanner(),
          //内容区上移 50 叠在 banner 底部(参考站 translateY(-1rem))
          Transform.translate(
            offset: const Offset(0, -50),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Column(
                children: [
                  for (var i = 0; i < _goods.length; i++)
                    HotSaleTopCard(
                      _goods[i],
                      rank: i + 1,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  ///红色 banner 头部:背景图(自带「数据来源今日社群热销爆品」)+ 返回键 +
  ///居中标题行(左右麦穗装饰 + 「{名称}·热销榜」白字)
  Widget _buildBanner() {
    final bannerAspect = 1125 / 597; //banner 原始尺寸 1125x597(即 750x398 设计稿)
    final statusTop = MediaQuery.of(context).padding.top;
    final name = widget.subdivisionName.isEmpty ? '' : '${widget.subdivisionName}';
    return Stack(
      children: [
        AspectRatio(aspectRatio: bannerAspect, child: const Image(image: AssetImage('assets/images/hotsale_banner.png'), fit: BoxFit.cover)),
        //返回键
        Positioned(
          left: 14,
          top: statusTop + 8,
          child: GestureDetector(
            onTap: () => Navigator.maybePop(context),
            child: Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              child: const Icon(Icons.arrow_back_ios_new,
                  size: 18, color: Colors.white),
            ),
          ),
        ),
        //标题行(参考站 margin-top 1.2rem=60px,视觉上略低于返回键居中)
        Positioned(
          left: 0,
          right: 0,
          top: statusTop + 40,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset('assets/icons/hotsale_laurel_left.png',
                  width: 17, height: 29),
              Flexible(
                child: Text(
                  ' $name·热销榜 ',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
              ),
              Image.asset('assets/icons/hotsale_laurel_right.png',
                  width: 17, height: 29),
            ],
          ),
        ),
        //给内容区预留叠压空间:banner 底部撑出 50px 的透明区域
        // ListView 下一项用 Transform 上移,这里无需额外高度
      ],
    );
  }
}

///参考站 hotsale 页的横向 TOP 卡片(仅细分类目榜使用):
///左图(带 TOP 排名角标) + 右侧(天猫标+标题 → 聚划算/粉色卖点 → 券后价+划线价+券胶囊
///→ 橙底火焰疯抢条 + 红色「立即抢」按钮)
class HotSaleTopCard extends StatelessWidget {
  final Product product;
  final int rank;

  const HotSaleTopCard(this.product, {super.key, required this.rank});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        NavigatorUtil.gotoGoodsDetailPage(context, product.id.toString(),
            newViewPage: true, product: product);
      },
      child: Container(
        height: 120,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: (Colors.white),
          borderRadius: BorderRadius.all(Radius.circular(8)),
        ),
        clipBehavior: Clip.none,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _image(),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _titleRow(),
                  _tags(),
                  _priceRow(),
                  const SizedBox(height: 5),
                  _footer(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  //商品主图 110x110,左上角 TOP 排名角标(红色缎带底图 + 白字)
  Widget _image() {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: SizedBox(
            width: 110,
            height: 110,
            child: SimpleImage(url: product.mainPic),
          ),
        ),
        Positioned(
          left: 0,
          top: 0,
          child: SizedBox(
            width: 28,
            height: 32,
            child: Stack(
              children: [
                const Image(
                    image: AssetImage('assets/icons/hotsale_rank_bg.png'),
                    width: 28,
                    height: 32,
                    fit: BoxFit.fill),
                Column(
                  children: [
                    const SizedBox(height: 3),
                    const Text('TOP',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 7,
                            height: 1.1,
                            letterSpacing: 0.5)),
                    Text(
                      rank < 10 ? '0$rank' : '$rank',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          height: 1.2),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  //标题行:天猫/超市图标(13 高) + 单行标题(参考站 line-clamp 1)
  Widget _titleRow() {
    //参考站逻辑:tchaoshi==1 显示超市标,shopType==1 显示天猫标;榜单接口无 tchaoshi 字段,
    //故仅 shopType==1 时加天猫图标
    final useIcon =
        product.shopType == 1 ? 'assets/icons/hotsale_tianmao.png' : null;
    return SizedBox(
      height: 18,
      child: Row(
        children: [
          if (useIcon != null) ...[
            Image.asset(useIcon, height: 13),
            const SizedBox(width: 4),
          ],
          Expanded(
            child: Text(
              product.dtitle.isNotEmpty ? product.dtitle : product.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w500, color: Color(0xFF333333)),
            ),
          ),
        ],
      ),
    );
  }

  //标签行:聚划算(activityType==3) + 粉色卖点(specialText 第一项)
  Widget _tags() {
    final tags = <Widget>[];
    if (product.activityType == 3) {
      tags.add(Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              colors: [Color(0xFFFFF4DF), Color(0xFFFFDDD8)]),
          borderRadius: BorderRadius.circular(2),
        ),
        child: const Text('聚划算',
            style: TextStyle(
                color: Color(0xFFF21724), fontSize: 10, height: 1.2)),
      ));
    }
    final special = _firstSpecialText();
    if (special.isNotEmpty) {
      tags.add(Container(
        constraints: const BoxConstraints(maxWidth: 80),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              colors: [Color(0xFFFFF0F0), Color(0xFFFFE4F3)]),
          borderRadius: BorderRadius.circular(2),
        ),
        child: Text(special,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
                color: Color(0xFFED0066), fontSize: 10, height: 1.2)),
      ));
    }
    if (tags.isEmpty) return const SizedBox(height: 18);
    return SizedBox(
      height: 18,
      child: Row(children: [
        for (var i = 0; i < tags.length; i++) ...[
          if (i > 0) const SizedBox(width: 5),
          tags[i],
        ]
      ]),
    );
  }

  ///specialText 元素可能是字符串或 {name: xxx} 对象,统一取文本
  String _firstSpecialText() {
    final list = product.specialText;
    if (list.isEmpty) return '';
    final first = list.first;
    if (first is String) return first;
    if (first is Map) {
      final v = first['name'] ?? first['value'] ?? '';
      return v.toString();
    }
    return first.toString();
  }

  //价格行:「券后」+ 红色大字 + 划线原价,右侧「券 x元」渐变胶囊
  Widget _priceRow() {
    return Container(
      height: 24,
      margin: const EdgeInsets.only(top: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Text('券后',
              style: TextStyle(
                  color: Color(0xFFFE3738),
                  fontSize: 11,
                  fontWeight: FontWeight.bold)),
          const SizedBox(width: 2),
          const Text('¥',
              style: TextStyle(
                  color: Color(0xFFFE3738),
                  fontSize: 12,
                  fontWeight: FontWeight.bold)),
          Text(
            _fmtPrice(product.actualPrice),
            style: const TextStyle(
                color: Color(0xFFFE3738),
                fontSize: 20,
                fontWeight: FontWeight.bold),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              '¥${_fmtPrice(product.originalPrice)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: Color(0xFF999999),
                  fontSize: 10,
                  decoration: TextDecoration.lineThrough),
            ),
          ),
          const Spacer(),
          if (product.couponPrice > 0) _quanCapsule(),
        ],
      ),
    );
  }

  //「券 x元」胶囊:红描边 + 左白底「券」+ 白字金额(参考站渐变 #ff8873→#ff4f4f)
  Widget _quanCapsule() {
    final cp = _fmtPrice(product.couponPrice);
    return Container(
      height: 14,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            colors: [Color(0xFFFF8873), Color(0xFFFF4F4F)]),
        border: Border.all(color: const Color(0xFFFF4F4F), width: 1),
        borderRadius: BorderRadius.circular(2.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 2.5),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.horizontal(left: Radius.circular(1.5)),
            ),
            child: const Text('券',
                style: TextStyle(
                    color: Color(0xFFFE3A33),
                    fontSize: 9,
                    height: 1.4,
                    fontWeight: FontWeight.bold)),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 4, left: 2),
            child: Text(' $cp元',
                style: const TextStyle(
                    color: Colors.white, fontSize: 9, height: 1.4)),
          ),
        ],
      ),
    );
  }

  //底部:橙色疯抢条(火焰 + 近24小时疯抢 x 件) + 右侧红色「立即抢」按钮(上移 5 叠压)
  Widget _footer() {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          height: 22,
          padding: const EdgeInsets.only(left: 7, right: 70),
          decoration: BoxDecoration(
            color: const Color(0xFFFFEEE6),
            borderRadius: BorderRadius.circular(2),
          ),
          alignment: Alignment.centerLeft,
          child: Row(
            children: [
              Image.asset('assets/icons/hotsale_fire.png', width: 11),
              const SizedBox(width: 3),
              Flexible(
                child: Text.rich(
                  TextSpan(children: [
                    const TextSpan(
                        text: '近24小时疯抢 ',
                        style: TextStyle(
                            color: Color(0xFF893C11), fontSize: 10)),
                    TextSpan(
                        text: '${_fmtNum(product.dailySales)}',
                        style: const TextStyle(
                            color: Color(0xFFFF5B00),
                            fontSize: 13,
                            fontWeight: FontWeight.bold)),
                    const TextSpan(
                        text: ' 件',
                        style: TextStyle(
                            color: Color(0xFF893C11), fontSize: 10)),
                  ]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        //立即抢按钮:width 66 height 26,右对齐、上移 5(参考站 top:-.1rem)
        Positioned(
          right: 0,
          top: -5,
          child: Container(
            width: 66,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [Color(0xFFFF7629), Color(0xFFFF0202)]),
              borderRadius: BorderRadius.circular(4),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x36FF254D),
                    blurRadius: 3,
                    offset: Offset(0, 2)),
              ],
            ),
            child: const Text('立即抢',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold)),
          ),
        ),
      ],
    );
  }

  ///价格格式化:去掉多余的小数位(11.83 → 11.83,115.0 → 115)
  String _fmtPrice(num p) {
    final d = p.toDouble();
    return d == d.roundToDouble()
        ? d.toInt().toString()
        : d.toStringAsFixed(2);
  }

  ///销量格式化:大数带万(参考站展示原始数值,这里超 1 万时缩写避免过长)
  String _fmtNum(num n) {
    if (n >= 10000) {
      final v = (n / 10000).toStringAsFixed(1);
      return '${v.endsWith('.0') ? v.substring(0, v.length - 2) : v}万+';
    }
    return n.toInt().toString();
  }
}
