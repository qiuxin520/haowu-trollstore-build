part of 'part.dart';

/// CMS 素材 CDN 地址(国内可访问的 jsDelivr Fastly 节点)。
/// 后端接口直连仅 0.1s,但本地->美国服务器跨境链路实测 4~7s;
/// 素材同步到 GitHub 仓库后走国内 CDN 边缘节点约 0.3s,首次进首页不再慢。
/// 同步脚本:tools/sync-cms-cdn.py
const kCmsBannersCdnUrl =
    'https://fastly.jsdelivr.net/gh/qiuxin520/haowu-anli@main/cms/banners.json';
const kCmsTilesCdnUrl =
    'https://fastly.jsdelivr.net/gh/qiuxin520/haowu-anli@main/cms/tiles.json';

/// CDN 兜底快照的本地缓存 TTL(10 分钟,与分类页缓存一致)。
/// 后端超时切到 CDN 时,缓存未过期直接读本地,不必每次切都重新拉网络。
const _kCdnCacheTtl = Duration(minutes: 10);
const _kCdnCacheKey = 'cms_cdn_cache_';

/// 从 CDN 拉一份原始 CMS JSON(完整后端响应),转成 DartTypeModel。
/// 带 10 分钟本地缓存:命中且未过期直接返回;过期重新拉;拉取失败降级用过期缓存。
/// 失败且无缓存返回 null,由调用方兜底。
Future<DartTypeModel?> _fetchCmsModelFromCdn(String url) async {
  // 按 URL 区分 banners/tiles 各存一份
  final key = '$_kCdnCacheKey${url.hashCode}';
  String? cachedRaw;
  int cachedTs = 0;
  try {
    final sp = await SharedPreferences.getInstance();
    cachedRaw = sp.getString(key);
    cachedTs = sp.getInt('${key}_ts') ?? 0;
    // 未过期:直接用缓存,不发网络
    if (cachedRaw != null && cachedRaw.isNotEmpty &&
        DateTime.now().millisecondsSinceEpoch - cachedTs < _kCdnCacheTtl.inMilliseconds) {
      final decoded = jsonDecode(cachedRaw);
      if (decoded is Map<String, dynamic>) return DartTypeModel.createFrom(decoded);
    }
  } catch (_) {}

  try {
    final dio = Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 6),
      receiveTimeout: const Duration(seconds: 6),
    ));
    final resp = await dio.get<String>(url,
        options: Options(responseType: ResponseType.plain));
    final data = resp.data;
    if (data == null || data.isEmpty) throw const FormatException('empty cdn data');
    final decoded = jsonDecode(data);
    if (decoded is! Map<String, dynamic>) throw const FormatException('bad cdn data');
    // 写入缓存(异步不阻塞返回)
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(key, data);
      await sp.setInt('${key}_ts', DateTime.now().millisecondsSinceEpoch);
    } catch (_) {}
    return DartTypeModel.createFrom(decoded);
  } catch (_) {
    // 拉取失败:降级用过期缓存(总比没有强)
    if (cachedRaw != null && cachedRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(cachedRaw);
        if (decoded is Map<String, dynamic>) return DartTypeModel.createFrom(decoded);
      } catch (_) {}
    }
    return null;
  }
}

///好单库CMS首页轮播(官方 banners 素材,来自 /api/hdk/cms-banners)
///服务端已解析真实跳转:openType=gather(原生选品页)/subject(原生专题页)/
///taobao(自家PID淘宝链接)/douyin(抖音zlink+口令)/url(京东直链)/web(兜底参考站)。
class MyHdkCmsBannersApi extends MyBaseApi<List<AppCarouselItem>> {
  MyHdkCmsBannersApi() : super('/api/hdk/cms-banners');

  /// 后端实时接口优先(与参考站 hdkcmsc88 同源,永远同步;实测热连接 0.14s 比 CDN 0.32s 还快);
  /// 后端失败才回退 CDN 静态快照。
  /// 2026-12-05 改:原 CDN 优先导致官方下架/更新 banner 后 App 仍显示旧图(如快手特惠购),
  /// 因为 jsDelivr @main 缓存顽固、purge 常被限流。后端与网站实时同源,不再滞后。
  Future<List<AppCarouselItem>> requestCdnFirst(
      [RequestParams options = const RequestParams()]) async {
    try {
      // 后端 2 秒内返回就用它(新数据、与网站同源);超时才回退 CDN 旧快照。
      // 实测后端热连接 0.14s < CDN 0.32s,只有首次 TCP 握手会到 4s,不值得为它卡住。
      final list = await request(options).timeout(
        const Duration(seconds: 2),
        onTimeout: () => <AppCarouselItem>[],
      );
      if (list.isNotEmpty) return list;
    } catch (_) {}
    final model = await _fetchCmsModelFromCdn(kCmsBannersCdnUrl);
    if (model != null) {
      final list = covertToModel(model, options);
      if (list.isNotEmpty) return list;
    }
    return [];
  }

  @override
  List<AppCarouselItem> covertToModel(DartTypeModel data, RequestParams param) {
    final raw = jsonFieldOf(data, 'data');
    if (raw is! List) return [];
    final out = <AppCarouselItem>[];
    var i = 0;
    for (final e in raw) {
      if (e is! Map) continue;
      final img = '${e['img'] ?? ''}';
      if (img.isEmpty) continue;
      out.add(_mapCmsItem(e, i));
      i++;
    }
    return out;
  }
}

/// CMS banner/tile 通用映射:openType → AppCarouselItem.clickType
AppCarouselItem _mapCmsItem(Map e, int i) {
  final openType = '${e['openType'] ?? ''}';
  final jumpUrl = '${e['jumpUrl'] ?? ''}';
  final cate = '${e['cate'] ?? ''}';
  final subjectId = '${e['subjectId'] ?? ''}';
  // location 语义随 clickType: taobao/url/douyin/web=跳转链接 gather=分类id subject=专题id
  String clickType;
  String location;
  switch (openType) {
    case 'gather' when cate.isNotEmpty:
      clickType = 'gather';
      location = cate;
      break;
    case 'subject' when subjectId.isNotEmpty:
      clickType = 'subject';
      location = subjectId;
      break;
    case 'taobao' when jumpUrl.isNotEmpty:
      clickType = 'taobao';
      location = jumpUrl;
      break;
    case 'url' when jumpUrl.isNotEmpty:
      // 京东会场直链:用 jd 避开大淘客轮播的 url(走转链)分支,直接外部打开
      clickType = 'jd';
      location = jumpUrl;
      break;
    case 'douyin' when jumpUrl.isNotEmpty:
      clickType = 'douyin';
      location = jumpUrl;
      break;
    default:
      // 解析失败兜底:APP 内 WebView 打开参考站专题页
      clickType = 'hdk';
      location = '${e['url'] ?? ''}';
      break;
  }
  return AppCarouselItem(
    id: (e['id'] as num?)?.toInt() ?? i,
    title: '${e['title'] ?? ''}',
    // APP 端直连官方 CDN(实测 0.07s,比代理快 5 倍);Web 端保留代理避免 CORS
    imgUrl: kIsWeb ? buildImgProxyUrl('${e['img'] ?? ''}') : '${e['img'] ?? ''}',
    clickType: clickType,
    location: location,
    deeplink: '${e['dyDeeplink'] ?? ''}',
    taoCode: '${e['taoCode'] ?? ''}',
  );
}

// ================= 福利清单·选品合集(APP原生页,好单库v2活动商品) =================

///选品合集分类(v2 activity_category:{id,name,type,module_type})
class GatherCategory {
  final String id;
  final String name;

  const GatherCategory({required this.id, required this.name});

  factory GatherCategory.fromJson(Map json) => GatherCategory(
        id: '${json['id'] ?? ''}',
        name: '${json['name'] ?? ''}',
      );
}

///选品合集商品(v2 activity_items字段)
class GatherItem {
  final String itemId;
  final String title;
  final String shortTitle;
  final String gameplay;
  final String price;
  final String endPrice;
  final num sale;
  final String pic;
  final String shopName;
  final String couponUrl;
  final String activityUrl;

  const GatherItem({
    required this.itemId,
    required this.title,
    required this.shortTitle,
    required this.gameplay,
    required this.price,
    required this.endPrice,
    required this.sale,
    required this.pic,
    required this.shopName,
    required this.couponUrl,
    required this.activityUrl,
  });

  factory GatherItem.fromJson(Map json) {
    final coupon = '${json['couponurl'] ?? ''}';
    final actUrl = '${json['activity_url'] ?? ''}';
    return GatherItem(
      itemId: '${json['itemid'] ?? ''}',
      title: '${json['itemtitle'] ?? ''}',
      shortTitle: '${json['itemshorttitle'] ?? ''}',
      gameplay: '${json['activity_gameplay'] ?? ''}',
      price: '${json['itemprice'] ?? ''}',
      endPrice: '${json['itemendprice'] ?? ''}',
      //上游字段类型不稳定(数字/字符串都可能),统一容错解析,强转会抛异常导致整页加载失败
      sale: num.tryParse('${json['itemsale'] ?? ''}') ?? 0,
      pic: '${json['itempic'] ?? ''}',
      shopName: '${json['shopname'] ?? ''}',
      couponUrl: coupon.startsWith('http') ? coupon : '',
      activityUrl: actUrl.startsWith('http') ? actUrl : '',
    );
  }
}

///选品合集商品列表结果(list + 下一页游标min_id)
class GatherItemsResult {
  final List<GatherItem> list;
  final int nextMinId;

  const GatherItemsResult({required this.list, required this.nextMinId});

  factory GatherItemsResult.fromJson(Map json) {
    final raw = json['data'];
    final list = raw is List
        ? raw
            .whereType<Map>()
            .map((e) => GatherItem.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <GatherItem>[];
    return GatherItemsResult(
      list: list,
      nextMinId: num.tryParse('${json['min_id'] ?? ''}')?.toInt() ?? 0,
    );
  }
}

///选品合集分类列表(服务端 /api/hdk/activity-category,data为上游原始JSON字符串)
class MyGatherCategoryApi extends MyBaseApi<List<GatherCategory>> {
  MyGatherCategoryApi() : super('/api/hdk/activity-category');

  @override
  List<GatherCategory> covertToModel(DartTypeModel data, RequestParams param) {
    var raw = jsonFieldOf(data, 'data');
    if (raw is String && raw.isNotEmpty) raw = jsonDecode(raw);
    final items = raw is Map ? raw['data'] : raw;
    if (items is List) {
      return items
          .whereType<Map>()
          .map((e) => GatherCategory.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    return [];
  }
}

///选品合集商品列表(服务端 /api/hdk/activity-items,data为上游原始JSON字符串)
class MyGatherItemsApi extends MyBaseApi<GatherItemsResult> {
  MyGatherItemsApi() : super('/api/hdk/activity-items');

  @override
  GatherItemsResult covertToModel(DartTypeModel data, RequestParams param) {
    var raw = jsonFieldOf(data, 'data');
    if (raw is String && raw.isNotEmpty) raw = jsonDecode(raw);
    if (raw is Map) {
      return GatherItemsResult.fromJson(Map<String, dynamic>.from(raw));
    }
    return const GatherItemsResult(list: [], nextMinId: 0);
  }
}

///专题会场商品列表(cmspro activity/hdkActivityItemList,page分页;
///商品字段与选品合集同构,复用 GatherItem。点击由 GatherItemCard 内置转链处理)
class MyHdkSubjectItemsApi extends MyBaseApi<GatherItemsResult> {
  MyHdkSubjectItemsApi() : super('/api/hdk/subject-items');

  @override
  GatherItemsResult covertToModel(DartTypeModel data, RequestParams param) {
    var raw = jsonFieldOf(data, 'data');
    if (raw is String && raw.isNotEmpty) raw = jsonDecode(raw);
    if (raw is Map) {
      final list = raw['list'];
      final items = list is List
          ? list
              .whereType<Map>()
              .map((e) => GatherItem.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : <GatherItem>[];
      //page分页无服务端游标,repository按条数决定是否继续
      return GatherItemsResult(list: items, nextMinId: items.length);
    }
    return const GatherItemsResult(list: [], nextMinId: 0);
  }
}

///好单库CMS首页通栏活动图(tile_long,与参考站hdkcmsc88首页"GO横幅"同源同图)
///服务端已解析真实跳转目标,映射逻辑与 banners 统一(_mapCmsItem)。
class MyHdkCmsTilesApi extends MyBaseApi<List<AppCarouselItem>> {
  MyHdkCmsTilesApi() : super('/api/hdk/cms-tiles');

  /// 后端实时接口优先(同 banners,2026-12-05 改),失败回退 CDN 快照。
  Future<List<AppCarouselItem>> requestCdnFirst(
      [RequestParams options = const RequestParams()]) async {
    try {
      // 同 banners:后端 2s 内返回优先(实时),超时回退 CDN 快照。
      final list = await request(options).timeout(
        const Duration(seconds: 2),
        onTimeout: () => <AppCarouselItem>[],
      );
      if (list.isNotEmpty) return list;
    } catch (_) {}
    final model = await _fetchCmsModelFromCdn(kCmsTilesCdnUrl);
    if (model != null) {
      final list = covertToModel(model, options);
      if (list.isNotEmpty) return list;
    }
    return [];
  }

  @override
  List<AppCarouselItem> covertToModel(DartTypeModel data, RequestParams param) {
    final raw = jsonFieldOf(data, 'data');
    if (raw is! List) return [];
    final out = <AppCarouselItem>[];
    var i = 0;
    for (final e in raw) {
      if (e is! Map) continue;
      final img = '${e['img'] ?? ''}';
      if (img.isEmpty) continue;
      out.add(_mapCmsItem(e, i));
      i++;
    }
    return out;
  }
}

// ================= 拼多多频道(APP原生宫格入口,参考站 inside-page pt=1) =================

///拼多多分类(cmspro duohaodan/index/category:{title,value})
class PddCategory {
  final String id;
  final String name;

  const PddCategory({required this.id, required this.name});

  factory PddCategory.fromJson(Map json) => PddCategory(
        id: '${json['value'] ?? ''}',
        name: '${json['title'] ?? ''}',
      );
}

///拼多多商品(cmspro duohaodan/pddItem/lists)
class PddItem {
  final String goodsId;
  final String goodsSign;
  final String title;
  final String shortTitle;
  final String pic;
  final String price;
  final String endPrice;
  final num sale;
  final String shopName;
  final String brandName;

  const PddItem({
    required this.goodsId,
    required this.goodsSign,
    required this.title,
    required this.shortTitle,
    required this.pic,
    required this.price,
    required this.endPrice,
    required this.sale,
    required this.shopName,
    required this.brandName,
  });

  ///真实商品页(拼多多数字goods_id可直接拼H5,未装App时浏览器打开)
  String get realLink => RegExp(r'^\d+$').hasMatch(goodsId)
      ? 'https://mobile.yangkeduo.com/goods.html?goods_id=$goodsId'
      : '';

  factory PddItem.fromJson(Map json) => PddItem(
        goodsId: '${json['goods_id'] ?? ''}',
        goodsSign: '${json['goods_sign'] ?? ''}',
        title: '${json['goodsname'] ?? ''}',
        shortTitle: '${json['goodsnameshort'] ?? ''}',
        pic: '${json['itempic'] ?? ''}',
        price: '${json['itemprice'] ?? ''}',
        endPrice: '${json['itemendprice'] ?? ''}',
        //第三方字段类型不稳定(数字/字符串都可能),一律 tryParse
        sale: num.tryParse('${json['itemsale'] ?? ''}') ?? 0,
        shopName: '${json['shopname'] ?? ''}',
        brandName: '${json['brand_name'] ?? ''}',
      );
}

///拼多多商品列表结果(list + 下一页游标min_id)
class PddItemsResult {
  final List<PddItem> list;
  final int nextMinId;

  const PddItemsResult({required this.list, required this.nextMinId});

  factory PddItemsResult.fromJson(Map json) {
    // pddItem/lists: data 为裸数组;pdd/getChoiceness(activity_tags活动筛选): data.lists
    final data = json['data'];
    final raw = data is Map ? data['lists'] : data;
    final list = raw is List
        ? raw.whereType<Map>().map((e) => PddItem.fromJson(e)).toList()
        : <PddItem>[];
    // getChoiceness 用 page 分页无 min_id;pddItem/lists 用 min_id 游标
    final nextMinId = data is Map
        ? 0
        : (num.tryParse('${json['min_id'] ?? ''}')?.toInt() ?? 0);
    return PddItemsResult(list: list, nextMinId: nextMinId);
  }
}

///拼多多分类列表(服务端 /api/hdk/pdd-category,data为上游原始JSON字符串)
class MyPddCategoryApi extends MyBaseApi<List<PddCategory>> {
  MyPddCategoryApi() : super('/api/hdk/pdd-category');

  @override
  List<PddCategory> covertToModel(DartTypeModel data, RequestParams param) {
    var raw = jsonFieldOf(data, 'data');
    if (raw is String && raw.isNotEmpty) raw = jsonDecode(raw);
    final inner = raw is Map ? raw['data'] : null;
    final items = inner is Map ? inner['category'] : null;
    if (items is List) {
      return items
          .whereType<Map>()
          .map((e) => PddCategory.fromJson(e))
          .toList();
    }
    return [];
  }
}

///拼多多商品列表(服务端 /api/hdk/pdd-items,min_id分页)
class MyPddItemsApi extends MyBaseApi<PddItemsResult> {
  MyPddItemsApi() : super('/api/hdk/pdd-items');

  @override
  PddItemsResult covertToModel(DartTypeModel data, RequestParams param) {
    var raw = jsonFieldOf(data, 'data');
    if (raw is String && raw.isNotEmpty) raw = jsonDecode(raw);
    if (raw is Map) return PddItemsResult.fromJson(raw);
    return const PddItemsResult(list: [], nextMinId: 0);
  }
}

/// ==== 京东频道(参考站 inside-page pt=2,服务端 /api/hdk/jd-*) ====

///京东分类(value=elite_id,精选=110)
class JdCategory {
  final String id;
  final String name;

  const JdCategory({required this.id, required this.name});

  factory JdCategory.fromJson(Map json) => JdCategory(
        id: '${json['value'] ?? ''}',
        name: '${json['title'] ?? ''}',
      );
}

///京东商品(cmspro duohaodan/jd/getChoiceness)
class JdItem {
  final String skuId; //加密skuid(转链material_id)
  final String title;
  final String shortTitle;
  final String pic;
  final String price;
  final String endPrice;
  final num sale;
  final String shopName;
  final String couponUrl;
  final num couponMoney;
  final num quota;

  const JdItem({
    required this.skuId,
    required this.title,
    required this.shortTitle,
    required this.pic,
    required this.price,
    required this.endPrice,
    required this.sale,
    required this.shopName,
    required this.couponUrl,
    required this.couponMoney,
    required this.quota,
  });

  ///转链用的真实商品页链接(域名让服务端识别为京东,实际material_id用skuId)
  String get jdLink => 'https://item.jd.com/$skuId.html';

  factory JdItem.fromJson(Map json) => JdItem(
        skuId: '${json['skuid'] ?? ''}',
        title: '${json['goodsname'] ?? ''}',
        shortTitle: '${json['goodsnameshort'] ?? ''}',
        pic: '${json['itempic'] ?? ''}',
        price: '${json['itemprice'] ?? ''}',
        endPrice: '${json['itemendprice'] ?? ''}',
        sale: num.tryParse('${json['itemsale'] ?? ''}') ?? 0,
        shopName: '${json['shopname'] ?? ''}',
        couponUrl: '${json['couponurl'] ?? ''}',
        couponMoney: num.tryParse('${json['couponmoney'] ?? ''}') ?? 0,
        quota: num.tryParse('${json['quota'] ?? ''}') ?? 0,
      );
}

///京东商品列表结果(list + total总数)
class JdItemsResult {
  final List<JdItem> list;
  final int totalCount;

  const JdItemsResult({required this.list, required this.totalCount});

  factory JdItemsResult.fromJson(Map json) {
    final raw = json['data'];
    final list = raw is Map && raw['lists'] is List
        ? (raw['lists'] as List)
            .whereType<Map>()
            .map((e) => JdItem.fromJson(e))
            .toList()
        : <JdItem>[];
    return JdItemsResult(
      list: list,
      totalCount: raw is Map
          ? (num.tryParse('${raw['total_count'] ?? ''}')?.toInt() ?? 0)
          : 0,
    );
  }
}

///京东分类列表(服务端 /api/hdk/jd-category)
class MyJdCategoryApi extends MyBaseApi<List<JdCategory>> {
  MyJdCategoryApi() : super('/api/hdk/jd-category');

  @override
  List<JdCategory> covertToModel(DartTypeModel data, RequestParams param) {
    var raw = jsonFieldOf(data, 'data');
    if (raw is String && raw.isNotEmpty) raw = jsonDecode(raw);
    final inner = raw is Map ? raw['data'] : null;
    final items = inner is Map ? inner['category'] : null;
    if (items is List) {
      return items
          .whereType<Map>()
          .map((e) => JdCategory.fromJson(e))
          .toList();
    }
    return [];
  }
}

///京东商品列表(服务端 /api/hdk/jd-items,page分页)
class MyJdItemsApi extends MyBaseApi<JdItemsResult> {
  MyJdItemsApi() : super('/api/hdk/jd-items');

  @override
  JdItemsResult covertToModel(DartTypeModel data, RequestParams param) {
    var raw = jsonFieldOf(data, 'data');
    if (raw is String && raw.isNotEmpty) raw = jsonDecode(raw);
    if (raw is Map) return JdItemsResult.fromJson(raw);
    return const JdItemsResult(list: [], totalCount: 0);
  }
}

///拼多多频道banner(服务端 /api/hdk/pdd-banners,含万人团等轮播图)
class PddBanner {
  final int id;
  final String img;
  final String title;
  final String link;

  const PddBanner(
      {required this.id,
      required this.img,
      required this.title,
      required this.link});

  factory PddBanner.fromJson(Map json) => PddBanner(
        id: num.tryParse('${json['id'] ?? ''}')?.toInt() ?? 0,
        img: '${json['img'] ?? ''}',
        title: '${json['title'] ?? ''}',
        link: '${json['link'] ?? ''}',
      );

  ///参考站banner图用本地打包图(远程CDN在Web端常加载失败),按id映射
  String get localAsset => switch (id) {
        64 => 'assets/images/channel/banner-wrt.png', //万人团
        65 => 'assets/images/channel/banner-rxbk.png', //热销爆款
        63 => 'assets/images/channel/banner-rxhz.png', //热销合集
        _ => img,
      };
}

class MyPddBannersApi extends MyBaseApi<List<PddBanner>> {
  MyPddBannersApi() : super('/api/hdk/pdd-banners');

  @override
  List<PddBanner> covertToModel(DartTypeModel data, RequestParams param) {
    var raw = jsonFieldOf(data, 'data');
    if (raw is String && raw.isNotEmpty) raw = jsonDecode(raw);
    final inner = raw is Map ? raw['data'] : null;
    final banners = inner is Map ? inner['banners'] : null;
    if (banners is List) {
      return banners
          .whereType<Map>()
          .map((e) => PddBanner.fromJson(e))
          .where((b) => b.img.isNotEmpty)
          .toList();
    }
    return [];
  }
}

///大淘客热门活动(首页轮播图数据源)
class DtkActivity {
  final int activityId;
  final String activityName;
  final String goodsLabel;
  final int goodsCount;

  const DtkActivity({
    required this.activityId,
    required this.activityName,
    required this.goodsLabel,
    required this.goodsCount,
  });

  factory DtkActivity.fromJson(Map<String, dynamic> json) => DtkActivity(
        activityId: (json['activityId'] as num?)?.toInt() ?? 0,
        activityName: (json['activityName'] as String?) ?? '',
        goodsLabel: (json['goodsLabel'] as String?) ?? '',
        goodsCount: (json['goodsCount'] as num?)?.toInt() ?? 0,
      );
}

///大淘客热门活动列表
///服务端返回的 data 是 JSON 字符串,需要二次解码
class MyNewApiByDtkActivityList extends MyBaseApi<List<DtkActivity>> {
  MyNewApiByDtkActivityList() : super('/tkapi/api/v1/dtk/apis/activity');

  @override
  List<DtkActivity> covertToModel(DartTypeModel data, RequestParams param) {
    var raw = jsonFieldOf(data, 'data');
    if (raw is String && raw.isNotEmpty) {
      raw = jsonDecode(raw);
    }
    if (raw is List) {
      return List<DtkActivity>.from(
          raw.map((e) => DtkActivity.fromJson(Map<String, dynamic>.from(e))));
    }
    return [];
  }
}

///CMS首页轮播广告(对接大淘客cms-v2/ads,与参考站xszaa等hdkcms站首页轮播同源)
///服务端返回的 data 是上游原文 JSON 字符串:{code,msg,data:{w_banners:[{title,img,url}]}}
class MyNewApiByCmsAds extends MyBaseApi<List<AppCarouselItem>> {
  MyNewApiByCmsAds() : super('/tkapi/api/v1/dtk/apis/cms-ads');

  @override
  List<AppCarouselItem> covertToModel(DartTypeModel data, RequestParams param) {
    var raw = jsonFieldOf(data, 'data');
    if (raw is String && raw.isNotEmpty) {
      raw = jsonDecode(raw);
    }
    dynamic banners;
    if (raw is Map) {
      final inner = raw['data'];
      if (inner is Map) banners = inner['w_banners'];
    }
    if (banners is List) {
      final out = <AppCarouselItem>[];
      var i = 0;
      for (final e in banners) {
        if (e is! Map) continue;
        final img = '${e['img'] ?? ''}';
        if (img.isEmpty) continue;
        final url = '${e['url'] ?? ''}';
        final isUrl = url.startsWith('http');
        out.add(AppCarouselItem(
          id: i++,
          title: '${e['title'] ?? ''}',
          imgUrl: img,
          clickType: isUrl ? 'url' : 'none',
          location: isUrl ? url : '',
        ));
      }
      return out;
    }
    return [];
  }
}

///CMS轮播图链接解析转链结果
///converted=true: url已绑定自己PID,直接打开;false: 会场页无法转链,用landing落地页
class CmsAdConvertResult {
  final bool converted;
  final String url;
  final String landing;
  final String title;
  final String itemId;

  const CmsAdConvertResult({
    required this.converted,
    required this.url,
    required this.landing,
    required this.title,
    required this.itemId,
  });

  factory CmsAdConvertResult.fromJson(Map<String, dynamic> j) {
    final via = '${j['via'] ?? ''}';
    return CmsAdConvertResult(
      converted: via == 'hdk',
      url: '${j['url'] ?? ''}',
      landing: '${j['landing'] ?? ''}',
      title: '${j['title'] ?? ''}',
      itemId: '${j['itemId'] ?? ''}',
    );
  }
}

///CMS轮播图链接解析转链(服务端解析淘宝联盟短链→落地页→商品id→好单库转链绑定自己PID)
class MyNewApiByCmsAdConvert extends MyBaseApi<CmsAdConvertResult> {
  MyNewApiByCmsAdConvert() : super('/tkapi/api/v1/dtk/apis/cms-ad-convert');

  @override
  CmsAdConvertResult covertToModel(DartTypeModel data, RequestParams param) {
    if (jsonFieldOf(data, 'data')
        case final Map<String, dynamic> json) {
      return CmsAdConvertResult.fromJson(json);
    }
    return const CmsAdConvertResult(
        converted: false, url: '', landing: '', title: '', itemId: '');
  }
}

///大淘客活动商品列表
///服务端返回的 data 是 JSON 字符串,二次解码后为 {list, totalNum, pageId}
class MyNewApiByDtkActivityGoods extends MyBaseApi<List<Product>> {
  MyNewApiByDtkActivityGoods()
      : super('/tkapi/api/v1/dtk/apis/activity-goods');

  @override
  List<Product> covertToModel(DartTypeModel data, RequestParams param) {
    var raw = jsonFieldOf(data, 'data');
    if (raw is String && raw.isNotEmpty) {
      raw = jsonDecode(raw);
    }
    if (raw case final Map<String, dynamic> map) {
      final list = map['list'];
      if (list is List && list.isNotEmpty) {
        return List<Product>.from(list.map(Product.fromJson));
      }
    }
    return [];
  }
}

class NewApiByCarousel extends MyBaseApi<ZheCarouselResult> {
  NewApiByCarousel() : super('/api/zhe/carousel-list');

  @override
  ZheCarouselResult covertToModel(DartTypeModel data, RequestParams param) {
    if (jsonFieldOf(data, 'data')
        case final Map<String, dynamic> json) {
      return ZheCarouselResult.fromJson(json);
    }
    return const ZheCarouselResult();
  }
}

///折淘客轮播图产品列表
class NewApiByCarouselProductsApi extends MyFullApi<List<ZheProduct>> {
  NewApiByCarouselProductsApi();

  static NewApiByCarouselProductsApi get instance =>
      getIt.get<NewApiByCarouselProductsApi>();

  @override
  List<ZheProduct> covertToModel(DartTypeModel data, RequestParams param) {
    debugPrint("data type : $data");
    if (jsonFieldOf(data, 'content')
        case final List list when list.isNotEmpty) {
      debugPrint('返回数量:${list.length}');
      return List<ZheProduct>.from(list.map(ZheProduct.fromJson));
    }
    w('产品为空');
    return [];
  }
}
