import '../../widgets/app_refresh.dart';
import 'package:dd_js_util/model/models.dart';
import 'package:flutter/material.dart';
import 'package:loading_more_list_fast/loading_more_list_fast.dart';
import 'package:loading_more_list_library_fast/loading_more_list_library_fast.dart';

import '../../api/new/part.dart';
import '../../constant/index.dart';
import '../../modals/dd/product.dart';
import '../../widgets/index.dart';
import '../../widgets/loading/custom_loading_more_widget.dart';

///通用大淘客商品列表页(标题+任意dtk端点+附加参数)
///用于宫格入口:大额优惠券/爆款验货/捡漏清单/酷品等
class SimpleGoodsListPage extends StatefulWidget {
  final String title;
  final String apiPath;
  final Map<String, dynamic> params;

  const SimpleGoodsListPage(
      {super.key,
      required this.title,
      required this.apiPath,
      this.params = const {}});

  @override
  State<SimpleGoodsListPage> createState() => _SimpleGoodsListPageState();
}

class _SimpleGoodsListPageState extends State<SimpleGoodsListPage> {
  late final _repository = _SimpleGoodsRepository(widget.apiPath, widget.params);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: AppRefresh(
        onRefresh: () async {
          await _repository.refresh(true);
        },
        child: LoadingMoreCustomScrollView(
          slivers: [
            LoadingMoreSliverList(SliverListConfig<Product>(
                itemBuilder: (ctx, item, index) => WaterfallGoodsCard(item),
                sourceList: _repository,
                padding: const EdgeInsets.all(8),
                indicatorBuilder: (context, status) {
                  return CustomLoadingMoreWidgetWithSliver(
                    context,
                    status,
                    retry: () {
                      _repository.refresh(true);
                    },
                  );
                },
                extendedListDelegate:
                    SliverWaterfallFlowDelegateWithFixedCrossAxisCount(
                        crossAxisCount: context.waterfallFlowCrossAxisCount,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8))),
          ],
        ),
      ),
    );
  }
}

class _SimpleGoodsRepository extends LoadingMoreBase<Product> {
  final String apiPath;
  final Map<String, dynamic> params;

  _SimpleGoodsRepository(this.apiPath, this.params);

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
      final list = await MyNewApiBySimpleGoodsList(apiPath).request(
          RequestParams(
              showDefaultLoading: false,
              data: <String, dynamic>{
                ...params,
                'pageId': '$_page',
                'pageSize': '20'
              }));
      if (list.isNotEmpty) {
        addAll(list);
        _page++;
        _hasMore = list.length >= 20;
        return true;
      }
      //空数据也视为加载成功(显示"暂时没有数据"),而不是报错
      _hasMore = false;
      return true;
    } catch (e) {
      _hasMore = false;
      return isLoadMoreAction;
    }
  }

  @override
  bool get hasMore => _hasMore;
}
