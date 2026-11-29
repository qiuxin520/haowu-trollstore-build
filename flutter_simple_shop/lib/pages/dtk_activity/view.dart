import '../../widgets/app_refresh.dart';
import 'package:dd_js_util/model/models.dart';
import 'package:flutter/material.dart';
import 'package:loading_more_list_fast/loading_more_list_fast.dart';
import 'package:loading_more_list_library_fast/loading_more_list_library_fast.dart';

import '../../../api/new/part.dart';
import '../../../constant/index.dart';
import '../../../modals/dd/product.dart';
import '../../../widgets/index.dart';
import '../../../widgets/loading/custom_loading_more_widget.dart';

///大淘客活动商品列表页(首页轮播图点击进入)
class DtkActivityGoodsPage extends StatefulWidget {
  final int activityId;
  final String name;

  const DtkActivityGoodsPage(
      {super.key, required this.activityId, required this.name});

  @override
  State<DtkActivityGoodsPage> createState() => _DtkActivityGoodsPageState();
}

class _DtkActivityGoodsPageState extends State<DtkActivityGoodsPage> {
  late final _repository =
      _DtkActivityGoodsRepository(widget.activityId);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.name)),
      body: AppRefresh(
        onRefresh: () async {
          await _repository.refresh(true);
        },
        child: LoadingMoreCustomScrollView(
          slivers: [
            LoadingMoreSliverList(SliverListConfig<Product>(
                itemBuilder: (ctx, item, index) {
                  return WaterfallGoodsCard(item);
                },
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

class _DtkActivityGoodsRepository extends LoadingMoreBase<Product> {
  final int activityId;

  _DtkActivityGoodsRepository(this.activityId);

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
    final list = await MyNewApiByDtkActivityGoods().request(RequestParams(
        showDefaultLoading: false,
        data: {
          "activityId": "$activityId",
          "pageId": "$_page",
          "pageSize": "20"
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
  }

  @override
  bool get hasMore => _hasMore;
}
