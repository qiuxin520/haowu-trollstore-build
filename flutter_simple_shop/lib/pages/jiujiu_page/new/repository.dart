import 'package:dd_js_util/model/models.dart';
import 'package:loading_more_list_library_fast/loading_more_list_library_fast.dart';

import '../../../api/new/part.dart';

///9块9包邮商品列表仓库(对齐 ffquan page-goods-nine)
///[cid] 一级分类id(如 2推荐/9 3.9元区/16 9.9元区),[aid] 二级分类id(可选)
class JiujiuRepository extends LoadingMoreBase<NineGoods> {
  final int cid;
  final int? aid;

  JiujiuRepository({required this.cid, this.aid});

  int _page = 1;
  bool _hasMore = true;

  @override
  Future<bool> refresh([bool notifyStateChanged = false]) {
    _page = 1;
    _hasMore = true;
    return super.refresh(notifyStateChanged);
  }

  @override
  Future<bool> loadData([bool isLoadMoreAction = false]) async {
    if (_page == 1) clear();
    try {
      final params = <String, dynamic>{
        'cid': '$cid',
        'pageNo': '$_page',
        'pageSize': '20',
      };
      if (aid != null && aid! > 0) params['aid'] = '$aid';
      final result = await NineListApi().request(RequestParams(
          showDefaultLoading: false, data: params));
      if (result.list.isNotEmpty) {
        addAll(result.list);
        _page++;
        //源码判定: page > totalCount/pageSize 时停止
        _hasMore = result.totalCount <= 0 || _page <= ((result.totalCount + 19) ~/ 20);
        return true;
      }
      _hasMore = false;
      return false;
    } catch (_) {
      //异常也要给明确终态,避免无限转圈
      _hasMore = false;
      return false;
    }
  }

  @override
  bool get hasMore => _hasMore;
}
