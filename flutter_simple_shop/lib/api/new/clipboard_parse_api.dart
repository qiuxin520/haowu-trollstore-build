part of 'part.dart';

///大淘客「淘系万能解析」结果(剪贴板识别用)
///服务端封装的是大淘客 /api/tb-service/parse-content:
///可解析淘口令、淘宝/天猫商品链接、淘宝短链(m.tb.cn)等任意淘系内容
class TbParseContentResult {
  ///商品id(解析到商品才有)
  final String goodsId;

  ///商品标题
  final String title;

  ///主图
  final String pic;

  ///到手价
  final double actualPrice;

  ///券后价(到手价):大淘客单品详情的 actualPrice
  final double couponPrice;

  ///优惠券面额(如"券30元"),来自单品详情 couponPrice;与券后价不是一回事
  final double couponAmount;

  ///优惠券使用门槛(如"49"表示满49可用)
  final String couponCondition;

  ///优惠券链接
  final String couponLink;

  ///商品推广短链(实测会重定向到 uland coupon/edetail 领券页)
  final String shortUrl;

  ///商品详情页链接(uland item/edetail 或原始商品链接,直达商品详情)
  final String itemLink;

  ///淘宝原始商品链接(item.taobao.com)。
  ///解析接口不返回价格字段,但该链接常带 price= 商品价参数,用于价格兜底
  final String originUrl;

  ///超级券链接(「粉丝福利购」页,带"买N件省N元/立即领券"模块)
  ///普通商品该字段为空,只有参加了超级券活动的商品才有值
  final String superCouponLink;

  ///上游生成的淘口令
  final String tkl;

  ///原价(有券时用于详情页划线价)
  final double originalPrice;

  ///店铺名
  final String shopName;

  ///销量
  final String monthSales;

  const TbParseContentResult({
    this.goodsId = '',
    this.title = '',
    this.pic = '',
    this.actualPrice = 0,
    this.couponPrice = 0,
    this.couponAmount = 0,
    this.couponCondition = '',
    this.couponLink = '',
    this.shortUrl = '',
    this.itemLink = '',
    this.originUrl = '',
    this.superCouponLink = '',
    this.tkl = '',
    this.originalPrice = 0,
    this.shopName = '',
    this.monthSales = '',
  });

  ///能直达商品详情页的链接:优先 itemLink,其次原始商品链接 originUrl。
  ///注意不要用 couponLink/shortUrl —— 实测它们落地到 uland coupon/edetail 领券页,
  ///而不是商品详情页。
  String get detailLink => itemLink;

  ///「粉丝福利购」页链接:超级券短链优先,其次长链。
  ///空表示商品没有超级券活动,只能退而求其次用普通券页/商品页。
  String get fanLiLink => superCouponLink;

  ///解析出了可跳转的商品
  ///注意:上游 parse-content 常把标题放在 cpsFullTpwd 里而 itemName 为空,
  ///所以不能用 title 判断是否有商品,只要有商品id即可弹卡片
  bool get hasGoods => goodsId.isNotEmpty;

  ///把解析结果转成 APP 内商品详情模型,用于「查看详情」在应用内渲染
  ///(这类淘口令商品往往不在大淘客库内,详情接口会报10099,直接用解析数据渲染)。
  ProductModel toProduct() => ProductModel(
        goodsId: goodsId,
        id: int.tryParse(goodsId) ?? 0,
        dtitle: title,
        title: title,
        mainPic: pic,
        imgs: pic,
        actualPrice: actualPrice > 0 ? actualPrice : couponPrice,
        originalPrice: originalPrice > 0 ? originalPrice : 0,
        couponPrice: couponPrice,
        itemLink: itemLink,
        couponLink: couponLink,
        shopName: shopName,
        monthSales: int.tryParse(monthSales) ?? 0,
      );

  ///把解析结果转成详情页购买按钮所需的券链接模型
  CouponLinkResult toCouponLink() => CouponLinkResult(
        couponClickUrl: fanLiLink.isNotEmpty ? fanLiLink : couponLink,
        itemUrl: shortUrl.isNotEmpty ? shortUrl : itemLink,
        shortUrl: shortUrl,
        longTpwd: tkl,
        tpwd: tkl,
        actualPrice: actualPrice,
        originalPrice: originalPrice,
      );

  ///用大淘客「单品详情」补全价格:parse-content 只给商品id,券后价/原价/
  ///券面额/月销/店铺都要靠详情接口按同一个加密 goodsId 查。
  ///失败时调用方直接吞掉异常,保留解析结果原样,不影响弹商品卡。
  TbParseContentResult mergeDetail(Map<String, dynamic> d) {
    String str(String key) => (d[key] ?? '').toString().trim();
    double num(String key) => double.tryParse(str(key)) ?? 0;

    final detailActual = num('actualPrice');
    final detailOriginal = num('originalPrice');
    final detailCouponAmount = num('couponPrice'); //详情里的 couponPrice 是券面额
    final detailTitle = str('dtitle').isNotEmpty ? str('dtitle') : str('title');
    final detailPic = str('mainPic');

    return TbParseContentResult(
      goodsId: goodsId,
      title: detailTitle.isNotEmpty ? detailTitle : title,
      pic: detailPic.isNotEmpty ? detailPic : pic,
      actualPrice: detailActual > 0 ? detailActual : actualPrice,
      //券后价与到手价同源,兼容弹窗/详情页以 couponPrice 判断券后价的逻辑
      couponPrice: detailActual > 0 ? detailActual : couponPrice,
      couponAmount:
          detailCouponAmount > 0 ? detailCouponAmount : couponAmount,
      couponCondition: str('couponConditions').isNotEmpty
          ? str('couponConditions')
          : couponCondition,
      couponLink: couponLink,
      shortUrl: shortUrl,
      //详情接口的 itemLink 与解析结果的 id 编码不同,保留已验证可用的原链接
      itemLink: itemLink,
      originUrl: originUrl,
      superCouponLink: superCouponLink,
      tkl: tkl,
      originalPrice: detailOriginal > 0 ? detailOriginal : originalPrice,
      shopName: str('shopName').isNotEmpty ? str('shopName') : shopName,
      monthSales: str('monthSales').isNotEmpty ? str('monthSales') : monthSales,
    );
  }

  factory TbParseContentResult.fromJson(Map<String, dynamic> json) {
    //上游字段命名偶有变动,多备几个候选键兜底
    String pick(List<String> keys) {
      for (final key in keys) {
        final value = json[key];
        if (value != null && value.toString().trim().isNotEmpty) {
          return value.toString().trim();
        }
      }
      return '';
    }

    double numOf(List<String> keys) => double.tryParse(pick(keys)) ?? 0;

    //主图可能是逗号分隔的多图字段,取第一张
    var picRaw = pick(['pic', 'mainPic', 'pics', 'main_pic']);
    if (picRaw.contains(',')) picRaw = picRaw.split(',').first;

    //标题兜底:实测 parse-content 的 itemName 常为空,但完整淘口令 cpsFullTpwd
    //末尾带商品标题,形如 "... https://m.tb.cn/h.xxx  【38任选10】好丽友...",取空格后的标题部分
    var titleRaw = pick(['title', 'dtitle', 'itemName']);
    if (titleRaw.isEmpty) {
      final fullTkl = pick(['cpsFullTpwd', 'cps_full_tpwd']);
      final m = RegExp(r'https?://\S+\s+(.+)$').firstMatch(fullTkl);
      if (m != null) titleRaw = m.group(1)?.trim() ?? '';
    }

    //价格兜底:解析接口不返回价格字段,但淘宝原始链接 originUrl 常带
    //price= 商品价参数(如 item.htm?...&price=10.09),取它当作到手价显示
    final originUrlRaw = pick(['originUrl', 'origin_url']);
    var priceFromUrl = 0.0;
    if (originUrlRaw.isNotEmpty) {
      final uri = Uri.tryParse(originUrlRaw);
      priceFromUrl = double.tryParse(uri?.queryParameters['price'] ?? '') ?? 0;
    }
    final parsedActual = numOf(['actualPrice', 'actual_price', 'quanhou_jiage']);

    return TbParseContentResult(
      //上游 parse-content 的标题字段是 itemName(实测),必须兜底
      goodsId: pick(['goodsId', 'id', 'goods_id', 'itemId']),
      title: titleRaw.isNotEmpty ? titleRaw : '发现同款商品',
      pic: picRaw,
      actualPrice: parsedActual > 0 ? parsedActual : priceFromUrl,
      couponPrice: numOf(['couponPrice', 'coupon_price']),
      couponAmount: numOf(['couponAmount', 'coupon_amount', 'couponMoney']),
      couponCondition: pick(['couponConditions', 'coupon_condition']),
      couponLink: pick([
        'couponLink',
        'coupon_link',
        'couponClickUrl',
        'couponLongUrl',
      ]),
      shortUrl: pick([
        'shortUrl',
        'short_url',
        'cpsShortUrl',
        'cpsLongUrl',
      ]),
      //商品详情链接:itemLink(uland item/edetail)优先,originUrl 兜底。
      //必须从 shortUrl 候选里移除 itemLink,避免被 s.click 短链抢先。
      itemLink: pick(['itemLink', 'item_link', 'originUrl']),
      originUrl: originUrlRaw,
      //超级券链接:短链优先,其次长链。有值时「优惠购买」打开的就是粉丝福利购页
      superCouponLink: pick([
        'couponSuperedShortUrl',
        'couponSuperedLongUrl',
        'cpsSuperedShortUrl',
        'cpsSuperedLongUrl',
      ]),
      tkl: pick(['shortTpwd', 'tkl', 'tpwd']),
      originalPrice: numOf(['originalPrice', 'original_price', 'reservePrice']),
      shopName: pick(['shopName', 'shop_name']),
      monthSales: pick(['monthSales', 'month_sales', 'sales']),
    );
  }
}

///淘系万能解析接口(剪贴板识别)
///注意:剪贴板内容不含淘系内容时服务端/上游会返回失败(BaseApiException),调用方需自行捕获静默处理
class MyNewApiByTbParseContent extends MyBaseApi<TbParseContentResult> {
  MyNewApiByTbParseContent()
      : super('/tkapi/api/v1/dtk/apis/tb-parse-content');

  @override
  TbParseContentResult covertToModel(DartTypeModel data, RequestParams param) {
    var raw = jsonFieldOf(data, 'data');
    //服务端把上游原文 JSON 作为字符串塞进 data,需要二次解码
    if (raw is String && raw.isNotEmpty) {
      raw = jsonDecode(raw);
    }
    if (raw is Map) {
      return TbParseContentResult.fromJson(Map<String, dynamic>.from(raw));
    }
    throw const BaseApiException.businessException(message: '未识别到淘系内容');
  }
}

///大淘客「单品详情」:淘口令解析只给商品id,没有价格。
///用同一个加密 goodsId 查券后价(actualPrice)、原价、券面额、销量、店铺名,
///弹窗才能直接显示商品和券后价,不必先跳详情再等一次接口。
class MyNewApiByTbDetail extends MyBaseApi<Map<String, dynamic>> {
  MyNewApiByTbDetail() : super('/tkapi/api/v1/dtk/apis/detail');

  @override
  Map<String, dynamic> covertToModel(DartTypeModel data, RequestParams param) {
    var raw = jsonFieldOf(data, 'data');
    //兼容服务端把上游原文当字符串塞进 data 的形态
    if (raw is String && raw.isNotEmpty) {
      raw = jsonDecode(raw);
    }
    if (raw is Map) return Map<String, dynamic>.from(raw);
    throw const BaseApiException.businessException(message: '商品详情为空');
  }
}
