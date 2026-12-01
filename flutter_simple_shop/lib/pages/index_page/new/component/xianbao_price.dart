part of '../../../index.dart';

///首页瀑布流「今日值得买」线报价格覆盖。
///
///数据源与详情页酷品推荐同源：
///1) 大淘客实时线报 /speider 前 3 页（商品本身就是大淘客商品，优先）；
///2) 好单库「淘宝实时线报」label_id=10003 前 3 页；
///只保留最近 2 天的线报，从文案里解析到手价，按主图 O1CN / 标题核心词匹配瀑布流商品。
///匹配不到时瀑布流保持原 actualPrice，不影响原有展示。

class XianbaoPriceEntry {
  final String image; //线报商品图（用于 O1CN 指纹精确匹配）
  final String matchText; //用于同款匹配的文案（标题 + 线报文案）
  final String priceText; //只用于提取价格（避免标题里的数字干扰）
  final String displayText; //展示用文案（剥离链接/内部标记），省钱助手兜底复用
  final List<double> prices; //同一条线报里可能出现多个金额，交给商品侧按原价择近
  final String source; //dtk / hdk，便于后续排查

  const XianbaoPriceEntry({
    required this.image,
    required this.matchText,
    required this.priceText,
    required this.displayText,
    required this.prices,
    required this.source,
  });
}

///全局线报池：首页先拉并常驻，详情页打开时直接复用，不再等到详情页才现拉。
///包含详情页需要的 HdkXianbaoItem 两源列表，以及首页价格覆盖需要的原始大淘客条目。
class XianbaoPool {
  final List<HdkXianbaoItem> hdkItems;
  final List<HdkXianbaoItem> dtkItems;
  final List<XbV5Item> dtkRaw;

  const XianbaoPool({
    required this.hdkItems,
    required this.dtkItems,
    required this.dtkRaw,
  });
}

///全局线报池 provider：下拉刷新/回前台走 _homeRefreshTick 重新拉。
///常驻缓存（非 autoDispose），首页滚走或进详情页回来都不会重复请求。
final xianbaoPoolProvider = FutureProvider<XianbaoPool>((ref) async {
  ref.watch(_homeRefreshTick);

  final cutoff = _xbCutoffString(const Duration(days: 2));
  bool fresh(String t) => t.isEmpty || t.compareTo(cutoff) >= 0;

  final dtkRaw = await _fetchDtkXianbaoRaw(fresh);
  final hdkItems = await _fetchHdkXianbaoItems(cutoff);
  final dtkItems = dtkRaw.map(_dtkToHdkItem).toList(growable: false);

  return XianbaoPool(
    hdkItems: hdkItems,
    dtkItems: dtkItems,
    dtkRaw: dtkRaw,
  );
});

///首页瀑布流线报价格池：复用全局线报池，不额外发请求。
final homeXianbaoPriceEntriesProvider =
    FutureProvider<List<XianbaoPriceEntry>>((ref) async {
  final pool = await ref.watch(xianbaoPoolProvider.future);
  final out = <XianbaoPriceEntry>[];

  //大淘客在前：首页商品来自大淘客，同款时优先用大淘客线报的价格。
  for (final x in pool.dtkRaw) {
    final prices = _extractXianbaoPrices(x.showText);
    if (prices.isEmpty) continue;
    out.add(XianbaoPriceEntry(
      image: x.pic,
      //标题通常带完整商品名，线报文案带「💰价格」，两者合并提高标题匹配率。
      matchText: '${x.title} ${x.showText}',
      priceText: x.showText,
      displayText: x.showText,
      prices: prices,
      source: 'dtk',
    ));
  }
  for (final item in pool.hdkItems) {
    final prices = _extractXianbaoPrices(item.showText);
    if (prices.isEmpty) continue;
    out.add(XianbaoPriceEntry(
      image: item.image,
      matchText: item.headline,
      priceText: item.showText,
      displayText: item.headline,
      prices: prices,
      source: 'hdk',
    ));
  }
  return out;
});

///北京时间（UTC+8）往前 [duration] 的时间，格式与线报 create_time 一致。
String _xbCutoffString(Duration duration) {
  final d =
      DateTime.now().toUtc().add(const Duration(hours: 8)).subtract(duration);
  String two(int v) => v.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)} '
      '${two(d.hour)}:${two(d.minute)}:${two(d.second)}';
}

///大淘客实时线报前 3 页，每页 50 条（只留 2 天内 + 有商品ID）。
Future<List<XbV5Item>> _fetchDtkXianbaoRaw(bool Function(String) fresh) async {
  try {
    Future<List<XbV5Item>> fetchPage(int pageId) async {
      try {
        return await MyNewApiByXianbaoV5().request(R(
          showDefaultLoading: false,
          showErrorMsg: false,
          data: {
            'topic': '4',
            'type': '1',
            'pageId': '$pageId',
            'pageSize': '50',
          },
        ));
      } catch (_) {
        return const <XbV5Item>[];
      }
    }

    final pages = await Future.wait(List.generate(3, (i) => fetchPage(i + 1)));
    final seen = <String>{};
    final out = <XbV5Item>[];
    for (final list in pages) {
      for (final x in list) {
        if (x.productId.isEmpty || x.showText.isEmpty) continue;
        if (!fresh(x.createTime)) continue;
        if (!seen.add(x.uniqueKey)) continue;
        out.add(x);
      }
    }
    return out;
  } catch (_) {
    return const <XbV5Item>[];
  }
}

///大淘客线报适配成详情页通用的 HdkXianbaoItem（马上抢/复制走 dtk 转链）。
HdkXianbaoItem _dtkToHdkItem(XbV5Item x) => HdkXianbaoItem(
      content: '${x.showText}\n@@HDK_ITEM:${x.productId}@@',
      image: x.pic,
      url: '',
      label: '大淘客线报',
      source: 1,
      createTime: x.createTime,
      wireId: 'dtk${x.uniqueKey}',
      platformNum: 1,
      linkSource: 'dtk',
    );

///好单库淘宝实时线报前 3 页，只留淘宝/天猫 + 2 天内。
Future<List<HdkXianbaoItem>> _fetchHdkXianbaoItems(String cutoff) async {
  try {
    Future<List<HdkXianbaoItem>> fetchPage(int minId) async {
      try {
        return await MyNewApiByHdkXianbao().request(R(
          showDefaultLoading: false,
          showErrorMsg: false,
          data: {'min_id': '$minId', 'label_id': '10003'},
        ));
      } catch (_) {
        return const <HdkXianbaoItem>[];
      }
    }

    final pages = await Future.wait(List.generate(3, (i) => fetchPage(i + 1)));
    final seen = <String>{};
    final out = <HdkXianbaoItem>[];
    for (final list in pages) {
      for (final item in list) {
        if (item.platformNum != 1) continue; //只接淘宝/天猫，避免串到京东/飞猪
        if (item.createTime.isNotEmpty &&
            item.createTime.compareTo(cutoff) < 0) {
          continue;
        }
        if (!seen.add(item.uniqueKey)) continue;
        out.add(item);
      }
    }
    return out;
  } catch (_) {
    return const <HdkXianbaoItem>[];
  }
}

///线报里常见的全角/花体/圈码数字，统一成半角，方便正则提取价格。
const Map<String, String> _xbDigitMap = {
  '０': '0',
  '１': '1',
  '２': '2',
  '３': '3',
  '４': '4',
  '５': '5',
  '６': '6',
  '７': '7',
  '８': '8',
  '９': '9',
  '𝟎': '0',
  '𝟏': '1',
  '𝟐': '2',
  '𝟑': '3',
  '𝟒': '4',
  '𝟓': '5',
  '𝟔': '6',
  '𝟕': '7',
  '𝟖': '8',
  '𝟗': '9',
  '⓪': '0',
  '①': '1',
  '②': '2',
  '③': '3',
  '④': '4',
  '⑤': '5',
  '⑥': '6',
  '⑦': '7',
  '⑧': '8',
  '⑨': '9',
  '❶': '1',
  '❷': '2',
  '❸': '3',
  '❹': '4',
  '❺': '5',
  '❻': '6',
  '❼': '7',
  '❽': '8',
  '❾': '9',
};

String _normalizeXianbaoDigits(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    final c = String.fromCharCode(r);
    final mapped = _xbDigitMap[c];
    if (mapped != null) {
      b.write(mapped);
    } else if (r >= 0xFF10 && r <= 0xFF19) {
      b.write(r - 0xFF10 + 0x30);
    } else {
      b.write(c);
    }
  }
  return b.toString();
}

///从线报文案提取所有可能的到手价候选。
///1. 明确总价：拍第X项/到手/实付/券后/¥ + 数字；
///2. 单价×件数：如「下拉任选10件💰3.1/瓶」→ 31，「拍6件💰4.9/件」→ 29.4；
///3. 数字后跟计量单位（¥2/杯、到手27杯）本身不当到手价，只作为单价参与相乘。
///返回全部候选由商品侧按「更接近商品原价」择优。
List<double> _extractXianbaoPrices(String raw) {
  final s = _normalizeXianbaoDigits(raw)
      .replaceAll(RegExp(r'@@HDK_ITEM[:.][^@\s]+@@'), ' ')
      .replaceAll(RegExp(r'https?://\S+'), ' ')
      .replaceAll('💰', ' ¥ ')
      .replaceAll('💲', ' ¥ ')
      .replaceAll('亓', '元');

  //数字后跟这些单位时，说明是「单价/数量」而不是整单到手价。
  const units = r'杯|袋|件|支|斤|个|盒|包|桶|片|双|条|罐|瓶|组|套|箱|份|提|张|只|把|本|g|G|ml|ML';
  final unitAfterRe =
      RegExp(r'^\s*(?:元\s*)?/\s*(?:' + units + r')|^\s*(?:' + units + r')');

  bool isUnitPrice(String line, int end) =>
      unitAfterRe.hasMatch(line.substring(end));

  //「43元神券」「满100减20」是券额/门槛，不是到手价。
  final nonPriceAfterRe = RegExp(r'^\s*(?:神券|优惠券|券|红包|补贴|减|满)');
  bool isNonPrice(String line, int end) =>
      nonPriceAfterRe.hasMatch(line.substring(end));

  const cnNums = {
    '一': 1,
    '二': 2,
    '两': 2,
    '三': 3,
    '四': 4,
    '五': 5,
    '六': 6,
    '七': 7,
    '八': 8,
    '九': 9,
    '十': 10,
  };
  final qtyRe = RegExp(
      r'(?:下拉)?(?:任选|拍|买|选|发)\s*([0-9]+|[一二三四五六七八九十两])\s*(?:件|瓶|袋|杯|条|包|盒|罐|桶|箱)');
  int? parseQty(String line) {
    final m = qtyRe.firstMatch(line);
    if (m == null) return null;
    final raw = m.group(1) ?? '';
    final q = int.tryParse(raw) ?? cnNums[raw];
    if (q == null || q < 2 || q > 100) return null;
    return q;
  }

  final candidates = <({double value, int priority, int order})>[];
  var order = 0;

  //「拍第二项‼18.9」这类整单价要优先于后面的「💰3.7/袋」单价。
  final beforeRe = RegExp(
      r'(?:拍\s*第?\s*[一二三四五六七八九十\d]+\s*项\s*[^\d]{0,6}|到手价|到手|实付|券后|仅需|只要|低至|售价|价格|价|仅|¥|￥)\s*[:：]?\s*(\d+(?:\.\d+)?)');
  final afterRe = RegExp(r'(\d+(?:\.\d+)?)\s*(?:元|块|¥|￥)');

  for (final line in s.split('\n')) {
    final l = line.trim();
    if (l.isEmpty) continue;
    final lineUnitPrices = <double>{};

    for (final m in beforeRe.allMatches(l)) {
      if (isNonPrice(l, m.end)) continue; //43元神券这类券额直接丢弃
      if (isUnitPrice(l, m.end)) {
        //只有带 ¥/￥ 的才是单价；「到手27杯」是数量，不当单价。
        final prefix = l.substring(0, m.end);
        if (prefix.contains('¥') || prefix.contains('￥')) {
          final uv = double.tryParse(m.group(1) ?? '');
          if (uv != null && uv >= 0.01 && uv < 1000) {
            lineUnitPrices.add(uv);
          }
        }
        continue;
      }
      final v = double.tryParse(m.group(1) ?? '');
      if (v != null && v >= 0.01 && v < 100000) {
        candidates.add((value: v, priority: 0, order: order++));
      }
    }
    for (final m in afterRe.allMatches(l)) {
      if (isUnitPrice(l, m.end) || isNonPrice(l, m.end)) {
        continue; //18.9元/袋、43元神券都丢弃
      }
      final v = double.tryParse(m.group(1) ?? '');
      if (v != null && v >= 0.01 && v < 100000) {
        candidates.add((value: v, priority: 1, order: order++));
      }
    }

    //同一行里同时有件数和单价时，算出整单到手价作为候选。
    final qty = parseQty(l);
    if (qty != null) {
      for (final up in lineUnitPrices) {
        final total = up * qty;
        if (total >= 0.01 && total < 100000) {
          candidates.add((value: total, priority: 2, order: order++));
        }
      }
    }
  }

  if (candidates.isEmpty) return const <double>[];
  candidates.sort((a, b) {
    final p = a.priority.compareTo(b.priority);
    return p != 0 ? p : a.order.compareTo(b.order);
  });
  final seen = <double>{};
  return candidates.map((c) => c.value).where(seen.add).toList(growable: false);
}

///线报里多个金额时，在「低于大淘客券后价」的候选里取与商品原价最接近的那个。
///线报价不低于大淘客显示价（券后价）时没有价格优势，返回 0 让卡片回退原价显示。
///例：吾岛酸奶线报同时有「¥2/杯」和「¥58.44」，商品原价 276，取 58.44；
///螺蛳粉线报同时有「18.9」和「¥3.7/袋」，商品原价 23.6，取 18.9。
double pickClosestXianbaoPrice(
  List<double> prices,
  num referencePrice, {
  num? dtkPrice,
}) {
  if (prices.isEmpty) return 0;
  //只保留比大淘客券后价更低的线报价；没有更低价就不显示线报价。
  final usable = dtkPrice != null && dtkPrice > 0
      ? prices.where((p) => p < dtkPrice).toList()
      : List<double>.from(prices);
  if (usable.isEmpty) return 0;
  if (usable.length == 1) return usable.first;
  final ref = referencePrice > 0 ? referencePrice.toDouble() : usable.first;
  var best = usable.first;
  var bestDiff = (best - ref).abs();
  for (final p in usable.skip(1)) {
    final diff = (p - ref).abs();
    if (diff < bestDiff) {
      best = p;
      bestDiff = diff;
    }
  }
  return best;
}

///商品主图取 O1CN 指纹，忽略 CDN 域名/尺寸后缀差异。
String _xbPicKey(String url) =>
    RegExp(r'(O1CN[0-9A-Za-z]+)').firstMatch(url)?.group(1) ?? '';

String _cleanXbText(String s) => s
    .replaceAll(
        RegExp(r'[【\[］】\]「」『』♥️🎀🔸‼️❤️❤\s‖|,，、/\\\-·.。!！:：()（）💰¥￥]+'), '')
    .trim();

bool _isXbCoreWord(String s) => RegExp(r'[\u4e00-\u9fa5]{2,}').hasMatch(s);

const _xbGenericWords = <String>{
  '包邮',
  '早餐',
  '半成品',
  '速食',
  '任选',
  '官方',
  '旗舰',
  '组合',
  '优惠',
  '推荐',
  '正品',
  '新款',
  '热卖',
  '限时',
  '秒杀',
  '好物',
  '精选',
  '福利',
  '爆款',
  '到手',
  '券后',
  '实付',
  '拍一',
  '拍二',
  '买一',
  '买二',
};

///「任选5件」「拍2件」「买5件」这类只是促销玩法，不是商品特征，
///不能拿来做同款判据（黑人牙膏正是靠「任选5件」串到冷酸灵线报的）。
bool _isXbGenericPhrase(String s) =>
    _xbGenericWords.any((word) => s.contains(word));

///给一张瀑布流商品卡匹配线报价格：
///①主图 O1CN 精确命中（最可靠，跨好单库/大淘客两套 ID 体系）；
///②标题核心词命中（线报无图或主图不同源时兜底，至少 4 字且含 2 个连续中文）。
XianbaoPriceEntry? matchXianbaoPrice(
    Product product, List<XianbaoPriceEntry> entries) {
  if (entries.isEmpty) return null;

  final picKey = _xbPicKey(product.mainPic.trim());
  if (picKey.isNotEmpty) {
    for (final e in entries) {
      if (_xbPicKey(e.image.trim()) == picKey) return e;
    }
  }

  final titleRaw = product.dtitle.trim().isNotEmpty
      ? product.dtitle.trim()
      : product.title.trim();
  return matchXianbaoEntryByTitle(titleRaw, entries, mainPicKey: picKey);
}

///只按标题核心词匹配线报（省钱助手等只有关键词、没有商品图的场景复用）。
///[mainPicKey] 可选：商品主图 O1CN 指纹。传入后，线报图有不同 O1CN 的会被排除，
///专治不同品牌靠通用词串线报（首页瀑布流与详情页酷品推荐统一规则）。
XianbaoPriceEntry? matchXianbaoEntryByTitle(
    String titleRaw, List<XianbaoPriceEntry> entries,
    {String mainPicKey = ''}) {
  if (entries.isEmpty || titleRaw.trim().isEmpty) return null;
  final cleanTitle = _cleanXbText(titleRaw);
  if (cleanTitle.length < 4) return null;

  //候选词：完整标题 + 切分片段 + 4~12 字滑动窗口。
  final candidates = <String>{cleanTitle};
  for (final part in titleRaw.split(RegExp(r'[\s‖|,，、/\\\-【】\[\]「」]+'))) {
    final c = _cleanXbText(part);
    if (c.length >= 4) candidates.add(c);
  }
  const minLen = 4;
  for (var i = 0; i + minLen <= cleanTitle.length; i++) {
    for (var len = 12; len >= minLen; len--) {
      if (i + len <= cleanTitle.length) {
        candidates.add(cleanTitle.substring(i, i + len));
      }
    }
  }
  final usable = candidates
      .where((c) =>
          c.length >= minLen && !_isXbGenericPhrase(c) && _isXbCoreWord(c))
      .toList();

  for (final e in entries) {
    //主图差异排除:两边都有 O1CN 指纹但不同 → 不是同款,跳过标题兜底。
    //与详情页酷品推荐同规则,避免首页瀑布流把不同品牌串成同款线报价。
    if (mainPicKey.isNotEmpty && e.image.trim().isNotEmpty) {
      final imgKey = _xbPicKey(e.image.trim());
      if (imgKey.isNotEmpty && imgKey != mainPicKey) continue;
    }
    final h = _cleanXbText(e.matchText);
    if (h.length < minLen || !_isXbCoreWord(h)) continue;
    for (final c in usable) {
      if (h.contains(c) || c.contains(h)) return e;
    }
  }
  return null;
}
