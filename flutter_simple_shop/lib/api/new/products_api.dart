part of 'part.dart';

///大淘客猜你喜欢:按当前商品 id 返回相似商品,用于详情页「为你推荐」。
///实测比 detail-all 自带的 similarList 更相关(如牙膏详情返回参半/冷酸灵/舒适达)。
class MyNewApiBySimilarProducts extends MyBaseApi<List<Product>> {
  MyNewApiBySimilarProducts() : super('/tkapi/api/v1/dtk/apis/similar');

  @override
  List<Product> covertToModel(DartTypeModel data, RequestParams param) {
    final list = dataListOf(data);
    if (list != null && list.isNotEmpty) {
      return List<Product>.from(list.map(Product.fromJson));
    }
    return [];
  }
}

class MyNewApiByProducts extends MyBaseApi<List<Product>> {
  MyNewApiByProducts() : super('/tkapi/api/v1/dtk/apis/goods');

  @override
  List<Product> covertToModel(DartTypeModel data, RequestParams param) {
    final list = dataListOf(data);
    if (list != null && list.isNotEmpty) {
      return List<Product>.from(list.map(Product.fromJson));
    }
    return [];
  }
}

class MyNewApiByNineNine extends MyBaseApi<List<Product>> {
  MyNewApiByNineNine() : super('/tkapi/api/v1/dtk/apis/nine-nine-goods');

  @override
  List<Product> covertToModel(DartTypeModel data, RequestParams param) {
    final list = dataListOf(data);
    if (list != null && list.isNotEmpty) {
      return List<Product>.from(list.map(Product.fromJson));
    }
    return [];
  }
}

///大淘客各大榜单(实时榜/全天销量榜/热推榜/复购榜)
///服务端返回的 data 直接是商品数组
class MyNewApiByTopGoods extends MyBaseApi<List<Product>> {
  MyNewApiByTopGoods() : super('/tkapi/api/v1/dtk/apis/top');

  @override
  List<Product> covertToModel(DartTypeModel data, RequestParams param) {
    if ((jsonFieldOf(data, 'data'))
        case final List list) {
      return List<Product>.from(list.map(Product.fromJson));
    }
    return [];
  }
}

///咚咚抢场次(展示字段全部预计算,页面构建零解析逻辑,避免release端渲染报错)
class MyDdqRound {
  final String ddqTime;
  final int status; // 0-已开抢 1-疯抢中 2-即将开始

  ///展示用: HH:mm + 状态文案(解析失败时给出兜底值)
  final String timeText;
  final String statusText;

  const MyDdqRound({
    required this.ddqTime,
    required this.status,
    this.timeText = '',
    this.statusText = '',
  });

  static String _statusTextOf(int s) {
    switch (s) {
      case 1:
        return '疯抢中';
      case 2:
        return '即将开始';
      default:
        return '已开抢';
    }
  }

  static String _timeTextOf(String raw) {
    try {
      final m = RegExp(r'(\d{1,2}):(\d{2}):\d{2}').firstMatch(raw);
      final hh = (m?.group(1) ?? '0').padLeft(2, '0');
      final mm = m?.group(2) ?? '00';
      return '$hh:$mm';
    } catch (_) {
      return '';
    }
  }

  factory MyDdqRound.fromJson(dynamic json) {
    final time = json is Map ? (json['ddqTime']?.toString() ?? '') : '';
    final status = json is Map
        ? (int.tryParse('${json['status'] ?? 0}') ?? 0)
        : 0;
    return MyDdqRound(
      ddqTime: time,
      status: status,
      timeText: _timeTextOf(time),
      statusText: _statusTextOf(status),
    );
  }

  ///本地缓存序列化:timeText/statusText 由 ddqTime/status 派生,无需存
  Map<String, dynamic> toJson() => {
        'ddqTime': ddqTime,
        'status': status,
      };
}

///咚咚抢(整点限时抢购)数据
class MyDdqData {
  final String ddqTime;
  final int status;
  final List<Product> goodsList;
  final List<MyDdqRound> roundsList;

  const MyDdqData({
    required this.ddqTime,
    required this.status,
    required this.goodsList,
    required this.roundsList,
  });

  static const empty = MyDdqData(
      ddqTime: '', status: 0, goodsList: [], roundsList: []);

  Map<String, dynamic> toJson() => {
        'ddqTime': ddqTime,
        'status': status,
        'goodsList': goodsList.map((e) => e.toJson()).toList(),
        'roundsList': roundsList.map((e) => e.toJson()).toList(),
      };

  factory MyDdqData.fromJson(Map<String, dynamic> json) => MyDdqData(
        ddqTime: json['ddqTime']?.toString() ?? '',
        status: int.tryParse('${json['status'] ?? 0}') ?? 0,
        goodsList: (json['goodsList'] as List? ?? const [])
            .map((e) => Product.fromJson(e as Map<String, dynamic>))
            .toList(),
        roundsList: (json['roundsList'] as List? ?? const [])
            .map(MyDdqRound.fromJson)
            .toList(),
      );
}

///大淘客咚咚抢(整点限时抢购)
class MyNewApiByDdqGoods extends MyBaseApi<MyDdqData> {
  MyNewApiByDdqGoods() : super('/tkapi/api/v1/dtk/apis/ddq');

  @override
  MyDdqData covertToModel(DartTypeModel data, RequestParams param) {
    final json = jsonFieldOf(data, 'data');
    if (json is! Map<String, dynamic>) return MyDdqData.empty;
    return MyDdqData(
      ddqTime: json['ddqTime']?.toString() ?? '',
      status: int.tryParse('${json['status'] ?? 0}') ?? 0,
      goodsList: List<Product>.from((json['goodsList'] ?? const [])
          .map(Product.fromJson)),
      roundsList: List<MyDdqRound>.from(
          (json['roundsList'] ?? const []).map(MyDdqRound.fromJson)),
    );
  }
}

// ==================== 9块9包邮(ffquan源码1:1还原) ====================

///后端 Result<String> 的 data 是 JSON 字符串,这里兼容字符串/Map两种形态
Map<String, dynamic>? _ninePayload(dynamic data) {
  final raw = jsonFieldOf(data, 'data');
  if (raw is Map<String, dynamic>) return raw;
  if (raw is String) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
  }
  return null;
}

List<dynamic> _ninePayloadList(dynamic data) {
  final raw = jsonFieldOf(data, 'data');
  if (raw is List) return raw;
  if (raw is String) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) return decoded;
    } catch (_) {}
  }
  return const [];
}

///9.9包邮二级分类
class NineSubCategory {
  final int id;
  final String title;
  const NineSubCategory({required this.id, required this.title});
  factory NineSubCategory.fromJson(dynamic j) => NineSubCategory(
        id: int.tryParse('${j is Map ? (j['id'] ?? 0) : 0}') ?? 0,
        title: j is Map ? '${j['title'] ?? ''}' : '',
      );
  Map<String, dynamic> toJson() => {'id': id, 'title': title};
}

///9.9包邮一级分类(含二级导航)
class NineCategory {
  final int id;
  final String title;
  final List<NineSubCategory> subList;
  const NineCategory(
      {required this.id, required this.title, required this.subList});
  factory NineCategory.fromJson(dynamic j) => NineCategory(
        id: int.tryParse('${j is Map ? (j['id'] ?? 0) : 0}') ?? 0,
        title: j is Map ? '${j['title'] ?? ''}' : '',
        subList: j is Map
            ? List<NineSubCategory>.from((j['navList'] ?? const [])
                .map(NineSubCategory.fromJson))
            : const [],
      );
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'navList': subList.map((e) => e.toJson()).toList(),
      };
}

///9.9包邮商品(对齐源码字段: jiage/yuanjia/quanJine/xiaoliang/comment)
class NineGoods {
  final String goodsid;
  final String title;
  final String dtitle;
  final String pic;
  final double price;
  final double originPrice;
  final double coupon;
  final int sales;
  final int comment;
  final String special;
  final String labelOne;
  final int shopType;

  const NineGoods({
    required this.goodsid,
    required this.title,
    required this.dtitle,
    required this.pic,
    required this.price,
    required this.originPrice,
    required this.coupon,
    required this.sales,
    required this.comment,
    required this.special,
    required this.labelOne,
    required this.shopType,
  });

  static double _d(dynamic v) => double.tryParse('${v ?? 0}') ?? 0.0;
  static int _i(dynamic v) => int.tryParse('${v ?? 0}') ?? 0;

  factory NineGoods.fromJson(dynamic j) {
    final m = j is Map<String, dynamic> ? j : <String, dynamic>{};
    return NineGoods(
      goodsid: '${m['goodsid'] ?? m['id'] ?? ''}',
      title: '${m['title'] ?? ''}',
      dtitle: '${m['dtitle'] ?? ''}',
      pic: '${m['pic'] ?? ''}',
      price: _d(m['jiage']),
      originPrice: _d(m['yuanjia']),
      coupon: _d(m['quanJine']),
      sales: _i(m['xiaoliang']),
      comment: _i(m['comment']),
      special: '${m['special'] ?? ''}',
      labelOne: '${m['labelOne'] ?? ''}',
      shopType: _i(m['istmall']),
    );
  }

  ///券后价(源码 accSub 用原价-券额,但 jiage 已是券后价,优先用 jiage)
  double get finalPrice => price > 0 ? price : (originPrice - coupon);

  ///本地首屏缓存序列化(与 fromJson 对应)
  Map<String, dynamic> toJson() => {
        'goodsid': goodsid,
        'title': title,
        'dtitle': dtitle,
        'pic': pic,
        'jiage': price,
        'yuanjia': originPrice,
        'quanJine': coupon,
        'xiaoliang': sales,
        'comment': comment,
        'special': special,
        'labelOne': labelOne,
        'istmall': shopType,
      };

  ///转成 APP 详情模型:点击商品卡用 DetailExtra 秒进详情页(列表数据直接渲染,
  ///goodsId 保留,详情页后台再补券链/店铺/推荐)
  Product toProduct() {
    final t = dtitle.isNotEmpty ? dtitle : title;
    return Product(
      goodsId: goodsid,
      title: title,
      dtitle: t,
      //详情页轮播读 imgs 而非 mainPic,三处都要写,否则主图区空白
      mainPic: pic,
      imgs: pic,
      detailPics: pic,
      actualPrice: finalPrice,
      originalPrice: originPrice,
      couponPrice: coupon,
      shopType: shopType,
      monthSales: sales,
      dailySales: sales,
    );
  }
}

///9.9包邮疯抢榜数据
class NineTopData {
  final int robbingNum;
  final List<NineGoods> goodsList;
  const NineTopData({required this.robbingNum, required this.goodsList});
  static const empty = NineTopData(robbingNum: 0, goodsList: []);

  factory NineTopData.fromJson(dynamic data) {
    final m = _ninePayload(data) ?? <String, dynamic>{};
    return NineTopData(
      robbingNum: int.tryParse('${m['robbingNum'] ?? 0}') ?? 0,
      goodsList: List<NineGoods>.from((m['goodsList'] ?? const [])
          .map(NineGoods.fromJson)),
    );
  }
}

///9.9包邮商品列表结果
class NineListData {
  final List<NineGoods> list;
  final int totalCount;
  const NineListData({required this.list, required this.totalCount});
  static const empty = NineListData(list: [], totalCount: 0);

  factory NineListData.fromJson(dynamic data) {
    final outer = _ninePayload(data) ?? <String, dynamic>{};
    //data 结构为 {"data":{"lists":[],"totalCount":n},"sys":{...}} 或直接 {"lists":[]}
    final inner = (outer['data'] is Map<String, dynamic>)
        ? outer['data'] as Map<String, dynamic>
        : outer;
    return NineListData(
      list: List<NineGoods>.from((inner['lists'] ?? const [])
          .map(NineGoods.fromJson)),
      totalCount: int.tryParse('${inner['totalCount'] ?? 0}') ?? 0,
    );
  }
}

///9.9包邮接口集合(代理 ffquan page-goods-nine-*)
class NineCateApi extends MyBaseApi<List<NineCategory>> {
  NineCateApi() : super('/tkapi/api/v1/dtk/apis/nine-nine-cate');
  @override
  List<NineCategory> covertToModel(DartTypeModel data, RequestParams param) =>
      List<NineCategory>.from(
          _ninePayloadList(data).map(NineCategory.fromJson));
}

class NineTopApi extends MyBaseApi<NineTopData> {
  NineTopApi() : super('/tkapi/api/v1/dtk/apis/nine-nine-top');
  @override
  NineTopData covertToModel(DartTypeModel data, RequestParams param) =>
      NineTopData.fromJson(data);
}

class NineListApi extends MyBaseApi<NineListData> {
  NineListApi() : super('/tkapi/api/v1/dtk/apis/nine-nine-list');
  @override
  NineListData covertToModel(DartTypeModel data, RequestParams param) =>
      NineListData.fromJson(data);
}
