part of 'part.dart';

/// 聚推客 wap 落地页首页聚合数据（服务端 /api/jutuike/wap/home 下发）
class JutuikWapHome {
  final List<JutuikNavItem> swiper;
  final Map<String, String> categories;
  final List<List<JutuikNavItem>> groups;
  final List<JutuikCard> cards;
  final List<JutuikBottom> bottomBar;

  const JutuikWapHome({
    this.swiper = const [],
    this.categories = const {},
    this.groups = const [],
    this.cards = const [],
    this.bottomBar = const [],
  });

  static const empty = JutuikWapHome();
}

/// 轮播 / 宫格入口（name, act_id, tips, images, type）
class JutuikNavItem {
  final String name;
  final String actId;
  final String tips;
  final String images;
  final String type;

  const JutuikNavItem({
    this.name = '',
    this.actId = '',
    this.tips = '',
    this.images = '',
    this.type = '',
  });

  factory JutuikNavItem.fromJson(dynamic json) {
    final m = json is Map ? json : const {};
    return JutuikNavItem(
      name: m['name']?.toString() ?? '',
      actId: m['act_id']?.toString() ?? '',
      tips: m['tips']?.toString() ?? '',
      images: m['images']?.toString() ?? '',
      type: m['type']?.toString() ?? '',
    );
  }

  bool get isValid => actId.isNotEmpty || images.isNotEmpty;
}

/// 活动卡（act_id, img, type）
class JutuikCard {
  final String actId;
  final String img;
  final String type;

  const JutuikCard({this.actId = '', this.img = '', this.type = ''});

  factory JutuikCard.fromJson(dynamic json) {
    final m = json is Map ? json : const {};
    return JutuikCard(
      actId: m['act_id']?.toString() ?? '',
      img: m['img']?.toString() ?? '',
      type: m['type']?.toString() ?? '',
    );
  }

  bool get isValid => img.isNotEmpty;
}

/// 底部导航（title, source, images, images_active）
class JutuikBottom {
  final String title;
  final String source;
  final String images;
  final String imagesActive;
  /// 频道页落地页地址（images_bg），点 tab 时用它打开真实页面
  final String imagesBg;

  const JutuikBottom({
    this.title = '',
    this.source = '',
    this.images = '',
    this.imagesActive = '',
    this.imagesBg = '',
  });

  factory JutuikBottom.fromJson(dynamic json) {
    final m = json is Map ? json : const {};
    return JutuikBottom(
      title: m['title']?.toString() ?? '',
      source: m['source']?.toString() ?? '',
      images: m['images']?.toString() ?? '',
      imagesActive: m['images_active']?.toString() ?? '',
      imagesBg: _bindOwnCode(m['images_bg']?.toString() ?? ''),
    );
  }

  /// 落地页官方返回的 code 是 wXB8jfky（别人的），换成自己的域名+code 佣金才归自己
  static String _bindOwnCode(String url) => url
      .replaceAll('wxb8jfky.jutuike.cn', 'gczwc12n.jutuike.cn')
      .replaceAll('wXB8jfky', 'gcZwC12n');

  bool get isValid => title.isNotEmpty;
}

/// 影院热映影片
class JutuikMovie {
  final String name;
  final String pic;
  final String grade;
  final String filmId;

  const JutuikMovie({
    this.name = '',
    this.pic = '',
    this.grade = '',
    this.filmId = '',
  });

  factory JutuikMovie.fromJson(dynamic json) {
    final m = json is Map ? json : const {};
    return JutuikMovie(
      name: m['name']?.toString() ?? '',
      pic: m['pic']?.toString() ?? '',
      grade: m['grade']?.toString() ?? '',
      filmId: m['filmId']?.toString() ?? '',
    );
  }

  bool get isValid => name.isNotEmpty;
}

/// 今日必抢商品
class JutuikCoupon {
  final String name;
  final String image;
  final String sellPrice;
  final String originalPrice;
  final String brandName;
  final String discount;

  const JutuikCoupon({
    this.name = '',
    this.image = '',
    this.sellPrice = '',
    this.originalPrice = '',
    this.brandName = '',
    this.discount = '',
  });

  factory JutuikCoupon.fromJson(dynamic json) {
    final m = json is Map ? json : const {};
    final detail = m['couponPackDetail'] is Map ? m['couponPackDetail'] : const {};
    final brand = m['brandInfo'] is Map ? m['brandInfo'] : const {};
    final sell = detail['sellPrice']?.toString() ?? '';
    final origin = detail['originalPrice']?.toString() ?? '';
    String discount = '';
    final s = double.tryParse(sell);
    final o = double.tryParse(origin);
    if (s != null && o != null && o > 0) {
      discount = '${(s / o * 10).toStringAsFixed(1)}折';
    }
    return JutuikCoupon(
      name: detail['name']?.toString() ?? '',
      image: detail['headUrl']?.toString() ?? '',
      sellPrice: sell,
      originalPrice: origin,
      brandName: brand['brandName']?.toString() ?? '',
      discount: discount,
    );
  }

  bool get isValid => name.isNotEmpty;
}

/// 落地页首页聚合 API
class MyJutuikWapHomeApi extends MyBaseApi<JutuikWapHome> {
  MyJutuikWapHomeApi() : super('/api/jutuike/wap/home');

  @override
  JutuikWapHome covertToModel(DartTypeModel data, RequestParams param) {
    final raw = jsonFieldOf(data, 'data');
    if (raw is! Map) return JutuikWapHome.empty;
    final swiper = (raw['swiper'] as List? ?? [])
        .map(JutuikNavItem.fromJson)
        .where((e) => e.isValid)
        .toList();
    final cats = <String, String>{};
    (raw['categories'] as Map? ?? {}).forEach((k, v) {
      cats[k.toString()] = v?.toString() ?? '';
    });
    final groups = (raw['groups'] as List? ?? [])
        .whereType<List>()
        .map((g) => g.map(JutuikNavItem.fromJson).where((e) => e.isValid).toList())
        .toList();
    final cards = (raw['cards'] as List? ?? [])
        .map(JutuikCard.fromJson)
        .where((e) => e.isValid)
        .toList();
    final bars = (raw['bottomBar'] as List? ?? [])
        .map(JutuikBottom.fromJson)
        .where((e) => e.isValid)
        .toList();
    return JutuikWapHome(
      swiper: swiper,
      categories: cats,
      groups: groups,
      cards: cards,
      bottomBar: bars,
    );
  }
}

/// 影院热映 API
class MyJutuikMoviesApi extends MyBaseApi<List<JutuikMovie>> {
  MyJutuikMoviesApi() : super('/api/jutuike/wap/movies');

  @override
  List<JutuikMovie> covertToModel(DartTypeModel data, RequestParams param) {
    final raw = jsonFieldOf(data, 'data');
    if (raw is! List) return const [];
    return raw.map(JutuikMovie.fromJson).where((e) => e.isValid).toList();
  }
}

/// 今日必抢 API
class MyJutuikCouponsApi extends MyBaseApi<List<JutuikCoupon>> {
  MyJutuikCouponsApi() : super('/api/jutuike/wap/coupons');

  @override
  List<JutuikCoupon> covertToModel(DartTypeModel data, RequestParams param) {
    final raw = jsonFieldOf(data, 'data');
    if (raw is! List) return const [];
    return raw.map(JutuikCoupon.fromJson).where((e) => e.isValid).toList();
  }
}

/// 超级红包(大淘客官方活动期内才有)。show=false 时 APP 不显示该模块。
class SuperRedPacket {
  final bool show;
  final String title;
  final String image;
  final String link;
  final String endTime;

  const SuperRedPacket({
    this.show = false,
    this.title = '',
    this.image = '',
    this.link = '',
    this.endTime = '',
  });

  static const empty = SuperRedPacket();

  bool get isValid => show && (image.isNotEmpty || title.isNotEmpty);

  factory SuperRedPacket.fromJson(dynamic json) {
    final m = json is Map ? json : const {};
    return SuperRedPacket(
      show: m['show'] == true,
      title: m['title']?.toString() ?? '',
      image: m['image']?.toString() ?? '',
      link: m['link']?.toString() ?? '',
      endTime: m['endTime']?.toString() ?? '',
    );
  }
}

/// 超级红包 API(大淘客官方活动,活动期内才有数据)
class MySuperRedPacketApi extends MyBaseApi<SuperRedPacket> {
  MySuperRedPacketApi() : super('/api/jutuike/wap/super-red-packet');

  @override
  SuperRedPacket covertToModel(DartTypeModel data, RequestParams param) {
    final raw = jsonFieldOf(data, 'data');
    if (raw is! Map) return SuperRedPacket.empty;
    return SuperRedPacket.fromJson(raw);
  }
}
