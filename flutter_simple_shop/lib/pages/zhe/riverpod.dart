// Flutter imports:
// Package imports:
import 'package:dd_js_util/model/models.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../api/new/part.dart';
import '../../modals/dd/product.dart';

final zheRiverpod = ChangeNotifierProvider(ZheState.new);

///折上折分类(与参考站/rebate 的 page-super-discount-cate 一致)
const kZheCates = <(String, String)>[
  ('6', '美食'),
  ('3', '美妆'),
  ('4', '居家日用'),
  ('9', '男装'),
  ('5', '鞋品'),
  ('2', '母婴'),
  ('10', '内衣'),
  ('13', '户外运动'),
];

class ZheState extends ChangeNotifier {
  final Ref ref;

  ///当前tab索引:0=推荐,1起对应 kZheCates
  int tabIndex = 0;

  bool loading = true;

  ///加载更多进行中(防止滚动到底部重复请求)
  bool _loadingMore = false;

  bool hasMore = true;

  List<Product> products = [];

  ///"今日必抢"横滑区数据(独立加载,只取推荐位前 10 个,不随分类切换变化)
  List<Product> todayList = [];

  int _page = 1;

  ZheState(this.ref);

  String get cid => tabIndex == 0 ? '' : kZheCates[tabIndex - 1].$1;

  ///顶部胶囊文案:"已于 yyyy-MM-dd 0点 全网更新"(当天日期)
  String get updateText {
    final now = DateTime.now();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '已于 ${now.year}-$m-$d 0点 全网更新';
  }

  /// 加载商品(dtk 折上折/超级折扣接口: /discount-goods,cids 筛选+分页)
  Future<bool> fetchData() async {
    try {
      final list = await MyNewApiBySimpleGoodsList(
              '/tkapi/api/v1/dtk/apis/discount-goods')
          .request(RequestParams(showDefaultLoading: false,
              data: <String, dynamic>{
        'pageId': '$_page',
        'pageSize': '50',
        'sort': '0',
        if (cid.isNotEmpty) 'cids': cid,
      }));
      products.addAll(list);
      _page++;
      hasMore = list.length >= 50;
      loading = false;
      _loadingMore = false;
      notifyListeners();
      return hasMore;
    } catch (e) {
      loading = false;
      _loadingMore = false;
      hasMore = false;
      notifyListeners();
      return false;
    }
  }

  ///加载"今日必抢"数据(只拉一次)
  Future<void> loadToday() async {
    if (todayList.isNotEmpty) return;
    try {
      final list = await MyNewApiBySimpleGoodsList(
              '/tkapi/api/v1/dtk/apis/discount-goods')
          .request(RequestParams(showDefaultLoading: false,
              data: <String, dynamic>{
        'pageId': '1',
        'pageSize': '10',
        'sort': '0',
      }));
      todayList = list.take(10).toList();
      notifyListeners();
    } catch (_) {}
  }

  void onTabChange(int index, {bool force = false}) {
    if (tabIndex == index && !force) return;
    tabIndex = index;
    _page = 1;
    _hasMoreReset();
    loading = true;
    notifyListeners();
    fetchData();
  }

  void _hasMoreReset() {
    hasMore = true;
    _loadingMore = false;
    products.clear();
  }

  // 下一页(滚动到底部触发,进行中不重复请求)
  // 返回 是否还有下一页
  Future<bool> nextPage() async {
    if (_loadingMore || loading || !hasMore) return hasMore;
    _loadingMore = true;
    return await fetchData();
  }

  // 刷新
  Future<void> refresh() async {
    _page = 1;
    _hasMoreReset();
    loading = true;
    notifyListeners();
    await fetchData();
  }
}
