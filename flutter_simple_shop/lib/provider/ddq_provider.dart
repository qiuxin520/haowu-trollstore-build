part of 'index.dart';

final ddqRiverpod = ChangeNotifierProvider((ref) => DdqProvider());

// 钉钉抢状态管理(整点限时抢购)
// 数据来自大淘客咚咚抢接口(服务端 /ddq),支持按场次(roundTime)切换
class DdqProvider extends ChangeNotifier with BaseProvider {
  List<Product> goodsList = [];
  List<MyDdqRound> roundsList = [];
  String? ddqTime; //当前选中场次时间 yyyy-MM-dd HH:mm:ss
  int? status;
  bool loading = false;
  bool loadError = false;

  /// 加载数据(默认当前场次;指定 ddqTime 后按场次查询)
  Future<void> loadData() async {
    if (loading) return;
    loading = true;
    loadError = false;
    notifyListeners();
    try {
      final data = await MyNewApiByDdqGoods().request(R(
          showDefaultLoading: false,
          data: {
            'pageId': '1',
            'pageSize': '100',
            if (ddqTime != null && ddqTime!.isNotEmpty) 'roundTime': ddqTime!,
          }));
      roundsList = data.roundsList;
      goodsList = data.goodsList;
      //首次加载时把选中场次定位到服务端返回的当前场次
      if ((ddqTime == null || ddqTime!.isEmpty) && data.ddqTime.isNotEmpty) {
        ddqTime = data.ddqTime;
      }
      status = data.status;
    } catch (e) {
      debugPrint('ddq loadData error: $e');
      loadError = true;
    }
    loading = false;
    notifyListeners();
  }

  /// 切换场次重新加载
  Future<void> timeChange(String? time, int? state) async {
    if (time == ddqTime && goodsList.isNotEmpty) return;
    ddqTime = time;
    goodsList = [];
    status = state;
    await loadData();
  }
}
