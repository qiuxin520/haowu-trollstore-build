part of 'part.dart';

/// 商品平台注册表。
/// Product 是第三方生成模型，不能安全新增字段；这里用 goodsId 关联平台，
/// 供瀑布流商品卡读取来源平台并展示角标。
class ProductPlatformRegistry {
  static final Map<String, String> _platforms = {};
  static final Map<String, String> _links = {};
  static final Map<String, String> _convertKeys = {};

  static String _key(String goodsId, String title, String image) =>
      '$goodsId|$title|$image';

  static void register(String goodsId, String title, String image, String platform,
      {String link = '', String convertKey = ''}) {
    final key = _key(goodsId, title, image);
    if (goodsId.isNotEmpty && platform.isNotEmpty) {
      _platforms[key] = platform;
    }
    if (link.isNotEmpty) _links[key] = link;
    if (convertKey.isNotEmpty) _convertKeys[key] = convertKey;
  }

  static String platformOf(String goodsId, String title, String image) =>
      _platforms[_key(goodsId, title, image)] ?? '';

  static String linkOf(String goodsId, String title, String image) =>
      _links[_key(goodsId, title, image)] ?? '';

  static String convertKeyOf(String goodsId, String title, String image) =>
      _convertKeys[_key(goodsId, title, image)] ?? '';
}

/// AI 导购返回的商品卡片
class AiProductCard {
  final String goodsId;
  final String title;
  final String image;
  final double price;
  final double originalPrice;
  final double couponPrice;
  final String shopName;
  final int monthSales;
  final String platform;
  /// 来源: dtk=大淘客(可走详情接口) / hdk=好单库(库内渲染)
  final String source;
  /// 大淘客数字id,source=dtk 时有值,用于走 product-detail-all 详情接口
  final int dtkId;
  /// 平台真实商品链接(唯品会 itemurl / 拼多多 H5),未装App时浏览器打开
  final String link;
  /// 转链用的平台加密标识:拼多多=goods_sign,唯品会=goodsid
  final String convertKey;

  const AiProductCard({
    this.goodsId = '',
    this.title = '',
    this.image = '',
    this.price = 0,
    this.originalPrice = 0,
    this.couponPrice = 0,
    this.shopName = '',
    this.monthSales = 0,
    this.platform = 'taobao',
    this.source = 'dtk',
    this.dtkId = 0,
    this.link = '',
    this.convertKey = '',
  });

  /// 是否来自大淘客且带有效数字id(可走大淘客详情接口)
  bool get canUseDtkDetail => source == 'dtk' && dtkId > 0;

  Map<String, dynamic> toJson() => {
        'goodsId': goodsId,
        'title': title,
        'image': image,
        'price': price,
        'originalPrice': originalPrice,
        'couponPrice': couponPrice,
        'shopName': shopName,
        'monthSales': monthSales,
        'platform': platform,
        'source': source,
        'dtkId': dtkId,
        'link': link,
        'convertKey': convertKey,
      };

  factory AiProductCard.fromJson(Map<String, dynamic> json) => AiProductCard(
        goodsId: (json['goodsId'] as String?) ?? '',
        title: (json['title'] as String?) ?? '',
        image: (json['image'] as String?) ?? '',
        price: (json['price'] as num?)?.toDouble() ?? 0,
        originalPrice: (json['originalPrice'] as num?)?.toDouble() ?? 0,
        couponPrice: (json['couponPrice'] as num?)?.toDouble() ?? 0,
        shopName: (json['shopName'] as String?) ?? '',
        monthSales: (json['monthSales'] as num?)?.toInt() ?? 0,
        platform: (json['platform'] as String?) ?? 'taobao',
        source: (json['source'] as String?) ?? 'dtk',
        dtkId: (json['dtkId'] as num?)?.toInt() ?? 0,
        link: (json['link'] as String?) ?? '',
        convertKey: (json['convertKey'] as String?) ?? '',
      );

  /// 转成 APP 商品详情模型,用于点击进详情直接渲染(库外商品)
  Product toProduct() {
    ProductPlatformRegistry.register(goodsId, title, image, platform,
        link: link, convertKey: convertKey);
    return Product(
        goodsId: goodsId,
        id: dtkId,
        title: title,
        dtitle: title,
        mainPic: image,
        //详情页轮播读的是 imgs，不是 mainPic；AI 卡片只有一张图，必须同时写入，
        //否则 getImages() 会把空串 split 成 ['']，表现为顶部主图整块灰色空白。
        imgs: image,
        detailPics: image,
        actualPrice: price,
        originalPrice: originalPrice,
        couponPrice: couponPrice,
        shopName: shopName,
        monthSales: monthSales,
      );
  }
}

/// 海纳跨平台比价卡片(什么值得买好价/商品检索)
class HainaPriceCard {
  final String title;
  final double price;
  final double originalPrice;
  final String image;
  final String mall;
  final String content;
  final String detailUrl;
  final String directLink;
  final String pubDate;
  final String shopName;
  final double goodRate;
  final String buyAdvice;
  final String source;
  final List<HainaPriceTag> priceTags;
  final List<HainaPlatformPrice> platforms;

  const HainaPriceCard({
    this.title = '',
    this.price = 0,
    this.originalPrice = 0,
    this.image = '',
    this.mall = '',
    this.content = '',
    this.detailUrl = '',
    this.directLink = '',
    this.pubDate = '',
    this.shopName = '',
    this.goodRate = 0,
    this.buyAdvice = '',
    this.source = 'discount',
    this.priceTags = const [],
    this.platforms = const [],
  });

  factory HainaPriceCard.fromJson(Map<String, dynamic> json) => HainaPriceCard(
        title: (json['title'] as String?) ?? '',
        price: (json['price'] as num?)?.toDouble() ?? 0,
        originalPrice: (json['originalPrice'] as num?)?.toDouble() ?? 0,
        image: (json['image'] as String?) ?? '',
        mall: (json['mall'] as String?) ?? '',
        content: (json['content'] as String?) ?? '',
        detailUrl: (json['detailUrl'] as String?) ?? '',
        directLink: (json['directLink'] as String?) ?? '',
        pubDate: (json['pubDate'] as String?) ?? '',
        shopName: (json['shopName'] as String?) ?? '',
        goodRate: (json['goodRate'] as num?)?.toDouble() ?? 0,
        buyAdvice: (json['buyAdvice'] as String?) ?? '',
        source: (json['source'] as String?) ?? 'discount',
        priceTags: _asMapList(json['priceTags'])
            .map(HainaPriceTag.fromJson)
            .toList(),
        platforms: _asMapList(json['platforms'])
            .map(HainaPlatformPrice.fromJson)
            .toList(),
      );

  /// 通用的 List<Map> 安全转换(Web 混淆后 as List?/whereType 类型判断会失败,
  /// 用 Map<String,dynamic>.from 兼容任意 Map 实现)。
  static List<Map<String, dynamic>> _asMapList(dynamic v) {
    if (v is! List) return const [];
    return v
        .map((e) => e is Map ? Map<String, dynamic>.from(e) : <String, dynamic>{})
        .toList();
  }

  /// 通用的 List<String> 安全转换(Web 混淆兼容)
  static List<String> _asStringList(dynamic v) {
    if (v is! List) return const [];
    return v.map((e) => e.toString()).toList();
  }
}

/// 历史价格标签(常卖价/历史最低/30天最低等)
class HainaPriceTag {
  final String title;
  final String price;
  const HainaPriceTag({this.title = '', this.price = ''});
  factory HainaPriceTag.fromJson(Map<String, dynamic> json) =>
      HainaPriceTag(
        title: (json['title'] as String?) ?? '',
        price: (json['price'] as String?) ?? '',
      );
}

/// 同款商品在某平台的报价
class HainaPlatformPrice {
  final String mall;
  final String shop;
  final double price;
  final String url;
  const HainaPlatformPrice({
    this.mall = '',
    this.shop = '',
    this.price = 0,
    this.url = '',
  });
  factory HainaPlatformPrice.fromJson(Map<String, dynamic> json) =>
      HainaPlatformPrice(
        mall: (json['mall'] as String?) ?? '',
        shop: (json['shop'] as String?) ?? '',
        price: (json['price'] as num?)?.toDouble() ?? 0,
        url: (json['url'] as String?) ?? '',
      );
}

/// 海纳「内容检索 Pro」选购攻略文章卡
class HainaArticleCard {
  final String title;
  final String context;
  final String source;
  final String articleLink;
  final String publishTime;
  const HainaArticleCard({
    this.title = '',
    this.context = '',
    this.source = '',
    this.articleLink = '',
    this.publishTime = '',
  });
  factory HainaArticleCard.fromJson(Map<String, dynamic> json) => HainaArticleCard(
        title: (json['title'] as String?) ?? '',
        context: (json['context'] as String?) ?? '',
        source: (json['source'] as String?) ?? '',
        articleLink: (json['articleLink'] as String?) ?? '',
        publishTime: (json['publishTime'] as String?) ?? '',
      );
}

/// 海纳商品规格参数项
class HainaParameter {
  final String key;
  final String value;
  const HainaParameter({this.key = '', this.value = ''});
  factory HainaParameter.fromJson(Map<String, dynamic> json) =>
      HainaParameter(
        key: (json['key'] as String?) ?? '',
        value: (json['value'] as String?) ?? '',
      );
}

/// 海纳用户口碑项(优点/缺点)
class HainaComment {
  final String attributeName;
  final String attributeValue;
  final List<String> quotes;
  const HainaComment({
    this.attributeName = '',
    this.attributeValue = '',
    this.quotes = const [],
  });
  factory HainaComment.fromJson(Map<String, dynamic> json) => HainaComment(
        attributeName: (json['attributeName'] as String?) ?? '',
        attributeValue: (json['attributeValue'] as String?) ?? '',
        quotes: HainaPriceCard._asStringList(json['quotes']),
      );
}

/// 海纳「商品信息」百科卡(简介+参数+口碑)
class HainaInfoCard {
  final String entityName;
  final String brand;
  final String domain;
  final String description;
  final List<HainaParameter> parameters;
  final List<HainaComment> comments;
  final List<String> skuAxes;
  const HainaInfoCard({
    this.entityName = '',
    this.brand = '',
    this.domain = '',
    this.description = '',
    this.parameters = const [],
    this.comments = const [],
    this.skuAxes = const [],
  });
  factory HainaInfoCard.fromJson(Map<String, dynamic> json) => HainaInfoCard(
        entityName: (json['entityName'] as String?) ?? '',
        brand: (json['brand'] as String?) ?? '',
        domain: (json['domain'] as String?) ?? '',
        description: (json['description'] as String?) ?? '',
        parameters: HainaPriceCard._asMapList(json['parameters'])
            .map(HainaParameter.fromJson)
            .toList(),
        comments: HainaPriceCard._asMapList(json['comments'])
            .map(HainaComment.fromJson)
            .toList(),
        skuAxes: HainaPriceCard._asStringList(json['skuAxes']),
      );
}

/// 海纳「图搜商品」结果卡
class HainaImageProduct {
  final String title;
  final String image;
  final String url;
  final String mall;
  final String brand;
  final String category;
  const HainaImageProduct({
    this.title = '',
    this.image = '',
    this.url = '',
    this.mall = '',
    this.brand = '',
    this.category = '',
  });
  factory HainaImageProduct.fromJson(Map<String, dynamic> json) =>
      HainaImageProduct(
        title: (json['title'] as String?) ?? '',
        image: (json['image'] as String?) ?? '',
        url: (json['url'] as String?) ?? '',
        mall: (json['mall'] as String?) ?? '',
        brand: (json['brand'] as String?) ?? '',
        category: (json['category'] as String?) ?? '',
      );
}

/// 酷品推荐:什么值得买当天发布的原始优惠文案(当天没有则后端返回 null)
class HainaOffer {
  final String title;
  final String mall;
  final double finalPrice;
  final double originalPrice;
  final String content;
  final String savingTip;
  final double gapAmount;
  final String copyText;
  const HainaOffer({
    this.title = '',
    this.mall = '',
    this.finalPrice = 0,
    this.originalPrice = 0,
    this.content = '',
    this.savingTip = '',
    this.gapAmount = 0,
    this.copyText = '',
  });
  bool get isEmpty => content.isEmpty && savingTip.isEmpty;
  factory HainaOffer.fromJson(Map<String, dynamic> json) => HainaOffer(
        title: (json['title'] as String?) ?? '',
        mall: (json['mall'] as String?) ?? '',
        finalPrice: (json['finalPrice'] as num?)?.toDouble() ?? 0,
        originalPrice: (json['originalPrice'] as num?)?.toDouble() ?? 0,
        content: (json['content'] as String?) ?? '',
        savingTip: (json['savingTip'] as String?) ?? '',
        gapAmount: (json['gapAmount'] as num?)?.toDouble() ?? 0,
        copyText: (json['copyText'] as String?) ?? '',
      );
}

/// AI 导购助手的一次回复
class AiGuideReply {
  /// product / chat / compare / guide / info
  final String type;
  final String reply;
  final String keyword;
  final List<AiProductCard> products;
  /// type=compare 时的跨平台比价卡片
  final List<HainaPriceCard> compareCards;
  /// type=guide 时的选购攻略文章卡
  final List<HainaArticleCard> guideCards;
  /// type=info 时的商品百科卡
  final HainaInfoCard? infoCard;

  const AiGuideReply({
    this.type = 'chat',
    this.reply = '',
    this.keyword = '',
    this.products = const [],
    this.compareCards = const [],
    this.guideCards = const [],
    this.infoCard,
  });

  bool get isProduct => type == 'product' && products.isNotEmpty;
  bool get isCompare => type == 'compare' && compareCards.isNotEmpty;
  bool get isGuide => type == 'guide' && guideCards.isNotEmpty;
  bool get isInfo => type == 'info' && infoCard != null;

  factory AiGuideReply.fromJson(Map<String, dynamic> json) => AiGuideReply(
        type: (json['type'] as String?) ?? 'chat',
        reply: (json['reply'] as String?) ?? '',
        keyword: (json['keyword'] as String?) ?? '',
        products: HainaPriceCard._asMapList(json['products'])
            .map(AiProductCard.fromJson)
            .toList(),
        compareCards: HainaPriceCard._asMapList(json['compareCards'])
            .map(HainaPriceCard.fromJson)
            .toList(),
        guideCards: HainaPriceCard._asMapList(json['guideCards'])
            .map(HainaArticleCard.fromJson)
            .toList(),
        infoCard: json['infoCard'] is Map
            ? HainaInfoCard.fromJson(Map<String, dynamic>.from(json['infoCard'] as Map))
            : null,
      );
}

/// 历史消息(role/content)
class AiGuideHistory {
  final String role;
  final String content;
  const AiGuideHistory({required this.role, required this.content});
  Map<String, dynamic> toJson() => {'role': role, 'content': content};
}

/// AI 导购接口(/api/ai/chat)
///
/// 后台调用 DeepSeek 最长 30s,这里单独放宽超时到 60s,避免误报超时。
class AiGuideApi extends MyBaseApi<AiGuideReply> {
  AiGuideApi() : super('/api/ai/chat', httpMethod: HttpMethod.post);

  static const AiGuideReply empty = AiGuideReply();

  static Future<AiGuideReply> chat(
    String message,
    List<AiGuideHistory> history,
  ) async {
    try {
      return await AiGuideApi().request(RequestParams(
        showDefaultLoading: false,
        showErrorMsg: false,
        // 共享 Dio 单例的全局超时是15s,这里在请求前临时放宽到60s(DeepSeek 最长30s)
        dioStart: (dio, url) async {
          dio.options.connectTimeout = const Duration(seconds: 10);
          dio.options.sendTimeout = const Duration(seconds: 60);
          dio.options.receiveTimeout = const Duration(seconds: 60);
        },
        data: <String, dynamic>{
          'message': message,
          'history': (history.length > 6
                  ? history.sublist(history.length - 6)
                  : history)
              .map((e) => e.toJson())
              .toList(),
        },
      ));
    } catch (e) {
      return AiGuideReply(
        type: 'chat',
        reply: '网络开小差了,请稍后再试~ ($e)',
      );
    }
  }

  @override
  AiGuideReply covertToModel(DartTypeModel data, RequestParams param) {
    if (jsonFieldOf(data, 'data')
        case final Map<String, dynamic> map) {
      return AiGuideReply.fromJson(map);
    }
    return empty;
  }

}

/// 以图搜同款(/api/ai/image-search)
class HainaImageSearchApi extends MyBaseApi<List<HainaImageProduct>> {
  HainaImageSearchApi() : super('/api/ai/image-search', httpMethod: HttpMethod.post);

  static Future<List<HainaImageProduct>> search(String imageUrl) async {
    if (imageUrl.trim().isEmpty) return const [];
    final query = Uri(queryParameters: <String, String>{'imageUrl': imageUrl}).query;
    try {
      return await HainaImageSearchApi().request(RequestParams(
        showDefaultLoading: false,
        showErrorMsg: false,
        urlParseFormat: (uri, _) => '$uri?$query',
      ));
    } catch (_) {
      return const [];
    }
  }

  @override
  List<HainaImageProduct> covertToModel(DartTypeModel data, RequestParams param) {
    final d = jsonFieldOf(data, 'data');
    if (d is List) {
      return d
          .whereType<Map>()
          .map((e) => HainaImageProduct.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    return const [];
  }
}

/// 酷品推荐(/api/ai/offer):什么值得买当天原始文案
class HainaOfferApi extends MyBaseApi<HainaOffer?> {
  HainaOfferApi() : super('/api/ai/offer', httpMethod: HttpMethod.post);

  static Future<HainaOffer?> fetch(String keyword) async {
    if (keyword.trim().isEmpty) return null;
    final query = Uri(queryParameters: <String, String>{'keyword': keyword}).query;
    try {
      return await HainaOfferApi().request(RequestParams(
        showDefaultLoading: false,
        showErrorMsg: false,
        urlParseFormat: (uri, _) => '$uri?$query',
      ));
    } catch (_) {
      return null;
    }
  }

  @override
  HainaOffer? covertToModel(DartTypeModel data, RequestParams param) {
    final d = jsonFieldOf(data, 'data');
    if (d is Map<String, dynamic>) return HainaOffer.fromJson(d);
    if (d is Map) return HainaOffer.fromJson(Map<String, dynamic>.from(d));
    return null;
  }
}

/// 以图搜同款·相册图片上传。
/// 海纳图搜只吃图片 URL,APP 从相册选的图先转 base64 传到这里换成公网 URL,
/// 再调 [HainaImageSearchApi.search] 搜同款。
/// 用 base64 而非 multipart,是为了在 Web/鸿蒙端也保持一致(不依赖平台文件上传实现)。
class AiImageUploadApi extends MyBaseApi<String> {
  AiImageUploadApi() : super('/api/ai/image-upload', httpMethod: HttpMethod.post);

  /// @param base64 纯 base64(不含 data:image/xxx;base64, 前缀也兼容)
  /// @return 公网可访问的图片 URL;失败返回空字符串
  static Future<String> uploadBase64(String base64) async {
    if (base64.isEmpty) return '';
    try {
      final url = await AiImageUploadApi().request(RequestParams(
        showDefaultLoading: false,
        showErrorMsg: false,
        data: <String, String>{'image': base64},
      ));
      return url ?? '';
    } catch (_) {
      return '';
    }
  }

  @override
  String covertToModel(DartTypeModel data, RequestParams param) {
    final v = jsonFieldOf(data, 'data');
    return v is String ? v : '';
  }
}
