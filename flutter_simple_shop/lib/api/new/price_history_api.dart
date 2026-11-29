part of 'part.dart';

/// 单个价格快照点
class PricePoint {
  final double price;
  final int time;
  const PricePoint({required this.price, required this.time});

  factory PricePoint.fromJson(Map<String, dynamic> json) => PricePoint(
        price: (json['price'] as num?)?.toDouble() ?? 0,
        time: (json['time'] as num?)?.toInt() ?? 0,
      );
}

/// 商品价格历史走势
class PriceHistory {
  final String goodsId;
  final List<PricePoint> points;
  final double currentPrice;
  final double minPrice;
  final double maxPrice;
  final bool isLowest;
  final double dropFromMax;
  final int count;

  const PriceHistory({
    this.goodsId = '',
    this.points = const [],
    this.currentPrice = 0,
    this.minPrice = 0,
    this.maxPrice = 0,
    this.isLowest = false,
    this.dropFromMax = 0,
    this.count = 0,
  });

  bool get hasData => points.length >= 2;

  factory PriceHistory.fromJson(Map<String, dynamic> json) => PriceHistory(
        goodsId: (json['goodsId'] as String?) ?? '',
        points: (json['points'] as List?)
                ?.whereType<Map>()
                .map((e) => PricePoint.fromJson(Map<String, dynamic>.from(e)))
                .toList() ??
            const [],
        currentPrice: (json['currentPrice'] as num?)?.toDouble() ?? 0,
        minPrice: (json['minPrice'] as num?)?.toDouble() ?? 0,
        maxPrice: (json['maxPrice'] as num?)?.toDouble() ?? 0,
        isLowest: (json['isLowest'] as bool?) ?? false,
        dropFromMax: (json['dropFromMax'] as num?)?.toDouble() ?? 0,
        count: (json['count'] as num?)?.toInt() ?? 0,
      );
}

/// 商品价格历史接口(/api/price-history/{goodsId})
class PriceHistoryApi extends MyBaseApi<PriceHistory> {
  PriceHistoryApi(String goodsId)
      : super('/api/price-history/${Uri.encodeComponent(goodsId)}',
            httpMethod: HttpMethod.get);

  static const PriceHistory empty = PriceHistory();

  /// 查询走势;带 price>0 时打开详情页顺手落一条当前快照
  static Future<PriceHistory> query(
    String goodsId, {
    String platform = '',
    double price = 0,
    double originalPrice = 0,
    double couponPrice = 0,
    String title = '',
    int dtkId = 0,
  }) async {
    if (goodsId.isEmpty && dtkId <= 0) return empty;
    final query = Uri(queryParameters: <String, String>{
      'platform': platform,
      'price': '$price',
      'originalPrice': '$originalPrice',
      'couponPrice': '$couponPrice',
      'title': title,
      'dtkId': '$dtkId',
    }).query;
    try {
      return await PriceHistoryApi(goodsId.isNotEmpty ? goodsId : '$dtkId')
          .request(RequestParams(
        showDefaultLoading: false,
        showErrorMsg: false,
        urlParseFormat: (uri, _) => '$uri?$query',
      ));
    } catch (_) {
      return empty;
    }
  }

  @override
  PriceHistory covertToModel(DartTypeModel data, RequestParams param) {
    if (jsonFieldOf(data, 'data')
        case final Map<String, dynamic> map) {
      return PriceHistory.fromJson(map);
    }
    return empty;
  }
}
