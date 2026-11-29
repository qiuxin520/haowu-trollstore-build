part of "part.dart";

/// 跨平台聚合商品搜索(大淘客+好单库京东/拼多多/唯品会)
class AggregateSearchApi extends MyBaseApi<List<AiProductCard>> {
  AggregateSearchApi() : super('/api/search/aggregate');

  static Future<List<AiProductCard>> search(String keyword,
      {int pageSize = 20}) async {
    try {
      return await AggregateSearchApi().request(RequestParams(
        showDefaultLoading: false,
        showErrorMsg: false,
        data: <String, dynamic>{
          'keyword': keyword,
          'pageSize': pageSize,
        },
      ));
    } catch (e) {
      return const [];
    }
  }

  @override
  List<AiProductCard> covertToModel(DartTypeModel data, RequestParams param) {
    if (jsonFieldOf(data, 'data') case final List list) {
      return List.from(list.whereType<Map>().map(
          (e) => AiProductCard.fromJson(Map<String, dynamic>.from(e))));
    }
    return const [];
  }
}

/// 分页搜索结果:本页商品 + 是否还有下一页
class AggregatePageResult {
  final List<AiProductCard> list;
  final bool hasMore;

  const AggregatePageResult(this.list, this.hasMore);
}

/// 跨平台聚合搜索(分页 + 服务端排序)
class AggregateSearchPageApi extends MyBaseApi<AggregatePageResult> {
  AggregateSearchPageApi() : super('/api/search/aggregate-page');

  /// [sort]: popularity/sales/priceAsc/priceDesc
  /// [platforms]: 平台集合,空表示全部
  static Future<AggregatePageResult> search(
    String keyword, {
    required int page,
    int pageSize = 20,
    String sort = 'popularity',
    bool couponOnly = false,
    Set<String> platforms = const {},
    double? minPrice,
    double? maxPrice,
  }) async {
    try {
      return await AggregateSearchPageApi().request(RequestParams(
        showDefaultLoading: false,
        showErrorMsg: false,
        data: <String, dynamic>{
          'keyword': keyword,
          'page': page,
          'pageSize': pageSize,
          'sort': sort,
          'couponOnly': couponOnly,
          if (platforms.isNotEmpty) 'platforms': platforms.join(','),
          if (minPrice != null) 'minPrice': minPrice,
          if (maxPrice != null) 'maxPrice': maxPrice,
        },
      ));
    } catch (e) {
      return const AggregatePageResult(<AiProductCard>[], false);
    }
  }

  @override
  AggregatePageResult covertToModel(DartTypeModel data, RequestParams param) {
    final dynamic raw = jsonFieldOf(data, 'data');
    if (raw is Map) {
      final rawList = raw['list'];
      final list = (rawList is List ? rawList : const [])
          .whereType<Map>()
          .map((e) => AiProductCard.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      final hasMore = raw['hasMore'] == true;
      return AggregatePageResult(list, hasMore);
    }
    return const AggregatePageResult(<AiProductCard>[], false);
  }
}
