part of 'part.dart';

/// 外卖活动卡(好单库 meituan_activity_list / elm_activity_list 的条目)
class TakeoutActivity {
  final String activityId;
  final String title;
  final String desc;
  final String image;
  final String startTime;
  final String endTime;
  final String actType;

  const TakeoutActivity({
    required this.activityId,
    required this.title,
    required this.desc,
    required this.image,
    required this.startTime,
    required this.endTime,
    this.actType = '',
  });

  factory TakeoutActivity.fromJson(dynamic json) {
    final j = json is Map ? json : const {};
    return TakeoutActivity(
      activityId: j['activity_id']?.toString() ?? '',
      title: j['activity_name']?.toString() ?? '',
      // 美团字段是 activity_desc_private,饿了么是 activity_desc
      desc: (j['activity_desc_private'] ?? j['activity_desc'] ?? '').toString(),
      image: j['activity_image']?.toString() ?? '',
      startTime: j['start_time']?.toString() ?? '',
      endTime: j['end_time']?.toString() ?? '',
      actType: j['act_type']?.toString() ?? '',
    );
  }

  /// 是否有效(有标题有图)
  bool get isValid => activityId.isNotEmpty && (title.isNotEmpty || image.isNotEmpty);
}

/// 外卖活动列表结果(红包置顶 red + 限时活动 time)
class TakeoutActivityResult {
  final List<TakeoutActivity> red;
  final List<TakeoutActivity> time;

  const TakeoutActivityResult({this.red = const [], this.time = const []});

  static const empty = TakeoutActivityResult();

  bool get isEmpty => red.isEmpty && time.isEmpty;
}

/// 美团/饿了么活动列表 API
/// [platform] = 'mt'(美团) 或 'elm'(饿了么)
class MyTakeoutActivityApi extends MyBaseApi<TakeoutActivityResult> {
  final String platform;

  MyTakeoutActivityApi(this.platform)
      : super(platform == 'mt' ? '/api/hdk/mt/list' : '/api/hdk/elm/list');

  @override
  TakeoutActivityResult covertToModel(DartTypeModel data, RequestParams param) {
    var raw = jsonFieldOf(data, 'data');
    if (raw is String && raw.isNotEmpty) {
      try {
        raw = jsonDecode(raw);
      } catch (_) {
        return TakeoutActivityResult.empty;
      }
    }
    if (raw is! Map) return TakeoutActivityResult.empty;
    // 内层结构 {code, msg, data:{red_activity:[], time_activity:[]}}
    final inner = raw['data'];
    if (inner is! Map) return TakeoutActivityResult.empty;
    List<TakeoutActivity> parse(String key) {
      final list = inner[key];
      if (list is! List) return const [];
      return List<TakeoutActivity>.from(
          list.map(TakeoutActivity.fromJson).where((e) => e.isValid));
    }

    return TakeoutActivityResult(
      red: parse('red_activity'),
      time: parse('time_activity'),
    );
  }
}

/// 外卖活动转链 API(参数 activity_id,佣金绑定好单库账号)
/// 返回 {url:推广链接, via, ...},链接在手机浏览器打开时自动唤起对应App并带推广参数
class MyTakeoutLinkApi extends MyBaseApi<Map<String, String>> {
  MyTakeoutLinkApi(String platform)
      : super(platform == 'mt' ? '/api/hdk/mt/link' : '/api/hdk/elm/link');

  static const Map<String, String> empty = {};

  /// 查询转链结果,失败返回空map
  static Future<Map<String, String>> query(String platform, String activityId) async {
    if (activityId.isEmpty) return empty;
    final query = Uri(queryParameters: <String, String>{
      'activityId': activityId,
    }).query;
    try {
      return await MyTakeoutLinkApi(platform).request(RequestParams(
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
