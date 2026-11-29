part of 'part.dart';

/// 聚推客联盟活动条目（服务端 /api/jutuike/activities 下发）
class JutuikActivity {
  final String actId;
  final String name;
  final String desc;
  final String img;
  final String icon;
  final String poster;
  final String startDate;
  final String endDate;

  const JutuikActivity({
    this.actId = '',
    this.name = '',
    this.desc = '',
    this.img = '',
    this.icon = '',
    this.poster = '',
    this.startDate = '',
    this.endDate = '',
  });

  factory JutuikActivity.fromJson(dynamic json) {
    final j = json is Map ? json : const {};
    return JutuikActivity(
      actId: j['actId']?.toString() ?? '',
      name: j['name']?.toString() ?? '',
      desc: j['desc']?.toString() ?? '',
      img: j['img']?.toString() ?? '',
      icon: j['icon']?.toString() ?? '',
      poster: j['poster']?.toString() ?? '',
      startDate: j['startDate']?.toString() ?? '',
      endDate: j['endDate']?.toString() ?? '',
    );
  }

  bool get isValid => actId.isNotEmpty && name.isNotEmpty;
}

/// 聚推客活动列表结果
class JutuikActivityResult {
  final List<JutuikActivity> items;

  const JutuikActivityResult({this.items = const []});

  static const empty = JutuikActivityResult();

  bool get isEmpty => items.isEmpty;
}

/// 聚推客活动列表 API（密钥在服务端，客户端只拿展示数据）
class MyJutuikActivityApi extends MyBaseApi<JutuikActivityResult> {
  MyJutuikActivityApi() : super('/api/jutuike/activities');

  @override
  JutuikActivityResult covertToModel(DartTypeModel data, RequestParams param) {
    final raw = jsonFieldOf(data, 'data');
    if (raw is! List) return JutuikActivityResult.empty;
    final items = raw
        .map(JutuikActivity.fromJson)
        .where((e) => e.isValid)
        .toList(growable: false);
    return JutuikActivityResult(items: items);
  }
}

/// 聚推客转链 API，返回 {url,h5,longH5,actName,...}
class MyJutuikLinkApi extends MyBaseApi<Map<String, String>> {
  MyJutuikLinkApi() : super('/api/jutuike/link');

  static const Map<String, String> empty = {};

  static Future<Map<String, String>> query(String actId) async {
    if (actId.isEmpty) return empty;
    final query = Uri(queryParameters: <String, String>{'actId': actId}).query;
    try {
      return await MyJutuikLinkApi().request(RequestParams(
        showDefaultLoading: false,
        showErrorMsg: false,
        urlParseFormat: (uri, _) => '$uri?$query',
      ));
    } catch (_) {
      return empty;
    }
  }

  @override
  Map<String, String> covertToModel(DartTypeModel data, RequestParams param) {
    final raw = jsonFieldOf(data, 'data');
    if (raw is! Map) return empty;
    return raw.map((k, v) => MapEntry(k.toString(), v?.toString() ?? ''));
  }
}
