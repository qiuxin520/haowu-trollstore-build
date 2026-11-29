import 'package:shared_preferences/shared_preferences.dart';

/// 累计省钱账本:从 APP 领券时把"券额(原价-券后价)"累加进来,
/// AI 页面顶部"已帮你省了 ¥X"读取此金额。全局静态,进程内实时同步。
class SavedMoneyStore {
  static const _key = 'ai_saved_amount_v2';
  static const _base = 10.81; // 初始展示金额
  static double _amount = _base;

  /// 当前累计金额(同步读,供 UI 直接显示)
  static double get amount => _amount;

  /// 从磁盘恢复到内存
  static Future<void> load() async {
    try {
      final sp = await SharedPreferences.getInstance();
      _amount = sp.getDouble(_key) ?? _base;
    } catch (_) {}
  }

  /// 累加一笔券额
  static Future<void> add(double value) async {
    if (value <= 0) return;
    _amount += value;
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setDouble(_key, _amount);
    } catch (_) {}
  }
}
