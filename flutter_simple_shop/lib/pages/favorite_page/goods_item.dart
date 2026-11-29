part of '../index.dart';

// 收藏商品列表卡片布局
class FavoriteGoodsItem extends StatelessWidget {
  final MyFavoritesModel item;
  final bool isShowEditIcon; //是否显示选中按钮
  final List<String>? selectListIds;
  final UserProvider? userProvider;
  final FavoritesRepository repository;

  const FavoriteGoodsItem(
      {required this.item,
      required this.isShowEditIcon,
      this.selectListIds,
      this.userProvider,
      super.key,
      required this.repository});

  @override
  Widget build(BuildContext context) {
    final price = double.tryParse(item.arrivalPrice) ?? 0;
    final origin = double.tryParse(item.amount) ?? 0;
    final coupon =
        (item.couponPrice > 0 ? item.couponPrice : (origin - price)).round();
    final validDays = _validDays;
    return Stack(children: <Widget>[
      Slidable(
        key: ValueKey(item.id),
        endActionPane: ActionPane(
            extentRatio: 0.2,
            motion: const ScrollMotion(),
            children: [
              SlidableAction(
                onPressed: _removeItem,
                backgroundColor: const Color(0xFFFE4A49),
                foregroundColor: Colors.white,
                icon: Icons.delete,
                label: '删除',
              )
            ]),
        child: GestureDetector(
          //整卡可点,直接进商品详情
          onTap: () => NavigatorUtil.gotoGoodsDetailPage(
              context, item.productId,
              newViewPage: true,
              product: NavigatorUtil.productFromFavorite(item)),
          behavior: HitTestBehavior.translucent,
          // 大淘客收藏页同款横条卡片:左方图 + 右侧标题/券后价/券标/详情入口
          child: Container(
            margin: const EdgeInsets.only(left: 10, right: 10, bottom: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: context.isDarkModel
                  ? const Color(0xFF252525)
                  : Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    SizedBox(
                      width: 130,
                      height: 130,
                      child: SimpleImage(
                        url: item.imageUrl,
                        radius: 8.borderRadius,
                      ),
                    ),
                    // 省钱助手入口:点开看省钱攻略/比价/百科(佣金走自己联盟)
                    Positioned(
                      right: 4,
                      top: 4,
                      child: SavingsEntryButton(keyword: item.title),
                    ),
                    // 参考站同款:图片底部灰色半透明「剩余有效期」条
                    if (validDays > 0)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: Container(
                          height: 22,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0x99000000),
                            borderRadius: const BorderRadius.only(
                                bottomLeft: Radius.circular(8),
                                bottomRight: Radius.circular(8)),
                          ),
                          child: Text('剩余有效期${validDays}天',
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 10)),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 130,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              margin: const EdgeInsets.only(top: 2, right: 5),
                              width: 15,
                              height: 15,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: const Color(0xFFFF2B22),
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: const Text('淘',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      height: 1.1)),
                            ),
                            Expanded(
                              child: Text(
                                item.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  height: 1.35,
                                  color: context.isDarkModel
                                      ? Colors.white
                                      : const Color(0xFF333333),
                                ),
                              ),
                            ),
                          ],
                        ),
                        // 卖点标签(如「赠10g面霜」「立减38.8」)
                        if (item.specialText.isNotEmpty)
                          Row(
                            children: [
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 5, vertical: 1),
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                        color: const Color(0xFFFF0137),
                                        width: 1),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                  child: Text(
                                    item.specialText.first,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: Color(0xFFFE3560), fontSize: 10),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        // 券后价左 + 券额红标右(与参考站一致)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            const Text('券后',
                                style: TextStyle(
                                    fontSize: 11, color: Color(0xFF666666))),
                            const Text('¥',
                                style: TextStyle(
                                    fontSize: 13,
                                    color: Color(0xFFFF2B22),
                                    fontWeight: FontWeight.bold)),
                            Text(
                              _fmtPrice(item.arrivalPrice),
                              style: const TextStyle(
                                  fontSize: 21,
                                  color: Color(0xFFFF2B22),
                                  fontWeight: FontWeight.w800),
                            ),
                            const Spacer(),
                            if (coupon > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 5, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFF3B30),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                                child: Text('券 $coupon元',
                                    style: const TextStyle(
                                        color: Colors.white, fontSize: 10)),
                              ),
                          ],
                        ),
                        // 店铺名左 + 已售右
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                "${item.shopName.isNotEmpty ? item.shopName : '商品详情'} >",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 11, color: Color(0xFF999999)),
                              ),
                            ),
                            if (item.monthSales > 0)
                              Text(
                                _soldText(item.monthSales),
                                style: const TextStyle(
                                    fontSize: 11, color: Color(0xFF999999)),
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
        ),
      ),
      isShowEditIcon
          ? Positioned(
              right: 10,
              top: 10,
              child: Container(
                width: 100,
                height: 250,
                decoration: const BoxDecoration(
                    borderRadius: BorderRadius.all(Radius.circular(15))),
                child: Checkbox(
                  value: isSelectValue(),
                  onChanged: (value) {
                    if (value!) {
                      userProvider!.addRemoveFavoriteGoodsId(item.productId);
                    } else {
                      userProvider!.removeFavoriteGoodsId(item.productId);
                    }
                  },
                ),
              ),
            )
          : Container()
    ]);
  }

  /// 有效期天数(对应参考站图片底部灰色条)
  int get _validDays {
    final end = DateTime.tryParse(item.endTime);
    if (end == null) return 0;
    final days = end.difference(DateTime.now()).inDays;
    return days > 0 ? days : 0;
  }

  /// 已售文案:万级简写
  String _soldText(int v) {
    if (v >= 10000) {
      final w = v / 10000;
      return '已售${w.toStringAsFixed(w % 1 == 0 ? 0 : 1)}万+';
    }
    return '已售$v+';
  }

  /// 价格格式化:去掉无意义的小数尾零
  String _fmtPrice(String raw) {
    final v = double.tryParse(raw);
    if (v == null) return raw;
    final s = v.toStringAsFixed(2);
    return s.endsWith('.00') ? s.substring(0, s.length - 3) : s;
  }

  ///删除(本地)
  void _removeItem(BuildContext ctx) {
    //本地删除后由 LocalFavorites 变更通知驱动仓库刷新
    LocalFavorites.instance.remove(item);
  }

  //计算是否在将在删除列表中
  bool isSelectValue() {
    // 如果不存在则返回-1
    var index = selectListIds!.indexOf(item.productId);
    if (index == -1) {
      return false;
    }
    return true;
  }

  // 建立有效期组件
  Widget _calcDateHowLong() {
    var now = DateTime.now();
    var endTime = DateTime.tryParse(item.endTime);
    if (endTime != null) {
      var difference = endTime.difference(now);
      Widget returnWidget =
          Text('剩余有效期${difference.inDays}天${difference.inHours % 24}小时');
      if (difference.inDays < 0) {
        returnWidget = const Text('已失效');
      }
      return returnWidget;
    }

    return const SizedBox.shrink();
  }
}
