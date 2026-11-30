part of '../index.dart';

/// 搜索结果排序方式(服务端排序:切换时从第1页重新请求)
enum SearchSortType {
  /// 人气:大淘客原样置顶 + 其他源追加
  popularity,

  /// 热销:月销量降序
  sales,

  /// 价格升序
  priceAsc,

  /// 价格降序
  priceDesc,
}

/// 搜索结果数据源:服务端分页 + 服务端排序。
/// 上拉时 page 递增请求下一页;切换排序/筛选时从第 1 页重新请求。
class SearchRepository extends MyLoadingModel<ProductModel> {
  final String searchKeyWorlds;

  static const int _pageSize = 20;

  /// 当前页码(从1开始)
  int _page = 1;

  /// 服务端是否还有下一页
  bool _serverHasMore = true;

  /// 首次请求是否已完成(完成前 hasMore 必须为 true,否则首次加载会被框架跳过)
  bool _fetched = false;

  // ---- 当前排序/筛选条件 ----
  SearchSortType sortType = SearchSortType.popularity;
  bool couponOnly = false;
  Set<String> platformFilter = <String>{};
  double? minPrice;
  double? maxPrice;

  bool get hasActiveFilter =>
      platformFilter.isNotEmpty || minPrice != null || maxPrice != null;

  SearchRepository(this.searchKeyWorlds);

  String get _sortParam => switch (sortType) {
        SearchSortType.popularity => 'popularity',
        SearchSortType.sales => 'sales',
        SearchSortType.priceAsc => 'priceAsc',
        SearchSortType.priceDesc => 'priceDesc',
      };

  @override
  Future<bool> loadData([bool isLoadMoreAction = false]) async {
    // 首次加载/下拉刷新(refresh(false) 也会走到这里)从第1页开始;
    // 上拉加载则 page+1。用请求动作区分:loadMore 前由框架调用,这里按 _fetched 状态判断。
    final bool loadNext = isLoadMoreAction && _fetched;
    if (loadNext) {
      _page++;
    } else {
      _page = 1;
    }

    final result = await AggregateSearchPageApi.search(
      searchKeyWorlds,
      page: _page,
      pageSize: _pageSize,
      sort: _sortParam,
      couponOnly: couponOnly,
      platforms: platformFilter,
      minPrice: minPrice,
      maxPrice: maxPrice,
    );

    if (!loadNext) {
      // 新一批(刷新/排序变更):清空旧数据
      clear();
    }
    //同款去重:一模一样的商品(主图O1CN或标题相同)常带不同券,只保留券额最大的那条,
    //避免「同一个商品券30/券60都列出来、价格看着差很多」。
    final products = result.list.map((c) => c.toProduct()).toList();
    final deduped = <ProductModel>[];
    final indexByKey = <String, int>{};
    for (final p in products) {
      final pic = RegExp(r'(O1CN[0-9A-Za-z]+)').firstMatch(p.mainPic)?.group(1);
      final title = (p.dtitle.isNotEmpty ? p.dtitle : p.title)
          .replaceAll(RegExp(r'\s'), '');
      final key = pic ?? title;
      final idx = indexByKey[key];
      if (idx == null) {
        indexByKey[key] = deduped.length;
        deduped.add(p);
      } else if (p.couponPrice > deduped[idx].couponPrice) {
        //同款但券更大:替换保留这条
        deduped[idx] = p;
      }
    }
    for (final p in deduped) {
      add(p);
    }
    _serverHasMore = result.hasMore;
    _fetched = true;
    return result.list.isNotEmpty;
  }

  /// 排序/筛选变更后调用:重置页码并从第1页重新请求。
  /// 框架 refresh(true) 会先 clear() 再 loadData(false),正好符合"从头加载"。
  Future<void> reloadFromStart() async {
    _page = 1;
    _serverHasMore = true;
    await refresh(true);
  }

  @override
  bool get hasMore => !_fetched || _serverHasMore;
}
