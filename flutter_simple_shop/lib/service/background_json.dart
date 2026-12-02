library;

import 'dart:convert';

import 'package:flutter/foundation.dart' show compute, kIsWeb;

/// 大 JSON 后台解码阈值。
///
/// isolate 启动有固定开销（实测约 2~5ms），小于此值的字符串同步解码更快，
/// 只有超过阈值的「大 JSON」才值得挪到后台 isolate，避免 UI 线程掉帧。
/// 与 Dio 5.x FusedTransformer 的 50KB 阈值思路一致，这里取更激进的 24KB，
/// 因为本地缓存解析发生在首帧渲染前的秒开路径上，用户感知更明显。
const int kBackgroundJsonThreshold = 24 * 1024;

class _DecodeTask {
  final String text;
  const _DecodeTask(this.text);
}

Object? _decodeInIsolate(_DecodeTask task) => jsonDecode(task.text);

/// 智能 JSON 解码：Web 与小数据同步、原生大 JSON 走后台 isolate。
///
/// - Web 端 Flutter 没有真实 isolate（compute 会退化为同步），直接同步解码；
/// - 小于 [kBackgroundJsonThreshold] 的字符串同步解码，省掉 isolate 启动开销；
/// - 大于阈值时在 isolate 里 jsonDecode，主线程不阻塞；
/// - isolate 环境异常（平台限制等）自动回退同步，行为与原 jsonDecode 完全一致。
///
/// 注意：本方法只做「字节 → JSON 树」这一步，模型 fromJson 仍在调用方主线程执行。
/// 商品列表一次 20~50 条的 fromJson 耗时通常 <5ms，真正的卡顿来自大字符串解码。
Future<Object?> decodeJsonSmart(String text) async {
  if (kIsWeb || text.length < kBackgroundJsonThreshold) {
    return jsonDecode(text);
  }
  try {
    return await compute(_decodeInIsolate, _DecodeTask(text));
  } catch (_) {
    return jsonDecode(text);
  }
}

/// 缓存里带时间戳的列表结构：`{"ts": 169..., "list": [...]}`
class CachedListPayload {
  final int ts;
  final List<dynamic> list;

  const CachedListPayload(this.ts, this.list);
}

/// 智能解码「缓存包装结构」：后台完成 JSON 解码 + 取出 ts/list 两层。
///
/// 兼容三种历史缓存形态：
/// - `{"ts":..., "list":[...]}`（当前主流写法）
/// - `{"ts":..., "list":"<JSON字符串>"}`（部分接口二次编码）
/// - 裸 `[...]` 数组（早期缓存）
///
/// 返回 null 表示缓存结构非法或为空，调用方按未命中缓存处理即可。
Future<CachedListPayload?> decodeCachedListSmart(String text) async {
  final Object? decoded;
  try {
    decoded = await decodeJsonSmart(text);
  } catch (_) {
    return null;
  }
  if (decoded is List) return CachedListPayload(0, decoded);
  if (decoded is! Map<String, dynamic>) return null;

  final ts = (decoded['ts'] as num?)?.toInt() ?? 0;
  var list = decoded['list'];
  if (list is String && list.isNotEmpty) {
    try {
      list = await decodeJsonSmart(list);
    } catch (_) {
      return null;
    }
  }
  if (list is! List) return null;
  return CachedListPayload(ts, list);
}
