part of 'part.dart';

///小编推荐文章里的商品
class EditorGoods {
  final String id;
  final String title;
  final String pic;
  final String yuanjia; //原价
  final num jiage; //券后价
  final num quanJine; //券面额
  final int xiaoliang; //销量
  final int hasQuan;
  final int isTmall;

  const EditorGoods({
    required this.id,
    required this.title,
    required this.pic,
    required this.yuanjia,
    required this.jiage,
    required this.quanJine,
    required this.xiaoliang,
    required this.hasQuan,
    required this.isTmall,
  });

  factory EditorGoods.fromJson(Map<String, dynamic> json) => EditorGoods(
        id: '${json['id'] ?? ''}',
        title: json['title']?.toString() ?? '',
        pic: json['pic']?.toString() ?? '',
        yuanjia: json['yuanjia']?.toString() ?? '',
        jiage: num.tryParse('${json['jiage'] ?? 0}') ?? 0,
        quanJine: num.tryParse('${json['quan_jine'] ?? 0}') ?? 0,
        xiaoliang: int.tryParse('${json['xiaoliang'] ?? 0}') ?? 0,
        hasQuan: int.tryParse('${json['has_quan'] ?? 0}') ?? 0,
        isTmall: int.tryParse('${json['istmall'] ?? 0}') ?? 0,
      );
}

///小编推荐文章(种草社区)
class EditorArticle {
  final String id;
  final String name; //推荐人昵称
  final String avatar; //头像
  final String publishTime;
  final String content; //推荐语(多行)
  final List<String> sharePic; //种草图片
  final List<EditorGoods> goods;

  const EditorArticle({
    required this.id,
    required this.name,
    required this.avatar,
    required this.publishTime,
    required this.content,
    required this.sharePic,
    required this.goods,
  });

  factory EditorArticle.fromJson(Map<String, dynamic> json) => EditorArticle(
        id: '${json['id'] ?? ''}',
        name: json['name']?.toString() ?? '',
        avatar: json['avatar']?.toString() ?? '',
        publishTime: json['publish_time']?.toString() ?? '',
        content: json['content']?.toString() ?? '',
        sharePic: (json['share_pic'] as List? ?? const [])
            .map((e) => e.toString())
            .toList(),
        goods: (json['goods'] as List? ?? const [])
            .map((e) => EditorGoods.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}

///小编推荐文章分类
const kEditorCategories = <(int, String)>[
  (0, '精选'),
  (11, '吃货福利'),
  (12, '日用百货'),
  (13, '个护美妆'),
  (14, '母婴亲子'),
];

///大淘客CMS小编推荐文章列表
///服务端 /cms-articles 转发 cmscg.dataoke.com/cms-v2/articles, data 为原文JSON字符串
class MyNewApiByEditorArticles extends MyBaseApi<List<EditorArticle>> {
  MyNewApiByEditorArticles() : super('/tkapi/api/v1/dtk/apis/cms-articles');

  @override
  List<EditorArticle> covertToModel(DartTypeModel data, RequestParams param) {
    var raw = jsonFieldOf(data, 'data');
    if (raw is String && raw.isNotEmpty) {
      raw = jsonDecode(raw);
    }
    //结构: data = {code,msg,data:{total,page,page_size,data:[文章...]}}
    dynamic inner = raw is Map ? raw['data'] : raw;
    if (inner is Map) inner = inner['data'];
    final list = (inner as List? ?? const []);
    return List<EditorArticle>.from(
        list.map((e) => EditorArticle.fromJson(Map<String, dynamic>.from(e))));
  }
}

/// ==== 线报中心(实时线报 v5.0.0) ====

///线报展示素材,type=1 文案 / type=2 图片
class XbV5Material {
  final String content;
  final int type;

  const XbV5Material({required this.content, required this.type});

  factory XbV5Material.fromJson(dynamic json) => XbV5Material(
        content: json['content']?.toString() ?? '',
        type: int.tryParse('${json['type'] ?? 0}') ?? 0,
      );
}

///线报条目(服务端 /speider 升级 v5.0.0 后返回)
class XbV5Item {
  final String title;
  final String pic;
  final String createTime;
  final String productId;
  final double price;
  final String groupName;
  final String headImg;
  final List<XbV5Material> materialShow;

  ///线报唯一 id(服务端 /speider 透传)
  final int id;

  const XbV5Item({
    required this.title,
    required this.pic,
    required this.createTime,
    required this.productId,
    required this.price,
    required this.groupName,
    required this.headImg,
    required this.materialShow,
    this.id = 0,
  });

  factory XbV5Item.fromJson(dynamic json) {
    final j = json is Map<String, dynamic> ? json : const {};
    return XbV5Item(
      title: j['title']?.toString() ?? '',
      pic: j['pic']?.toString() ?? '',
      createTime: j['createTime']?.toString() ?? '',
      productId: j['productId']?.toString() ?? '',
      price: (j['price'] as num?)?.toDouble() ?? 0,
      groupName: j['groupName']?.toString() ?? '',
      headImg: j['headImg']?.toString() ?? '',
      materialShow: List<XbV5Material>.from(
          (j['materialShow'] as List? ?? const []).map(XbV5Material.fromJson)),
      id: int.tryParse('${j['id'] ?? ''}') ?? 0,
    );
  }

  ///去重键:优先线报 id,退回 productId+时间
  String get uniqueKey => id > 0 ? 'id$id' : '$productId|$createTime';

  ///展示文案:优先取第一段种草文案(materialShow type=1),没有就退回 title
  ///顺带清掉"[淘宝请转链]"这类占位符,让文案更干净
  String get showText {
    String clean(String s) =>
        s.replaceAll('[淘宝请转链]', '').replaceAll(RegExp(r'\s+'), ' ').trim();
    for (final m in materialShow) {
      if (m.type == 1) {
        final t = clean(m.content);
        if (t.isNotEmpty) return t;
      }
    }
    return clean(title);
  }
}

///大淘客实时线报(v5.0.0)
class MyNewApiByXianbaoV5 extends MyBaseApi<List<XbV5Item>> {
  MyNewApiByXianbaoV5() : super('/tkapi/api/v1/dtk/apis/speider');

  @override
  List<XbV5Item> covertToModel(DartTypeModel data, RequestParams param) {
    final json = jsonFieldOf(data, 'data');
    if (json is! Map<String, dynamic>) return const [];
    final list = (json['list'] as List? ?? const []);
    return list
        .map(XbV5Item.fromJson)
        .where((e) => e.showText.isNotEmpty)
        .toList();
  }
}

///大淘客CMS商品详情(运营站模板站同源接口)。
///actualPrice 是含平台促销(如超级立减)的最终到手价,比 openapi product-detail-all
///的券后价(只算券)更低更准——详情页用它比价取低,让 App 价格和官网一致。
class MyNewApiByCmsGoodsDetails extends MyBaseApi<Product> {
  MyNewApiByCmsGoodsDetails()
      : super('/tkapi/api/v1/dtk/apis/cms-goods-details',
            httpMethod: HttpMethod.get);

  ///按商品数字ID(或加密goodsSign)静默拉取,失败返回 null 不影响主流程。
  static Future<Product?> fetch(String goodsId) async {
    if (goodsId.trim().isEmpty) return null;
    try {
      return await MyNewApiByCmsGoodsDetails().request(RequestParams(
        showDefaultLoading: false,
        showErrorMsg: false,
        data: <String, dynamic>{'id': goodsId.trim()},
      ));
    } catch (_) {
      return null;
    }
  }

  @override
  Product covertToModel(DartTypeModel data, RequestParams param) {
    final raw = jsonFieldOf(data, 'data');
    final value = raw is String ? jsonDecode(raw) : raw;
    if (value is! Map) {
      throw const BaseApiException.businessException(message: '获取CMS详情失败');
    }
    return Product.fromJson(Map<String, dynamic>.from(value));
  }
}

/// ==== 好单库实时线报(底栏"优惠线报"数据源) ====

///好单库线报条目(服务端 /api/hdk/xianbao 转发 wire_report)
class HdkXianbaoItem {
  final String content; //线报文案(可能多行/含链接)
  final String image; //商品图
  final String url; //推广链接
  final String label; //来源分类,如"京东线报"
  final int source; //来源平台
  final String createTime; //yyyy-MM-dd HH:mm:ss
  final String wireId; //线报唯一id
  final int isSuper; //是否超级线报
  final int platformNum; //平台编号:1淘宝 2京东 3旅行/飞猪(服务端透传)

  ///转链来源:'hdk'=好单库(默认),'dtk'=大淘客。
  ///大淘客线报适配进来时设为 dtk,服务端 convert 严格按来源分发、互不回退。
  final String linkSource;

  const HdkXianbaoItem({
    required this.content,
    required this.image,
    required this.url,
    required this.label,
    required this.source,
    required this.createTime,
    required this.wireId,
    this.isSuper = 0,
    this.platformNum = 0,
    this.linkSource = 'hdk',
  });

  factory HdkXianbaoItem.fromJson(dynamic json) {
    final j = json is Map<String, dynamic> ? json : const {};
    return HdkXianbaoItem(
      content: j['content']?.toString() ?? '',
      image: j['image']?.toString() ?? '',
      url: j['url']?.toString() ?? '',
      label: j['label']?.toString() ?? '',
      source: int.tryParse('${j['source'] ?? 0}') ?? 0,
      createTime: j['create_time']?.toString() ?? '',
      wireId: j['wire_id']?.toString() ?? '',
      isSuper: int.tryParse('${j['is_super'] ?? 0}') ?? 0,
      platformNum: int.tryParse('${j['platform'] ?? 0}') ?? 0,
    );
  }

  ///去重键
  String get uniqueKey => wireId.isNotEmpty ? 'w$wireId' : '$url|$createTime';

  ///展示文案:好单库返回的是字面"\n",换成真换行,完整保留原文(含链接)
  String get showText => content.replaceAll('\\n', '\n').trim();

  ///服务端内部转链标记(@@HDK_ITEM:动态商品ID@@):只用于生成"马上抢"按钮,
  ///任何位置都不能原样展示给用户(兼容冒号/点号两种历史写法)
  static final RegExp _itemTagRe = RegExp(r'@@HDK_ITEM[:.]([^@\s]+)@@');
  static final RegExp _urlRe = RegExp(r'https?://\S+');

  ///首页滚动公告用的一行纯文案:剥离内部转链标记与链接,合并换行为空格
  String get headline => showText
      .replaceAll(_itemTagRe, '')
      .replaceAll(_urlRe, '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  ///按行解析文案(还原好单库CMS站排版):
  ///含链接的行转成"马上抢"按钮;服务端标记(@@HDK_ITEM:动态ID@@)转成按itemid转链的"马上抢";
  ///标记无论独占一行还是被拼在正文后面都会被剥离,绝不会出现在文案里
  ///其余为普通文本行
  List<({String text, List<String> urls, List<String> itemIds})>
      get contentLines {
    final out = <({String text, List<String> urls, List<String> itemIds})>[];
    for (final line in showText.split('\n')) {
      final itemIds = _itemTagRe
          .allMatches(line)
          .map((m) => m.group(1)?.trim() ?? '')
          .where((id) => id.isNotEmpty)
          .toList();
      final rest = line.replaceAll(_itemTagRe, '');
      final urls = _urlRe.allMatches(rest).map((m) => m.group(0)!).toList();
      final text = rest.replaceAll(_urlRe, '').trim();
      if (text.isEmpty && urls.isEmpty && itemIds.isEmpty) continue;
      out.add((text: text, urls: urls, itemIds: itemIds));
    }
    return out;
  }

  ///复制用文案:完整原文但剥离服务端内部转链标记(保留可分享的推广链接)
  String get copyText => showText
      .replaceAll(_itemTagRe, '')
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .join('\n')
      .trim();

  ///带推广链接的复制文案:
  ///把每个 @@HDK_ITEM:动态ID@@ 标记经服务端转链换成真实推广链接(绑定自己PID),
  ///这样复制出去的文字里就带可下单的链接;明文链接本身已保留,无需处理。
  ///转链失败时该标记降级删除,不影响其余文案。
  Future<String> get copyTextWithLinks async {
    var text = showText;
    final ids = _itemTagRe
        .allMatches(text)
        .map((m) => m.group(1)?.trim() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    for (final id in ids) {
      var link = '';
      try {
        final r = await MyNewApiByHdkConvert()
            .request(R(showDefaultLoading: false, data: {
          'itemid': id,
          'source': linkSource,
        }));
        // 用户要官方短链 s.click.taobao.com/xxx(大淘客 get-privilege-link 的 shortUrl)：
        // 首选官方短链(清爽、可唤起淘宝),其次券后链接(url)、itemUrl、淘口令(tkl),
        // 自建短链(520596.xyz/s/xxx)排最后兜底。
        // 全部来自同一 goodsId + 同一 PID,佣金归属不变。
        link = r.dtkShortUrl.isNotEmpty
            ? r.dtkShortUrl
            : (r.url.isNotEmpty
                ? r.url
                : (r.itemUrl.isNotEmpty
                    ? r.itemUrl
                    : (r.tkl.isNotEmpty ? r.tkl : r.shortUrl)));
      } catch (_) {
        link = '';
      }
      final tag = '@@HDK_ITEM:$id@@';
      // 兼容历史写法 @@HDK_ITEM.id@@
      final tagAlt = '@@HDK_ITEM.$id@@';
      final replacement = link.isNotEmpty ? '\n$link' : '';
      text = text.replaceAll(tag, replacement).replaceAll(tagAlt, replacement);
    }
    return text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .join('\n')
        .trim();
  }

  ///来源昵称:去掉"（消息量大）"等括号说明
  String get labelText {
    final parts = label.split(RegExp(r'[,，]'));
    final last = parts.isNotEmpty ? parts.last.trim() : label.trim();
    return last.replaceAll(RegExp(r'（[^）]*）'), '').trim();
  }

  ///平台类型:platformNum 1=淘宝 2=京东 3=飞猪/旅行;无编号时按来源标签判断
  String get platform {
    if (platformNum == 1) return 'tb';
    if (platformNum == 2) return 'jd';
    if (platformNum == 3) return 'fly';
    if (label.contains('京东') || label.contains('京')) return 'jd';
    if (label.contains('飞猪') || label.contains('旅行')) return 'fly';
    if (label.contains('淘')) return 'tb';
    if (label.contains('拼多多') || label.contains('拼')) return 'pdd';
    return 'other';
  }

  ///平台头像底色
  Color get platformColor => switch (platform) {
        'jd' => const Color(0xFFE2231A), //京东红
        'tb' => const Color(0xFFFF6A00), //淘宝橙
        'fly' => const Color(0xFFFF9500), //飞猪橙黄
        'pdd' => const Color(0xFFE02E24), //拼多多红
        _ => const Color(0xFF4A90D9), //默认蓝
      };

  ///平台头像字符
  String get platformAvatar => switch (platform) {
        'jd' => '京',
        'tb' => '淘',
        'fly' => '飞',
        'pdd' => '拼',
        _ => '线',
      };

  ///'yyyy-MM-dd HH:mm:ss' → 'MM-dd HH:mm'
  String get timeText {
    final m = RegExp(r'\d{2}-\d{2} \d{2}:\d{2}').firstMatch(createTime);
    return m?.group(0) ?? createTime;
  }
}

///好单库线报列表(服务端 /api/hdk/xianbao?min_id=1)
///外层 Result.data 为服务端转换后的 JSON 字符串,内层 {code,msg,min_id,data:[线报...]}
///min_id 为官方翻页游标(页号式:2,3,4...),请求下一页时回传
class MyNewApiByHdkXianbao extends MyBaseApi<List<HdkXianbaoItem>> {
  MyNewApiByHdkXianbao() : super('/api/hdk/xianbao');

  ///最近一次请求返回的官方翻页游标(请求下一页时作为 min_id 传入)
  int lastMinId = 1;

  @override
  List<HdkXianbaoItem> covertToModel(DartTypeModel data, RequestParams param) {
    var raw = jsonFieldOf(data, 'data');
    if (raw is String && raw.isNotEmpty) {
      raw = jsonDecode(raw);
    }
    if (raw is! Map) return const [];
    lastMinId = int.tryParse('${raw['min_id'] ?? 1}') ?? 1;
    final list = (raw['data'] as List? ?? const []);
    return List<HdkXianbaoItem>.from(
        list.map(HdkXianbaoItem.fromJson).where((e) => e.showText.isNotEmpty));
  }
}

///好单库线报分类(v3 weal_category,服务端 /api/hdk/weal-category 转发)
class HdkWealCategory {
  final String name; //分类名,如"飞猪旅行"
  final String categoryId; //分类id,如 10367(线报接口 label_id 参数)

  const HdkWealCategory({required this.name, required this.categoryId});

  factory HdkWealCategory.fromJson(dynamic json) {
    final j = json is Map<String, dynamic> ? json : const {};
    return HdkWealCategory(
      name: j['name']?.toString() ?? '',
      categoryId: j['category_id']?.toString() ?? '',
    );
  }
}

///好单库线报分类列表(服务端 /api/hdk/weal-category,外层 Result.data 为上游JSON字符串)
class MyNewApiByHdkWealCategory extends MyBaseApi<List<HdkWealCategory>> {
  MyNewApiByHdkWealCategory() : super('/api/hdk/weal-category');

  @override
  List<HdkWealCategory> covertToModel(DartTypeModel data, RequestParams param) {
    var raw = jsonFieldOf(data, 'data');
    if (raw is String && raw.isNotEmpty) {
      raw = jsonDecode(raw);
    }
    final list = raw is List ? raw : (raw is Map ? raw['data'] as List? : null);
    if (list == null) return const [];
    return List<HdkWealCategory>.from(list.map(HdkWealCategory.fromJson));
  }
}

/// ==== 好单库CMS发现/精选商品(底栏"小编推荐"数据源) ====

///CMS精选商品条目(服务端 /api/hdk/find 转发 discover/choicenessItemList)
class HdkFindItem {
  final String itemid; //商品唯一id
  final String title; //商品标题
  final String content; //种草文案(含 $emoji表情[n]$ 占位与 \r\n)
  final List<String> images; //九宫格图列表(itempics,空则退回itempic)
  final String jumpUrl; //跳转链接(优先couponurl)
  final double endPrice; //券后价
  final double price; //原价
  final double coupon; //券额
  final String sale; //已售
  final String publishTime; //发布时间戳(秒)

  const HdkFindItem({
    required this.itemid,
    required this.title,
    required this.content,
    required this.images,
    required this.jumpUrl,
    required this.endPrice,
    required this.price,
    required this.coupon,
    required this.sale,
    required this.publishTime,
  });

  ///本地缓存序列化(冷启动秒显,字段与构造一一对应)
  Map<String, dynamic> toJson() => {
        'itemid': itemid,
        'title': title,
        'content': content,
        'itempics': images,
        'couponurl': jumpUrl,
        'itemendprice': endPrice,
        'itemprice': price,
        'couponmoney': coupon,
        'itemsale': sale,
        'show_time': publishTime,
      };

  factory HdkFindItem.fromJson(dynamic json) {
    final j = json is Map<String, dynamic> ? json : const {};
    //九宫格图: 过滤已失效图床(assets.efengqing.com 域名已无法解析,全量死图)
    final imgs = (j['itempics'] as List? ?? const [])
        .map((e) => e.toString())
        .where((e) => e.isNotEmpty && !e.contains('efengqing.com'))
        .toList();
    //死图兜底: 用商品淘宝主图(taobao_image)补齐,同样过滤失效图床
    if (imgs.isEmpty) {
      final tb = (j['taobao_image'] as List? ?? const [])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty && !e.contains('efengqing.com'))
          .toList();
      imgs.addAll(tb);
    }
    final pic = j['itempic']?.toString() ?? '';
    final ts = int.tryParse('${j['show_time'] ?? ''}') ??
        int.tryParse('${j['add_time'] ?? ''}') ??
        0;
    return HdkFindItem(
      itemid: j['itemid']?.toString() ?? '',
      title: j['title']?.toString() ?? '',
      content: j['content']?.toString() ?? '',
      images: imgs.isNotEmpty ? imgs : (pic.isNotEmpty ? [pic] : const []),
      jumpUrl: (j['couponurl']?.toString() ?? '').isNotEmpty
          ? j['couponurl'].toString()
          : j['itemurl']?.toString() ?? '',
      endPrice: (double.tryParse('${j['itemendprice'] ?? ''}') ?? 0),
      price: (double.tryParse('${j['itemprice'] ?? ''}') ?? 0),
      coupon: (double.tryParse('${j['couponmoney'] ?? ''}') ?? 0),
      sale: j['itemsale']?.toString() ?? '',
      publishTime: '$ts',
    );
  }

  ///去重键
  String get uniqueKey =>
      itemid.isNotEmpty ? 'i$itemid' : '$title|$publishTime';

  ///展示文案:$emoji表情[n]$占位换成空格,\r\n 换成真换行
  String get showText {
    final cleaned = content
        .replaceAll(RegExp(r'\$emoji表情\[\d+\]\$'), ' ')
        .replaceAll('\r\n', '\n')
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .join('\n');
    return cleaned.trim();
  }

  ///'x分钟前发布' 相对时间
  String get timeText {
    final ts = int.tryParse(publishTime) ?? 0;
    if (ts <= 0) return '';
    final diff = DateTime.now().millisecondsSinceEpoch ~/ 1000 - ts;
    if (diff < 300) return '刚刚发布';
    if (diff < 3600) return '${diff ~/ 60}分钟前发布';
    if (diff < 86400) return '${diff ~/ 3600}小时前发布';
    if (diff < 86400 * 30) return '${diff ~/ 86400}天前发布';
    return '${DateTime.fromMillisecondsSinceEpoch(ts * 1000).month}-${DateTime.fromMillisecondsSinceEpoch(ts * 1000).day}发布';
  }
}

///精选商品分页结果(items + 下一页游标)
class HdkFindPage {
  final List<HdkFindItem> items;
  final int nextMinId; //上游返回的 data.min_id,作为下一页游标

  const HdkFindPage({required this.items, required this.nextMinId});
}

///好单库CMS精选商品列表(服务端 /api/hdk/find?item_type=0&min_id=1)
///外层 Result.data 为 CMS 原文 JSON 字符串,内层 data:{items:[...],min_id,classify}
class MyNewApiByHdkFind extends MyBaseApi<HdkFindPage> {
  MyNewApiByHdkFind() : super('/api/hdk/find');

  @override
  HdkFindPage covertToModel(DartTypeModel data, RequestParams param) {
    var raw = jsonFieldOf(data, 'data');
    if (raw is String && raw.isNotEmpty) {
      raw = jsonDecode(raw);
    }
    final inner = raw is Map ? raw['data'] : null;
    if (inner is! Map) return const HdkFindPage(items: [], nextMinId: 1);
    final items = (inner['items'] as List? ?? const [])
        .map(HdkFindItem.fromJson)
        .where((e) => e.showText.isNotEmpty || e.images.isNotEmpty)
        .toList();
    final nextMinId = int.tryParse('${inner['min_id'] ?? ''}') ?? 1;
    return HdkFindPage(items: items, nextMinId: nextMinId);
  }
}

///营销精选商品(大家都在领):服务端 /choice-goods 透传大淘客 /api/goods/search?choice=1

///好货专场内单个商品(discover/subjectHot 的 item_data 条目)
class HdkSubjectGoods {
  final String itemid; //商品唯一id
  final String title; //商品短标题
  final String pic; //商品图
  final double endPrice; //券后价
  final double price; //原价
  final double coupon; //券额
  final String couponUrl; //券链/推广链接
  final String sale; //已售

  const HdkSubjectGoods({
    required this.itemid,
    required this.title,
    required this.pic,
    required this.endPrice,
    required this.price,
    required this.coupon,
    required this.couponUrl,
    required this.sale,
  });

  Map<String, dynamic> toJson() => {
        'itemid': itemid,
        'itemshorttitle': title,
        'itempic': pic,
        'itemendprice': endPrice,
        'itemprice': price,
        'couponmoney': coupon,
        'couponurl': couponUrl,
        'itemsale': sale,
      };

  factory HdkSubjectGoods.fromJson(dynamic json) {
    final j = json is Map<String, dynamic> ? json : const {};
    return HdkSubjectGoods(
      itemid: j['itemid']?.toString() ?? '',
      title: (j['itemshorttitle']?.toString() ?? '').isNotEmpty
          ? j['itemshorttitle'].toString()
          : j['itemtitle']?.toString() ?? '',
      pic: j['itempic']?.toString() ?? '',
      endPrice: double.tryParse('${j['itemendprice'] ?? ''}') ?? 0,
      price: double.tryParse('${j['itemprice'] ?? ''}') ?? 0,
      coupon: double.tryParse('${j['couponmoney'] ?? ''}') ?? 0,
      couponUrl: j['couponurl']?.toString() ?? '',
      sale: j['itemsale']?.toString() ?? '',
    );
  }
}

///好货专场(发布者卡片):名称+logo头像+文案+一组商品
class HdkSubject {
  final String subjectId; //专场id
  final String name; //发布者名称(如 多件多折/品牌好货)
  final String avatar; //发布者logo图(app_hot_image)
  final String content; //文案(含 $emoji表情[n]$ 占位)
  final String publishTime; //发布时间戳(秒,addtime)
  final List<HdkSubjectGoods> goods; //专场内商品(最多9个)

  const HdkSubject({
    required this.subjectId,
    required this.name,
    required this.avatar,
    required this.content,
    required this.publishTime,
    required this.goods,
  });

  Map<String, dynamic> toJson() => {
        'subject_id': subjectId,
        'name': name,
        'app_hot_image': avatar,
        'content': content,
        'addtime': publishTime,
        'item_data': goods.map((e) => e.toJson()).toList(),
      };

  factory HdkSubject.fromJson(dynamic json) {
    final j = json is Map<String, dynamic> ? json : const {};
    final goods = (j['item_data'] as List? ?? const [])
        .map(HdkSubjectGoods.fromJson)
        .toList();
    return HdkSubject(
      subjectId: j['subject_id']?.toString() ?? '',
      name: j['name']?.toString() ?? '',
      avatar: j['app_hot_image']?.toString() ?? '',
      content: j['content']?.toString() ?? '',
      publishTime: j['addtime']?.toString() ?? '',
      goods: goods,
    );
  }

  ///去重键
  String get uniqueKey => subjectId.isNotEmpty ? 's$subjectId' : name;

  ///展示文案:$emoji表情[n]$占位换成空格
  String get showText => content
      .replaceAll(RegExp(r'\$emoji表情\[\d+\]\$'), ' ')
      .replaceAll('\r\n', '\n')
      .trim();

  ///'x小时前发布' 相对时间
  String get timeText {
    final ts = int.tryParse(publishTime) ?? 0;
    if (ts <= 0) return '';
    final diff = DateTime.now().millisecondsSinceEpoch ~/ 1000 - ts;
    if (diff < 300) return '刚刚发布';
    if (diff < 3600) return '${diff ~/ 60}分钟前发布';
    if (diff < 86400) return '${diff ~/ 3600}小时前发布';
    if (diff < 86400 * 30) return '${diff ~/ 86400}天前发布';
    return '${DateTime.fromMillisecondsSinceEpoch(ts * 1000).month}-${DateTime.fromMillisecondsSinceEpoch(ts * 1000).day}发布';
  }
}

///好货专场分页结果(subject_info + 下一页游标)
class HdkSubjectPage {
  final List<HdkSubject> subjects;
  final int nextMinId; //上游返回的 data.min_id,作为下一页游标

  const HdkSubjectPage({required this.subjects, required this.nextMinId});
}

///好单库CMS好货专场列表(服务端 /api/hdk/subject?min_id=1)
///外层 Result.data 为 CMS 原文 JSON 字符串,内层 data:{subject_info:[...],min_id}
class MyNewApiByHdkSubject extends MyBaseApi<HdkSubjectPage> {
  MyNewApiByHdkSubject() : super('/api/hdk/subject');

  @override
  HdkSubjectPage covertToModel(DartTypeModel data, RequestParams param) {
    var raw = jsonFieldOf(data, 'data');
    if (raw is String && raw.isNotEmpty) {
      raw = jsonDecode(raw);
    }
    final inner = raw is Map ? raw['data'] : null;
    if (inner is! Map) return const HdkSubjectPage(subjects: [], nextMinId: 1);
    final subjects = (inner['subject_info'] as List? ?? const [])
        .map(HdkSubject.fromJson)
        .where((e) => e.goods.isNotEmpty || e.showText.isNotEmpty)
        .toList();
    final nextMinId = int.tryParse('${inner['min_id'] ?? ''}') ?? 1;
    return HdkSubjectPage(subjects: subjects, nextMinId: nextMinId);
  }
}

///data 为上游原文 JSON 字符串,内层 {code,data:{list:[...]}}
class MyNewApiByChoiceGoods extends MyBaseApi<List<Product>> {
  MyNewApiByChoiceGoods() : super('/tkapi/api/v1/dtk/apis/choice-goods');

  @override
  List<Product> covertToModel(DartTypeModel data, RequestParams param) {
    var raw = jsonFieldOf(data, 'data');
    if (raw is String && raw.isNotEmpty) {
      raw = jsonDecode(raw);
    }
    //上游原文:{brandList:[],list:[...],pageId,totalNum};兼容 data 包装层
    dynamic inner = raw;
    if (inner is Map && inner['list'] is! List && inner['data'] is Map) {
      inner = inner['data'];
    }
    if (inner is Map) inner = inner['list'];
    final list = (inner as List? ?? const []);
    return List<Product>.from(list.map(Product.fromJson));
  }
}

///好单库链接转链(服务端 /api/hdk/convert?url=&itemid=&relationId=)
///淘宝链接走好单库ratesurl(用户好单库后台绑定的淘宝联盟PID),返回转链后链接字符串
///好单库转链结果:url=推广链接;itemUrl=淘宝客s.click短链(移动端可换 taobao:// scheme 唤起淘宝App);
///tkl=淘口令(可能为空)
class HdkConvertResult {
  final String url;
  final String itemUrl;
  final String tkl;

  ///自建短链：/s/{code} 302 跳到长链，佣金PID不变，用于复制文案
  final String shortUrl;

  ///大淘客官方短链 s.click.taobao.com/xxx（get-privilege-link 的 shortUrl），复制文案首选
  final String dtkShortUrl;

  ///实际转链链路:haodanku-v3 / haodanku-jd / dataoke-privilege / dataoke-parse / original
  final String via;

  ///转链绑定的推广位PID
  final String pid;

  const HdkConvertResult({
    this.url = '',
    this.itemUrl = '',
    this.tkl = '',
    this.shortUrl = '',
    this.dtkShortUrl = '',
    this.via = '',
    this.pid = '',
  });

  factory HdkConvertResult.fromJson(dynamic json) {
    final j = json is Map ? json : const {};
    return HdkConvertResult(
      url: j['url']?.toString() ?? '',
      itemUrl: j['itemUrl']?.toString() ?? '',
      tkl: j['tkl']?.toString() ?? '',
      shortUrl: j['shortUrl']?.toString() ?? '',
      dtkShortUrl: j['dtkShortUrl']?.toString() ?? '',
      via: j['via']?.toString() ?? '',
      pid: j['pid']?.toString() ?? '',
    );
  }
}

class MyNewApiByHdkConvert extends MyBaseApi<HdkConvertResult> {
  MyNewApiByHdkConvert() : super('/api/hdk/convert');

  @override
  HdkConvertResult covertToModel(DartTypeModel data, RequestParams param) {
    final raw = jsonFieldOf(data, 'data');
    return HdkConvertResult.fromJson(raw);
  }
}

/// 把跨平台商品原始链接走服务端转链,拿到真实推广链接。
/// 京东好单库返回的 skuid 是加密串,直接拼 item.jd.com/{id}.html 会跳"链接失效"页,
/// 必须先用本函数转链(走 /api/hdk/convert)拿到 u.jd.com 短链才能正常打开。
/// 返回空字符串表示转链失败,调用方自行兜底。
Future<String> convertCrossPlatformLink(String originalUrl,
    {String convertKey = ''}) async {
  final r =
      await convertCrossPlatformLinkResult(originalUrl, convertKey: convertKey);
  return r.url;
}

/// 转链完整结果:调用方可根据 [via] != 'original' && [pid] 非空判断是否真正绑定了用户 PID。
/// 用于「佣金保障」场景:转不成就不要用这条链接,改用标题搜用户自己的联盟商品。
Future<HdkConvertResult> convertCrossPlatformLinkResult(String originalUrl,
    {String convertKey = ''}) async {
  try {
    return await MyNewApiByHdkConvert().request(
      RequestParams(showDefaultLoading: false, data: {
        'url': originalUrl,
        'source': 'hdk',
        if (convertKey.isNotEmpty) 'itemid': convertKey,
      }),
    );
  } catch (_) {
    return const HdkConvertResult();
  }
}

///Product 里声明为 num 的字段集合。
///大淘客部分接口(细分榜/店铺商品等)与商品主接口格式不一致:
///部分数值字段(如 id)返回字符串,直接用 Product.fromJson 解析会抛
///type 'String' is not a subtype of 'num',解析前需把这类字段修正为数值。
///注意只按字段名精确转换,sellerId/couponConditions 等 String 字段即使值是数字也保持字符串。
const _productNumFields = {
  'tbcid',
  'shipPercent',
  'freeshipRemoteDistrict',
  'yunfeixian',
  'goldSellers',
  'haitao',
  'discounts',
  'serviceScore',
  'id',
  'brand',
  'subdivisionId',
  'dsrScore',
  'dailySales',
  'shopLevel',
  'couponTotalNum',
  'descScore',
  'shipScore',
  'couponReceiveNum',
  'shopType',
  'cid',
  'commissionRate',
  'originalPrice',
  'actualPrice',
  'quanMLink',
  'monthSales',
  'subdivisionRank',
  'hzQuanOver',
  'isSubdivision',
  'directCommissionType',
  'servicePercent',
  'commissionType',
  'directCommission',
  'twoHoursSales',
  'dsrPercent',
  'estimateAmount',
  'couponPrice',
  'activityType',
  'hotPush',
};

///把 map 中「声明为 num 但值是字符串」的字段修正为数值
Map<String, dynamic> normalizeProductNumFields(Map<dynamic, dynamic> item) {
  final m = Map<String, dynamic>.from(item);
  for (final key in m.keys.toList()) {
    final v = m[key];
    if (v is String && _productNumFields.contains(key)) {
      m[key] = num.tryParse(v) ?? 0;
    }
  }
  return m;
}

///细分榜/店铺商品等接口通用的商品列表解析:
///服务端把大淘客 data 以 JSON 字符串回传,先解码,再修正数值字段后转 Product
List<Product> parseDtkProductList(DartTypeModel data) {
  dynamic j = jsonFieldOf(data, 'data');
  if (j is String && j.isNotEmpty) j = jsonDecode(j);
  final list = j is List ? j : (j is Map ? (j['list'] ?? j['data']) : null);
  if (list is List && list.isNotEmpty) {
    return List<Product>.from(list.map(
        (e) => Product.fromJson(e is Map ? normalizeProductNumFields(e) : e)));
  }
  return [];
}

///细分类目榜(大淘客 api/subdivision/get-rank-list,前20名):
///返回某细分类目销量榜前20名商品,用于详情页疯抢榜「查看」跳转
class MyNewApiBySubdivisionRank extends MyBaseApi<List<Product>> {
  MyNewApiBySubdivisionRank()
      : super('/tkapi/api/v1/dtk/apis/subdivision-goods');

  @override
  List<Product> covertToModel(DartTypeModel data, RequestParams param) {
    return parseDtkProductList(data);
  }
}

///店铺商品列表(大淘客 api/goods/list-by-shop):
///返回某店铺的推广商品(分页),用于应用内「商家店铺」页
class MyNewApiByShopGoods extends MyBaseApi<List<Product>> {
  MyNewApiByShopGoods() : super('/tkapi/api/v1/dtk/apis/shop-goods');

  @override
  List<Product> covertToModel(DartTypeModel data, RequestParams param) {
    return parseDtkProductList(data);
  }
}

///店铺转链结果(大淘客 api/dels/shop/convert):推广链接 + 淘口令
///注意:大淘客该接口返回字段为 shopLinks / longTpwd / tpwd,不是 content / shortUrl
class ShopConvertResult {
  ///店铺推广链接(https://s.click.taobao.com/...),可直接唤起淘宝并归单
  final String shopLinks;

  ///长淘口令(含 tb.cn 短链),无推广链接时复制后唤起淘宝
  final String longTpwd;

  ///短淘口令(￥xxx￥)
  final String tpwd;

  const ShopConvertResult(
      {this.shopLinks = '', this.longTpwd = '', this.tpwd = ''});

  factory ShopConvertResult.fromJson(dynamic json) {
    final j = json is Map ? json : const {};
    return ShopConvertResult(
      shopLinks: j['shopLinks']?.toString() ?? '',
      longTpwd: j['longTpwd']?.toString() ?? '',
      tpwd: j['tpwd']?.toString() ?? '',
    );
  }
}

class MyNewApiByShopConvert extends MyBaseApi<ShopConvertResult> {
  MyNewApiByShopConvert() : super('/tkapi/api/v1/dtk/apis/shop-convert');

  @override
  ShopConvertResult covertToModel(DartTypeModel data, RequestParams param) {
    dynamic raw = jsonFieldOf(data, 'data');
    if (raw is String && raw.isNotEmpty) raw = jsonDecode(raw);
    return ShopConvertResult.fromJson(raw);
  }
}
