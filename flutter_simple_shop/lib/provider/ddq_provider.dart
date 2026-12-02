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
  /// 秒开策略:先读本地缓存(10 分钟内有效,场次数据有时效性)直接渲染,再拉网络覆盖
  Future<void> loadData() async {
    if (loading) return;
    loading = true;
    loadError = false;
    notifyListeners();
    await _loadCacheFirst();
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
      _writeCache(data);
    } catch (e) {
      debugPrint('ddq loadData error: $e');
      loadError = goodsList.isEmpty; //已有缓存数据时不标错误
    }
    loading = false;
    notifyListeners();
  }

  ///本地场次缓存 key(按场次区分,默认当前场次用 current)
  String get _cacheKey =>
      'ddq_cache_v1_${(ddqTime == null || ddqTime!.isEmpty) ? 'current' : ddqTime}';

  ///缓存有效期:10 分钟(整点场次切换快,不宜过长)
  static const _cacheTtlMs = 10 * 60 * 1000;

  Future<void> _loadCacheFirst() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final raw = sp.getString(_cacheKey);
      if (raw == null || raw.isEmpty) return;
      final m = await decodeJsonSmart(raw) as Map<String, dynamic>;
      final ts = (m['ts'] as num?)?.toInt() ?? 0;
      if (DateTime.now().millisecondsSinceEpoch - ts > _cacheTtlMs) return;
      final cached = MyDdqData.fromJson((m['data'] as Map).cast<String, dynamic>());
      if (cached.goodsList.isEmpty) return;
      goodsList = cached.goodsList;
      if (roundsList.isEmpty) roundsList = cached.roundsList;
      if ((ddqTime == null || ddqTime!.isEmpty) && cached.ddqTime.isNotEmpty) {
        ddqTime = cached.ddqTime;
      }
      status ??= cached.status;
    } catch (_) {}
  }

  Future<void> _writeCache(MyDdqData data) async {
    if (data.goodsList.isEmpty) return;
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(_cacheKey, jsonEncode({
        'ts': DateTime.now().millisecondsSinceEpoch,
        'data': data.toJson(),
      }));
    } catch (_) {}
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
