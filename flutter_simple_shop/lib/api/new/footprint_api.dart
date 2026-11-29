part of 'part.dart';

/// 用户浏览足迹条目(本地存储,无需登录)
class FootprintItem {
  final int id;
  final String goodsId;
  final String title;
  final String imageUrl;
  final double price;
  final double originalPrice;
  final String platform;
  final int firstTime;
  final int lastTime;
  final int visitCount;

  const FootprintItem({
    this.id = 0,
    this.goodsId = '',
    this.title = '',
    this.imageUrl = '',
    this.price = 0,
    this.originalPrice = 0,
    this.platform = '',
    this.firstTime = 0,
    this.lastTime = 0,
    this.visitCount = 0,
  });

  factory FootprintItem.fromJson(Map<String, dynamic> json) => FootprintItem(
        id: (json['id'] as num?)?.toInt() ?? 0,
        goodsId: (json['goodsId'] as String?) ?? '',
        title: (json['title'] as String?) ?? '',
        imageUrl: (json['imageUrl'] as String?) ?? '',
        price: (json['price'] as num?)?.toDouble() ?? 0,
        originalPrice: (json['originalPrice'] as num?)?.toDouble() ?? 0,
        platform: (json['platform'] as String?) ?? '',
        firstTime: (json['firstTime'] as num?)?.toInt() ?? 0,
        lastTime: (json['lastTime'] as num?)?.toInt() ?? 0,
        visitCount: (json['visitCount'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'goodsId': goodsId,
        'title': title,
        'imageUrl': imageUrl,
        'price': price,
        'originalPrice': originalPrice,
        'platform': platform,
        'firstTime': firstTime,
        'lastTime': lastTime,
        'visitCount': visitCount,
      };
}

/// 浏览足迹分页查询结果
class FootprintResult {
  final List<FootprintItem> list;
  final bool last;

  const FootprintResult({this.list = const [], this.last = true});
}

/// 本地浏览足迹:无需登录,数据保存在设备本地(shared_preferences)
/// 与本地收藏(LocalFavorites)保持一致的架构。
/// 按 goodsId 去重,再次浏览只更新最近时间与浏览次数。
class LocalFootprints {
  LocalFootprints._();

  static final LocalFootprints instance = LocalFootprints._();

  static const _kKey = 'local_footprints_v1';

  final List<FootprintItem> _items = [];
  bool _loaded = false;

  Future<void> _ensureLoaded() async {
    if (_loaded) return;
    final sp = await SharedPreferences.getInstance();
    final raw = sp.getString(_kKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = json.decode(raw);
        if (decoded is List) {
          final list = <FootprintItem>[];
          for (final e in decoded) {
            try {
              list.add(FootprintItem.fromJson(Map<String, dynamic>.from(e)));
            } catch (_) {}
          }
          list.sort((a, b) => b.lastTime.compareTo(a.lastTime));
          _items
            ..clear()
            ..addAll(list);
        }
      } catch (_) {
        // 数据损坏时静默清空
      }
    }
    _loaded = true;
  }

  Future<void> _persist() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_kKey, json.encode(_items.map((e) => e.toJson()).toList()));
  }

  /// 分页查询(按最近浏览时间倒序)
  Future<FootprintResult> query({required int page, int pageSize = 20}) async {
    await _ensureLoaded();
    final start = page * pageSize;
    if (start >= _items.length) return const FootprintResult();
    var end = start + pageSize;
    if (end > _items.length) end = _items.length;
    return FootprintResult(
      list: _items.sublist(start, end),
      last: end >= _items.length,
    );
  }

  /// 记录/更新一条足迹(按 goodsId 去重)
  Future<void> record({
    required String goodsId,
    String title = '',
    String imageUrl = '',
    double price = 0,
    double originalPrice = 0,
    String platform = '',
  }) async {
    if (goodsId.isEmpty) return;
    await _ensureLoaded();
    final now = DateTime.now().millisecondsSinceEpoch;
    final idx = _items.indexWhere((e) => e.goodsId == goodsId);
    if (idx >= 0) {
      final old = _items[idx];
      _items[idx] = FootprintItem(
        id: old.id,
        goodsId: goodsId,
        title: title.isNotEmpty ? title : old.title,
        imageUrl: imageUrl.isNotEmpty ? imageUrl : old.imageUrl,
        price: price > 0 ? price : old.price,
        originalPrice: originalPrice > 0 ? originalPrice : old.originalPrice,
        platform: platform.isNotEmpty ? platform : old.platform,
        firstTime: old.firstTime,
        lastTime: now,
        visitCount: old.visitCount + 1,
      );
    } else {
      _items.insert(
        0,
        FootprintItem(
          id: DateTime.now().microsecondsSinceEpoch,
          goodsId: goodsId,
          title: title,
          imageUrl: imageUrl,
          price: price,
          originalPrice: originalPrice,
          platform: platform,
          firstTime: now,
          lastTime: now,
          visitCount: 1,
        ),
      );
    }
    _items.sort((a, b) => b.lastTime.compareTo(a.lastTime));
    await _persist();
  }

  /// 删除单条
  Future<void> remove(int id) async {
    await _ensureLoaded();
    _items.removeWhere((e) => e.id == id);
    await _persist();
  }

  /// 清空全部
  Future<void> clear() async {
    await _ensureLoaded();
    _items.clear();
    await _persist();
  }
}

/// 浏览足迹分页接口(本地实现,保留原调用签名)
class FootprintListApi {
  static Future<FootprintResult> query({required int page, int pageSize = 20}) =>
      LocalFootprints.instance.query(page: page, pageSize: pageSize);
}

/// 记录足迹(静默失败,不影响浏览)
Future<void> recordFootprint({
  required String goodsId,
  String title = '',
  String imageUrl = '',
  double price = 0,
  double originalPrice = 0,
  String platform = '',
}) async {
  if (goodsId.isEmpty) return;
  try {
    await LocalFootprints.instance.record(
      goodsId: goodsId,
      title: title,
      imageUrl: imageUrl,
      price: price,
      originalPrice: originalPrice,
      platform: platform,
    );
  } catch (_) {
    // 足迹记录失败静默忽略
  }
}

/// 删除单条足迹
Future<bool> removeFootprint(int id) async {
  try {
    await LocalFootprints.instance.remove(id);
    return true;
  } catch (_) {
    return false;
  }
}

/// 清空足迹
Future<bool> clearFootprint() async {
  try {
    await LocalFootprints.instance.clear();
    return true;
  } catch (_) {
    return false;
  }
}
