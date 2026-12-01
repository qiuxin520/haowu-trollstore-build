part of 'part.dart';

/// 商品图感知哈希(pHash)批量结果。
/// hashes: url -> 16位hex(64bit); threshold: 判同图的汉明距离阈值(实测 <=3)。
class ImgPhashResult {
  final Map<String, String> hashes;
  final int threshold;

  const ImgPhashResult({this.hashes = const {}, this.threshold = 3});

  factory ImgPhashResult.fromJson(Map<String, dynamic> json) {
    final hashesRaw = json['hashes'];
    final hashes = <String, String>{};
    if (hashesRaw is Map) {
      hashesRaw.forEach((k, v) => hashes[k.toString()] = v.toString());
    }
    return ImgPhashResult(
      hashes: hashes,
      threshold: (json['distance'] as num?)?.toInt() ?? 3,
    );
  }

  /// 两张图是否同款:都有 hash 且汉明距离 <= threshold。
  /// 任一算不出(图床不支持/网络失败)返回 null,交回上层走原逻辑,不误判。
  bool? isSame(String urlA, String urlB) {
    final a = hashes[urlA];
    final b = hashes[urlB];
    if (a == null || b == null || a.isEmpty || b.isEmpty || a.length != b.length) {
      return null;
    }
    var d = 0;
    for (var i = 0; i < a.length; i++) {
      if (a.codeUnitAt(i) != b.codeUnitAt(i)) d++;
    }
    return d <= threshold;
  }
}

/// pHash 批量接口:POST /api/public/img-phash/batch。
/// 用于线报同款匹配在 O1CN 缺失时的图片层兜底。
class ImgPhashApi extends MyBaseApi<ImgPhashResult> {
  ImgPhashApi() : super('/api/public/img-phash/batch', httpMethod: HttpMethod.post);

  static const empty = ImgPhashResult();

  /// 批量拉取图片 pHash。静默失败返回空结果,不影响主流程。
  static Future<ImgPhashResult> fetch(List<String> urls) async {
    final unique = urls.where((u) => u.trim().isNotEmpty).toSet().toList();
    if (unique.isEmpty) return empty;
    try {
      return await ImgPhashApi().request(RequestParams(
        showDefaultLoading: false,
        showErrorMsg: false,
        data: {'urls': unique},
      ));
    } catch (_) {
      return empty;
    }
  }

  @override
  ImgPhashResult covertToModel(DartTypeModel data, RequestParams param) {
    if (jsonFieldOf(data, 'data') case final Map<String, dynamic> map) {
      return ImgPhashResult.fromJson(map);
    }
    return empty;
  }
}
