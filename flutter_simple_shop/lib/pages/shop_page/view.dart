import 'package:dd_js_util/dd_js_util.dart';
import 'package:dd_js_util/model/models.dart';
import 'package:flutter/material.dart';
import 'package:waterfall_flow/waterfall_flow.dart';

import '../../api/new/part.dart';
import '../../constant/index.dart';
import '../../modals/dd/product.dart';
import '../../widgets/index.dart';
import '../../widgets/app_refresh.dart';
import '../../widgets/component/goods_list_skeleton.dart';

///应用内「商家店铺」页(参考大淘客CMS店铺页):
///店铺头部(logo/店名/平台标识/三项评分) + 店铺推广商品瀑布流
///详情页店铺卡「全部商品」进入,数据来自大淘客 api/goods/list-by-shop
class ShopPage extends StatefulWidget {
  final String sellerId;
  final String shopName;
  final String shopLogo;
  final num shopType; //1 天猫 0 淘宝
  final num descScore;
  final num serviceScore;
  final num shipScore;

  const ShopPage({
    super.key,
    required this.sellerId,
    this.shopName = '',
    this.shopLogo = '',
    this.shopType = 0,
    this.descScore = 0,
    this.serviceScore = 0,
    this.shipScore = 0,
  });

  @override
  State<ShopPage> createState() => _ShopPageState();
}

class _ShopPageState extends State<ShopPage> {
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
    try {
      final list = await MyNewApiByShopGoods()
          .request(RequestParams(showDefaultLoading: false, data: {
            'sellerId': widget.sellerId,
            'pageId': '1',
            'pageSize': '100',
          }));
      if (!mounted) return;
      setState(() {
        _goods = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final name =
        widget.shopName.trim().isEmpty ? '商家店铺' : widget.shopName.trim();
    return Scaffold(
      appBar: AppBar(
        title: Text(name),
        elevation: 0,
      ),
      body: _loading
          ? const GoodsListSkeleton()
          : _error != null
              ? _buildError()
              : _goods.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('该店铺暂无推广商品',
                              style: TextStyle(color: Colors.grey)),
                          const SizedBox(height: 12),
                          TextButton(onPressed: _load, child: const Text('重试')),
                        ],
                      ),
                    )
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

  //店铺头部:logo + 店名/平台标识 + 三项评分
  Widget _buildHeader() {
    return Container(
      margin: const EdgeInsets.fromLTRB(
          kDefaultPadding, kDefaultPadding, kDefaultPadding, 0),
      padding: const EdgeInsets.all(14),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.all(Radius.circular(8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              //店铺logo
              ClipRRect(
                borderRadius: const BorderRadius.all(Radius.circular(6)),
                child: widget.shopLogo.isNotEmpty
                    ? ImageView(
                        image: MyImage.network(
                          url: widget.shopLogo,
                          params: ImageParams(
                              width: 56, height: 56, fit: BoxFit.cover),
                        ),
                      )
                    : Container(
                        width: 56,
                        height: 56,
                        color: const Color(0xFFFFEEEE),
                        alignment: Alignment.center,
                        child: const Icon(Icons.storefront,
                            size: 30, color: Color(0xFFE02020)),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.shopName.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF222222))),
                    const SizedBox(height: 6),
                    //平台标识:天猫红色 / 淘宝橙色
                    Text(
                      widget.shopType == 1 ? '天猫TMALL' : '淘宝TAOBAO',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        fontStyle: FontStyle.italic,
                        color: widget.shopType == 1
                            ? const Color(0xFFE02020)
                            : const Color(0xFFFF6A00),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          //三项评分
          Text.rich(
            TextSpan(children: [
              _scoreSpan('宝贝描述:', widget.descScore),
              const TextSpan(text: '     '),
              _scoreSpan('卖家服务:', widget.serviceScore),
              const TextSpan(text: '     '),
              _scoreSpan('物流服务:', widget.shipScore),
            ]),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  ///评分片段:灰色 label + 深色数值
  TextSpan _scoreSpan(String label, num score) {
    return TextSpan(
      text: label,
      style: const TextStyle(color: Colors.grey, fontSize: 13),
      children: [
        TextSpan(
          text: ' $score',
          style: const TextStyle(
              color: Color(0xFF333333),
              fontSize: 13,
              fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _buildList() {
    return AppRefresh(
      onRefresh: _load,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _buildHeader()),
          SliverPadding(
            padding: const EdgeInsets.all(kDefaultPadding),
            sliver: SliverWaterfallFlow.count(
              crossAxisCount: context.waterfallFlowCrossAxisCount,
              mainAxisSpacing: kDefaultPadding,
              crossAxisSpacing: kDefaultPadding,
              children: [
                for (final g in _goods) WaterfallGoodsCard(g),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
