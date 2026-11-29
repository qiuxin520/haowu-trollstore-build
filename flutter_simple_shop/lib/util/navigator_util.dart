part of 'index.dart';

// 路由工具类
class NavigatorUtil {
  // 跳转商品详情页方法
  //
  // 传入 [product] 时直接携带已加载的商品数据进详情,首屏秒开并用卡片数据渲染,
  // 避免重新请求详情接口(慢,且部分下架商品会 404);后台再静默补全券链接。
  // 不传时回退老的 goodsId 逻辑(仅剪贴板解析等拿不到完整商品的场景)。
  static void gotoGoodsDetailPage(
    BuildContext context,
    String goodsId, {
    bool newViewPage = false,
    Product? product,
    CouponLinkResult? couponLink,
  }) {
    if (product != null) {
      context.push(pagerUtil.goodsDetail.routername,
          extra: DetailExtra(product: product, couponLink: couponLink));
    } else {
      context.push(pagerUtil.goodsDetail.routername, extra: goodsId);
    }
  }

  /// 携带已加载商品数据进入详情页:首屏直接渲染(秒开),后台再补全券链接。
  static void gotoGoodsDetailWithExtra(BuildContext context, DetailExtra extra) {
    context.push(pagerUtil.goodsDetail.routername, extra: extra);
  }

  ///品牌页商品 → Product(字段全小写),用于详情页秒开
  static Product productFromBrand(BrandGoodslist g) => Product(
        goodsId: g.goodsid,
        id: g.id,
        dtitle: g.dtitle,
        title: g.title,
        mainPic: g.mainpic,
        actualPrice: g.actualprice,
        originalPrice: g.originprice,
        couponPrice: g.couponprice,
        couponEndTime: g.couponendtime,
        couponStartTime: g.couponstarttime,
        couponConditions: g.couponconditions,
        couponLink: g.couponlink,
        monthSales: g.monthsales,
      );

  ///浏览足迹 → Product,用于详情页秒开
  static Product productFromFootprint(FootprintItem item) => Product(
        goodsId: item.goodsId,
        title: item.title,
        dtitle: item.title,
        mainPic: item.imageUrl,
        actualPrice: item.price,
        originalPrice: item.originalPrice,
        couponPrice: item.originalPrice > item.price
            ? item.originalPrice - item.price
            : 0,
      );

  ///收藏 → Product,用于详情页秒开
  static Product productFromFavorite(MyFavoritesModel item) => Product(
        goodsId: item.productId,
        title: item.title,
        dtitle: item.title,
        mainPic: item.imageUrl,
        actualPrice: num.tryParse(item.arrivalPrice) ?? 0,
        originalPrice: num.tryParse(item.amount) ?? 0,
        couponPrice: item.couponPrice,
        couponEndTime: item.endTime,
        shopName: item.shopName,
        monthSales: item.monthSales,
      );

  ///小编推荐商品 → Product,用于详情页秒开
  static Product productFromEditor(EditorGoods goods) => Product(
        goodsId: goods.id,
        title: goods.title,
        dtitle: goods.title,
        mainPic: goods.pic,
        actualPrice: goods.jiage,
        originalPrice: num.tryParse(goods.yuanjia) ?? goods.jiage,
        couponPrice: goods.quanJine,
        monthSales: goods.xiaoliang,
      );

//  跳转到错误页面
  static void gotoErrorPage(BuildContext context) {
    context.navToWidget(to: const NotFoundPage());
  }

  //跳转到钉钉抢页面
  static void goTODdqPage(BuildContext context) {
    context.navToWidget(to: const DdqIndexHome());
  }

  // 跳转到登入页面
  static void gotoUserLoginPage(BuildContext context) {
    context.navToWidget(to: const UserLoginPage());
  }

  // 跳转到绑定订单页面
  static void gotoOrderAddIndexPage(BuildContext context) {
    context.navToWidget(to: const OrderAddIndexPage());
  }

  static void gotoOrderAllIndexPage(BuildContext context, String stype) {
    context.navToWidget(
        to: MyOrderHomePage(
      stype: stype,
    ));
  }

  // 前往好单库商品详情页面
  static void gotoHaodankuGoodsDetailPage(BuildContext context, String? goodsId) {
    context.navToWidget(to: HaoDanKuDetailItem(goodsId: goodsId!));
  }

  /// 跳转到搜索页面
  ///
  /// [worlds] 初始化搜索关键字

  void toSearchPage(BuildContext context, {String? worlds}) {
    context.navToWidget(
        to: SearchPage(
      initSearchKeyWord: worlds ?? '',
    ));
  }

  ///显示隐私政策的弹出
  ///TODO 临时注释:调试期跳过隐私弹窗,修完后恢复下面注释即可
  static Future<void> showPrivacyPolicyDialog(BuildContext context) async {
    // final ctx = context;
    // getIt.get<PrivacyCache>().isAgree().then((value) {
    //   if (value.not && ctx.mounted) {
    //     //弹出隐私政策的弹出
    //     showDialog<bool>(
    //         context: context,
    //         builder: (_) {
    //           return const PrivacyDialog();
    //         }).then((result) {
    //       if (result?.not == true) {
    //         exit(0);
    //       }
    //     });
    //   }
    // });
  }
}
