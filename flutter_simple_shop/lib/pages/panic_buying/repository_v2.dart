import 'package:dd_js_util/model/models.dart';
import 'package:loading_more_list_fast/loading_more_list_fast.dart';

import '../../api/new/part.dart';
import '../../freezed/anking_list_param.dart';
import '../../modals/dd/product.dart';

///第二版
///
///
class RankingListRepository extends LoadingModel<Product> {
  final AnkingListParam params;

  RankingListRepository(this.params);

  int _page = 1;
  bool _hasmore = true;

  @override
  Future<bool> loadData([bool isLoadMoreAction = false]) async {
    // 复用大淘客榜单接口(实时榜 rank=1 / 全天榜 rank=2,可按一级分类 cid 过滤)
    try {
      final r = await MyNewApiByTopGoods().request(RequestParams(
        showDefaultLoading: false,
        data: {
          'rankType': params.rank,
          if (params.cid.isNotEmpty) 'cid': params.cid,
          'pageId': '$_page',
          'pageSize': '20',
        },
      ));
      _hasmore = r.isNotEmpty;
      if (r.isNotEmpty) {
        addAll(r);
        _page++;
      }
      return !_hasmore;
    } catch (_) {
      return false;
    }
  }

  RequestParams requestParamsBuilder(RequestParams requestParams) {
    return requestParams.copyWith(showDefaultLoading: false);
  }

  @override
  bool get hasMore => _hasmore;
}
