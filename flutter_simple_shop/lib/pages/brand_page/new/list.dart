part of '../../index.dart';

class BrandRepository extends MyLoadingModel<BrandItem> {
  final String cid;

  BrandRepository(this.cid);

  int _page = 1;
  bool _hasMore = true;

  @override
  Future<bool> refresh([bool notifyStateChanged = false]) async {
    _page = 1;
    _hasMore = true;
    return super.refresh(notifyStateChanged);
  }

  @override
  Future<bool> loadData([bool isLoadMoreAction = false]) async {
    try {
      final list = await MyNewApiByBrandList('/tkapi/api/v1/dtk/apis/brand-list')
          .request(RequestParams(
              showDefaultLoading: false,
              data: <String, dynamic>{
                'cid': cid,
                'pageId': '$_page',
                'pageSize': '20'
              }));
      if (list.isNotEmpty) {
        addAll(list);
        _page++;
        _hasMore = list.length >= 20;
        return true;
      }
      _hasMore = false;
      return true;
    } catch (e) {
      //不再吞错:抛给 loading_more 框架,由 CustomLoadingMoreWidget 显示
      //全屏错误占位(首屏)或"服务繁忙"页脚(加载更多),并支持点击重试
      if (!isLoadMoreAction) _hasMore = false;
      rethrow;
    }
  }

  @override
  bool get hasMore => _hasMore;
}

class BrandListWidget extends StatefulWidget {
  final String cid;

  const BrandListWidget({super.key, required this.cid});

  @override
  State<BrandListWidget> createState() => _BrandListWidgetState();
}

class _BrandListWidgetState extends State<BrandListWidget> with AutomaticKeepAliveClientMixin {
  late final response = BrandRepository(widget.cid);

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return MyLoadingMoreList(MyListConfig<BrandItem>(
        padding: const EdgeInsets.all(12),
        itemBuilder: _itemBuilder,
        sourceList: response,
        indicatorBuilder: _indicatorBuilder,
        extendedListDelegate: SliverWaterfallFlowDelegateWithFixedCrossAxisCount(
          crossAxisCount: context.waterfallFlowCrossAxisCountWithBrand,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        )));
  }

  Widget _itemBuilder(BuildContext context, BrandItem item, int index) {
    return BrandItemCard(storeInfo: item);
  }

  Widget? _indicatorBuilder(BuildContext context, IndicatorStatusModel status) {
    return CustomLoadingMoreWidget(context, status, retry: () {
      response.refresh(true);
    }, emptyChild: const SizedBox());
  }

  @override
  bool get wantKeepAlive => true;
}
