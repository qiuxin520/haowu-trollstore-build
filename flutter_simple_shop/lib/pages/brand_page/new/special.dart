part of '../../index.dart';

///品牌特卖(1:1还原好单库CMS参考站 hdkcmsc88 #/special-sale/choicen):
///紫色渐变头部(品牌水印+返回键+标题+描边标签) + 顶部品牌卡横滑
///白色圆角面板(品牌严选|甄选精品|每日更新) + 吸顶分类tab(精选/美食/美妆...)
///精选tab: "限时特卖"品牌专场卡(背景图+logo+标题+标签+倒计时+粉丝数)
///        + 2列商品卡(活动角标+品牌标+已售+券后价+券) + 热销商品流
///分类tab: 品牌分组卡(logo+名称+3列商品)
///商品点击直接转链跳淘宝(hdkOpenUrl,用户自己的好单库apikey)

// ================= 数据模型 =================

class CmsBrandCard {
  final int id; //CMS品牌id,点击进入品牌详情(brandItem/detail)
  final String name;
  final String logo;

  const CmsBrandCard({required this.id, required this.name, required this.logo});

  factory CmsBrandCard.fromJson(Map<String, dynamic> j) => CmsBrandCard(
        id: (j['id'] as num?)?.toInt() ?? 0,
        name: (j['fq_brand_name'] as String?) ?? '',
        logo: (j['brand_logo'] as String?) ?? '',
      );
}

class CmsCategory {
  final int catId;
  final String catName;

  const CmsCategory({required this.catId, required this.catName});

  factory CmsCategory.fromJson(Map<String, dynamic> j) => CmsCategory(
        catId: (j['cat_id'] as num?)?.toInt() ?? 0,
        catName: (j['cat_name'] as String?) ?? '',
      );
}

class CmsGoods {
  final String itemid; //好单库数字商品id(转链用)
  final String title;
  final String pic;
  final double endPrice;
  final double price;
  final double couponMoney;
  final int sale;
  final String couponUrl;
  final String brandName;
  final String activityName;
  final String activityIcon;
  final List<String> labels;

  const CmsGoods({
    required this.itemid,
    required this.title,
    required this.pic,
    required this.endPrice,
    required this.price,
    required this.couponMoney,
    required this.sale,
    required this.couponUrl,
    required this.brandName,
    required this.activityName,
    required this.activityIcon,
    required this.labels,
  });

  factory CmsGoods.fromJson(Map<String, dynamic> j, {String fallbackBrand = ''}) {
    List<String> strList(dynamic v) {
      if (v is List) return v.map((e) => '$e').where((s) => s.isNotEmpty).toList();
      return [];
    }

    String txt(dynamic v) {
      if (v == null) return '';
      final s = '$v'.trim();
      return (s.isEmpty || s == 'null') ? '' : s;
    }

    final act = j['activity_info'];
    //精选/专场返回Map,品牌详情返回List,两种都兼容
    final actMap = act is Map
        ? Map<String, dynamic>.from(act)
        : (act is List && act.isNotEmpty && act.first is Map
            ? Map<String, dynamic>.from(act.first as Map)
            : <String, dynamic>{});
    final actName = txt(actMap['name']);
    final rank = j['rank_label'];
    final rankTitles = <String>[];
    if (rank is String && rank.startsWith('[')) {
      try {
        final arr = jsonDecode(rank) as List;
        rankTitles.addAll(arr.map((e) => '${(Map<String, dynamic>.from(e))['title'] ?? ''}').where((s) => s.isNotEmpty));
      } catch (_) {}
    }
    //好单库"新商品id"(加密串)才能走自己的淘宝联盟PID转链;
    //数字 id 会被联盟策略拒绝(返回空链接),只在拿不到加密id时兜底
    final encId = txt(j['itemid']);
    final encId2 = txt(j['itemid_enc']);
    final numId = txt(j['id']);
    //不同楼层券链接字段名不同,部分专场商品完全没有券链接(靠加密id转链)
    final coupon = [j['couponurl'], j['couponLink'], j['dx_url']]
        .map(txt)
        .firstWhere((s) => s.isNotEmpty, orElse: () => '');
    final pic0 = txt(j['itempic']);
    final title0 = txt(j['itemshorttitle']).isNotEmpty
        ? txt(j['itemshorttitle'])
        : txt(j['itemtitle']);
    return CmsGoods(
      itemid: encId.isNotEmpty ? encId : (encId2.isNotEmpty ? encId2 : numId),
      title: title0.isNotEmpty
          ? title0
          : (actName.isNotEmpty
              ? actName
              : (fallbackBrand.isNotEmpty ? '$fallbackBrand 品牌好货' : '品牌好货')),
      pic: pic0.isNotEmpty ? pic0 : txt(actMap['img']),
      endPrice: double.tryParse('${j['itemendprice']}') ?? 0,
      price: double.tryParse('${j['itemprice']}') ?? 0,
      couponMoney: double.tryParse('${j['couponmoney']}') ?? 0,
      sale: int.tryParse('${j['itemsale']}') ?? 0,
      couponUrl: coupon,
      brandName: txt(j['brand_name']).isNotEmpty ? txt(j['brand_name']) : fallbackBrand,
      activityName: actName,
      activityIcon: txt(actMap['top_icon']),
      labels: [...strList(j['label']), ...rankTitles],
    );
  }
}

class CmsPrefecture {
  final int brandId;
  final String brandName;
  final String backimage;
  final String title;
  final List<String> labels;
  final int endtime; //秒级时间戳
  final String brandLogo;
  final int fans;
  final List<CmsGoods> items;

  const CmsPrefecture({
    required this.brandId,
    required this.brandName,
    required this.backimage,
    required this.title,
    required this.labels,
    required this.endtime,
    required this.brandLogo,
    required this.fans,
    required this.items,
  });

  factory CmsPrefecture.fromJson(Map<String, dynamic> j) => CmsPrefecture(
        brandId: (j['brand_id'] as num?)?.toInt() ?? 0,
        brandName: (j['fq_brand_name'] as String?) ?? '',
        backimage: (j['backimage'] as String?) ?? '',
        title: (j['title'] as String?) ?? '',
        labels: ((j['label'] as List?) ?? []).map((e) => '$e').where((s) => s.isNotEmpty).toList(),
        endtime: (j['endtime'] as num?)?.toInt() ?? 0,
        brandLogo: (j['brand_logo'] as String?) ?? '',
        fans: (j['fans'] as num?)?.toInt() ?? 0,
        items: ((j['items'] as List?) ?? [])
            .map((e) => CmsGoods.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}

class CmsBrandGroup {
  final int id; //CMS品牌id
  final String name; //tb_brand_name 英文名
  final String name2; //fq_brand_name
  final String logo;
  final int brandSum;
  final int fans;
  final List<CmsGoods> items;

  const CmsBrandGroup({
    required this.id,
    required this.name,
    required this.name2,
    required this.logo,
    required this.brandSum,
    required this.fans,
    required this.items,
  });

  factory CmsBrandGroup.fromJson(Map<String, dynamic> j) => CmsBrandGroup(
        id: (j['id'] as num?)?.toInt() ?? 0,
        name: (j['tb_brand_name'] as String?) ?? '',
        name2: (j['fq_brand_name'] as String?) ?? '',
        logo: (j['brand_logo'] as String?) ?? '',
        brandSum: (j['brand_sum'] as num?)?.toInt() ?? 0,
        fans: (j['fans'] as num?)?.toInt() ?? 0,
        items: ((j['items'] as List?) ?? [])
            .map((e) => CmsGoods.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}

class CmsChoicenessData {
  final List<CmsPrefecture> prefectures;
  final List<CmsCategory> cats;

  const CmsChoicenessData({required this.prefectures, required this.cats});
}

// ================= 接口 =================

///服务端 Result.data 是上游原始JSON字符串,需二次解码
Map<String, dynamic> _cmsBrandDecode(DartTypeModel data) {
  // 不用 whenOrNull(Web release 下会被 tree-shaking 破坏),用 switch 直取
  var raw = switch (data) {
    JsonData(:final value) => value['data'],
    _ => null,
  };
  if (raw is String && raw.isNotEmpty) raw = jsonDecode(raw);
  if (raw is Map) return Map<String, dynamic>.from(raw);
  return {};
}

class CmsBrandCardsApi extends MyBaseApi<List<CmsBrandCard>> {
  CmsBrandCardsApi() : super('/api/hdk/brand/cms-brands');

  @override
  List<CmsBrandCard> covertToModel(DartTypeModel data, RequestParams param) {
    final raw = _cmsBrandDecode(data);
    final d = raw['data'];
    final inner = d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
    return ((inner['list'] as List?) ?? [])
        .map((e) => CmsBrandCard.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }
}

class CmsChoicenessApi extends MyBaseApi<CmsChoicenessData?> {
  CmsChoicenessApi() : super('/api/hdk/brand/cms-choiceness');

  @override
  CmsChoicenessData? covertToModel(DartTypeModel data, RequestParams param) {
    final raw = _cmsBrandDecode(data);
    final d = raw['data'];
    final inner = d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
    return CmsChoicenessData(
      prefectures: ((inner['brand_prefecture'] as List?) ?? [])
          .map((e) => CmsPrefecture.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      cats: ((inner['category'] as List?) ?? [])
          .map((e) => CmsCategory.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

class CmsSaleApi extends MyBaseApi<List<CmsGoods>> {
  CmsSaleApi() : super('/api/hdk/brand/cms-sale');

  @override
  List<CmsGoods> covertToModel(DartTypeModel data, RequestParams param) {
    final raw = _cmsBrandDecode(data);
    final d = raw['data'];
    final inner = d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
    return ((inner['items'] as List?) ?? [])
        .map((e) => CmsGoods.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }
}

class CmsCategoryApi extends MyBaseApi<List<CmsBrandGroup>> {
  CmsCategoryApi() : super('/api/hdk/brand/cms-category');

  @override
  List<CmsBrandGroup> covertToModel(DartTypeModel data, RequestParams param) {
    final raw = _cmsBrandDecode(data);
    final d = raw['data'];
    final inner = d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
    return ((inner['brands'] as List?) ?? [])
        .map((e) => CmsBrandGroup.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }
}

///品牌详情(参考站 #/special-sale/details?id=68 调 brandItem/detail)
class CmsBrandDetailInfo {
  final String name;
  final String logo;
  final String introduce;
  final String plain;
  final int fans;
  final int todaySale;
  final List<String> tags;

  const CmsBrandDetailInfo({
    required this.name,
    required this.logo,
    required this.introduce,
    required this.plain,
    required this.fans,
    required this.todaySale,
    required this.tags,
  });

  factory CmsBrandDetailInfo.fromJson(Map<String, dynamic> j) => CmsBrandDetailInfo(
        name: (j['fq_brand_name'] as String?) ?? '',
        logo: (j['brand_logo'] as String?) ?? '',
        introduce: (j['introduce'] as String?) ?? '',
        plain: (j['brand_plain'] as String?) ?? '',
        fans: (j['fans'] as num?)?.toInt() ?? 0,
        todaySale: (j['todaysale'] as num?)?.toInt() ?? 0,
        tags: ((j['brand_recommend'] as List?) ?? [])
            .map((e) => '$e')
            .where((s) => s.isNotEmpty)
            .toList(),
      );
}

class CmsBrandDetailData {
  final CmsBrandDetailInfo info;
  final List<CmsGoods> items;
  final int pageCount;

  const CmsBrandDetailData(
      {required this.info, required this.items, required this.pageCount});
}

class CmsBrandDetailApi extends MyBaseApi<CmsBrandDetailData?> {
  CmsBrandDetailApi() : super('/api/hdk/brand/cms-detail');

  @override
  CmsBrandDetailData? covertToModel(DartTypeModel data, RequestParams param) {
    final raw = _cmsBrandDecode(data);
    final d = raw['data'];
    if (d is! Map) return null;
    final inner = Map<String, dynamic>.from(d);
    final bi = inner['brand_info'];
    final it = inner['items'];
    final itemsMap = it is Map ? Map<String, dynamic>.from(it) : <String, dynamic>{};
    final pag = itemsMap['pagination'];
    final pagMap = pag is Map ? Map<String, dynamic>.from(pag) : <String, dynamic>{};
    return CmsBrandDetailData(
      info: CmsBrandDetailInfo.fromJson(
          bi is Map ? Map<String, dynamic>.from(bi) : <String, dynamic>{}),
      items: ((itemsMap['list'] as List?) ?? [])
          .map((e) => CmsGoods.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      pageCount: (pagMap['page_count'] as num?)?.toInt() ?? 1,
    );
  }
}

// ================= 页面 =================

class BrandListPage extends ConsumerStatefulWidget {
  const BrandListPage({super.key});

  @override
  ConsumerState<BrandListPage> createState() => _BrandSpecialState();
}

class _BrandSpecialState extends ConsumerState<BrandListPage>
    with RouteAware {
  double get _r => MediaQuery.of(context).size.width / 750;
  double _d(num v) => v * _r;

  static const _purple = Color(0xff7a3ff2);
  static const _purpleDeep = Color(0xff6b2ee8);

  List<CmsBrandCard> _brandCards = [];
  CmsChoicenessData? _choiceness;
  List<CmsGoods> _saleItems = [];
  bool _saleDone = false;
  bool _loadError = false;
  int _tabIndex = 0; //0=精选, i>0 对应分类 i-1

  final Map<int, List<CmsBrandGroup>> _catGroups = {};
  final Map<int, bool> _catDone = {};
  bool _catLoading = false;
  final _scrollController = ScrollController();
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _initLoad();
    _scrollController.addListener(_onScroll);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    //从品牌详情页等上层路由返回时重新拉取(与参考站每次进入都取最新数据一致)
    final route = ModalRoute.of(context);
    if (route is PageRoute<void>) {
      kHomeRouteObserver.subscribe(this, route);
    }
  }

  @override
  void didPopNext() {
    _initLoad();
  }

  @override
  void dispose() {
    kHomeRouteObserver.unsubscribe(this);
    _scrollController.dispose();
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _initLoad() async {
    try {
      final results = await Future.wait([
        CmsChoicenessApi().request(const RequestParams(showDefaultLoading: false)),
        CmsBrandCardsApi().request(const RequestParams(showDefaultLoading: false)),
        CmsSaleApi().request(const RequestParams(showDefaultLoading: false)),
      ]);
      if (!mounted) return;
      setState(() {
        _choiceness = results[0] as CmsChoicenessData?;
        _brandCards = results[1] as List<CmsBrandCard>;
        _saleItems = results[2] as List<CmsGoods>;
        _saleDone = true;
        _loadError = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadError = true);
    }
  }

  void _onScroll() {
    if (_tabIndex == 0 || _catLoading) return;
    final cats = _choiceness?.cats ?? const <CmsCategory>[];
    final idx = _tabIndex - 1;
    if (idx >= cats.length) return;
    final catId = cats[idx].catId;
    if (_catDone[catId] == true) return;
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 600) {
      _loadCat(catId);
    }
  }

  Future<void> _loadCat(int catId) async {
    if (_catLoading || _catDone[catId] == true) return;
    _catLoading = true;
    try {
      final groups = await CmsCategoryApi()
          .request(RequestParams(showDefaultLoading: false, data: {'catId': '$catId'}));
      if (!mounted) return;
      setState(() {
        _catGroups[catId] = [...(_catGroups[catId] ?? const []), ...groups];
        _catDone[catId] = true; //接口一次返回全部分组
      });
    } catch (_) {
      if (!mounted) return;
      //分类分组懒加载失败:标记完成防止无限重试,并提示用户下拉/再滚动可重进
      setState(() => _catDone[catId] = true);
      utils.showMessage('分类数据加载失败,请下拉刷新重试');
    } finally {
      _catLoading = false;
    }
  }

  String _wan(int v) {
    if (v >= 10000) {
      final w = v / 10000;
      final s = w >= 100 ? w.toStringAsFixed(0) : w.toStringAsFixed(1);
      return '${s.endsWith('.0') ? s.substring(0, s.length - 2) : s}万';
    }
    return '$v';
  }

  String _price(num v) {
    final s = v.toStringAsFixed(2);
    return s.endsWith('.00')
        ? s.substring(0, s.length - 3)
        : s.endsWith('0')
            ? s.substring(0, s.length - 1)
            : s;
  }

  ///专场倒计时 HH:MM:SS
  ///与参考站一致:倒计时对齐"每日更新"的下一场次刷新时间(整86400秒进位后取余数)
  String _leftTime(int endtime) {
    if (endtime <= 0) return '--:--:--';
    var left = endtime - DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (left < 0) left = 0;
    if (left > 86400) left = left % 86400;
    final h = (left ~/ 3600).toString().padLeft(2, '0');
    final m = ((left % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (left % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  ///点击品牌卡/品牌logo: 进入品牌详情(参考站 special-sale/details?id=xx)
  void _openBrand(int brandId, String name, String logo) {
    if (brandId <= 0) {
      SmartDialog.showToast('该品牌暂无详情');
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => CmsBrandDetailPage(
          brandId: brandId, brandName: name, brandLogo: logo),
    ));
  }

  ///点击商品: 直接转链跳淘宝(用户自己的好单库apikey)
  void _buy(CmsGoods g) {
    //只要有加密新商品id就能转链(无券链接的专场商品也能生成带PID的推广短链)
    if (g.itemid.isEmpty && g.couponUrl.isEmpty) {
      SmartDialog.showToast('商品已失效');
      return;
    }
    hdkOpenUrl(context, ref, g.couponUrl,
        itemId: g.itemid, title: g.title.isEmpty ? '品牌好货' : g.title);
  }

  @override
  Widget build(BuildContext context) {
    final cats = _choiceness?.cats ?? const <CmsCategory>[];
    return ImmersiveStatusBar(
      color: const Color(0xffa46cf7),
      darkIcons: false,
      transparent: true, // 紫色渐变头部直接铺到状态栏,不用纯色块
      child: Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF121212) : const Color(0xfff5f3fb),
      body: _choiceness == null && !_loadError
          ? const Center(child: SheepLoading())
          : _loadError
              ? _errorView()
              : AppRefresh(
                  onRefresh: () async {
                    _catGroups.clear();
                    _catDone.clear();
                    _initLoad();
                    await Future.delayed(const Duration(milliseconds: 600));
                  },
                  child: CustomScrollView(
                    controller: _scrollController,
                    slivers: [
                      _header(),
                      SliverToBoxAdapter(child: _serviceBar()),
                      SliverPersistentHeader(
                        pinned: true,
                        delegate: _BrandTabsDelegate(
                          tabs: ['精选', ...cats.map((e) => e.catName)],
                          tabIndex: _tabIndex,
                          onTap: (i) {
                            setState(() => _tabIndex = i);
                            if (i > 0) {
                              final catId = cats[i - 1].catId;
                              if (!(_catGroups[catId]?.isNotEmpty ?? false)) _loadCat(catId);
                            }
                            if (_scrollController.hasClients &&
                                _scrollController.offset > 10) {
                              _scrollController.animateTo(0,
                                  duration: const Duration(milliseconds: 300),
                                  curve: Curves.easeOut);
                            }
                          },
                          d: _d,
                        ),
                      ),
                      if (_tabIndex == 0) ..._featuredSlivers() else ..._categorySlivers(),
                      const SliverToBoxAdapter(child: SizedBox(height: 30)),
                    ],
                  ),
                ),
      ),
    );
  }

  Widget _errorView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('加载失败,请下拉重试',
              style: TextStyle(fontSize: _d(26), color: Colors.grey)),
          SizedBox(height: _d(20)),
          FilledButton(onPressed: _initLoad, child: const Text('重试')),
        ],
      ),
    );
  }

  // ================= 紫色头部 =================

  Widget _header() {
    return SliverToBoxAdapter(
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomCenter,
            colors: [Color(0xffa46cf7), Color(0xff8148f3), _purpleDeep],
            stops: [0, 0.55, 1],
          ),
        ),
        child: Stack(
          children: [
            //品牌名水印大字(装饰)
            Positioned.fill(
              child: ClipRect(
                child: OverflowBox(
                  maxWidth: double.infinity,
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: _d(1100),
                    height: _d(360),
                    child: Wrap(
                      spacing: _d(30),
                      runSpacing: _d(-18),
                      children: [
                        for (final n in [
                          'OLAY', 'Sams Gingrich', 'SWAROVSKI', 'SK-II', 'AX',
                          'L\'OREAL', 'GUESS', 'NIVEA', '施华蔻', 'P&G'
                        ])
                          Text(n,
                              style: TextStyle(
                                  fontSize: _d(40),
                                  fontStyle: FontStyle.italic,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0x22ffffff))),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            //返回键
            SafeArea(
              child: Padding(
                padding: EdgeInsets.all(_d(16)),
                child: GestureDetector(
                  onTap: () => Navigator.of(context).maybePop(),
                  child: Icon(Icons.arrow_back_ios_new,
                      color: Colors.white, size: _d(38)),
                ),
              ),
            ),
            //标题+标签
            SafeArea(
              top: false,
              child: Column(
                children: [
                  SizedBox(height: _d(70)),
                  Text('品牌特卖',
                      style: TextStyle(
                          fontSize: _d(64),
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: _d(6))),
                  SizedBox(height: _d(26)),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final t in const ['品牌实好货', '好口碑高品质']) ...[
                        if (t != '品牌实好货') SizedBox(width: _d(40)),
                        Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: _d(18), vertical: _d(8)),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.white, width: 1.5),
                            borderRadius: BorderRadius.circular(_d(8)),
                          ),
                          child: Text(t,
                              style: TextStyle(
                                  fontSize: _d(26), color: Colors.white)),
                        ),
                      ],
                    ],
                  ),
                  SizedBox(height: _d(30)),
                  //品牌卡横滑
                  if (_brandCards.isNotEmpty)
                    SizedBox(
                      height: _d(170),
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: EdgeInsets.symmetric(horizontal: _d(20)),
                        itemCount: _brandCards.length,
                        separatorBuilder: (_, __) => SizedBox(width: _d(20)),
                        itemBuilder: (_, i) {
                          final b = _brandCards[i];
                          return GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _openBrand(b.id, b.name, b.logo),
                            child: Container(
                              width: _d(200),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(_d(14)),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                children: [
                                  Expanded(
                                    child: Container(
                                      color: Colors.white,
                                      padding: EdgeInsets.all(_d(10)),
                                      alignment: Alignment.center,
                                      child: Image.network(b.logo,
                                          fit: BoxFit.contain,
                                          errorBuilder: (_, __, ___) =>
                                              const SizedBox()),
                                    ),
                                  ),
                                  Container(
                                    height: _d(40),
                                    color: Colors.white,
                                    alignment: Alignment.center,
                                    child: Text(b.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                            fontSize: _d(22),
                                            color: const Color(0xff333333))),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  SizedBox(height: _d(30)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  ///服务条: 品牌严选|甄选精品|每日更新
  Widget _serviceBar() {
    Widget item(IconData icon, String text) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: _d(26), color: _purple),
            SizedBox(width: _d(6)),
            Text(text,
                style: TextStyle(fontSize: _d(24), color: const Color(0xff5b3fa8))),
          ],
        );
    return Container(
      color: const Color(0xfff5f3fb),
      padding: EdgeInsets.fromLTRB(_d(24), _d(4), _d(24), _d(16)),
      child: Container(
        height: _d(64),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(_d(32)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            item(Icons.verified_outlined, '品牌严选'),
            Container(width: 1, height: _d(24), color: const Color(0xffe3d9f7)),
            item(Icons.workspace_premium_outlined, '甄选精品'),
            Container(width: 1, height: _d(24), color: const Color(0xffe3d9f7)),
            item(Icons.autorenew, '每日更新'),
          ],
        ),
      ),
    );
  }

  // ================= 精选 tab =================

  List<Widget> _featuredSlivers() {
    final pfs = _choiceness?.prefectures ?? const <CmsPrefecture>[];
    return [
      SliverToBoxAdapter(child: _limitTitle()),
      for (final p in pfs) SliverToBoxAdapter(child: _prefectureCard(p)),
      //热销商品流
      SliverPadding(
        padding: EdgeInsets.symmetric(horizontal: _d(20)),
        sliver: SliverToBoxAdapter(
          child: _goodsGrid(_saleItems),
        ),
      ),
      if (!_saleDone)
        const SliverToBoxAdapter(
            child: SizedBox(
                height: 80, child: Center(child: SheepLoading()))),
    ];
  }

  ///"限时特卖"标题(两侧菱形装饰)
  Widget _limitTitle() {
    Widget dot(double s, {bool diamond = false}) => Transform.rotate(
          angle: diamond ? 0.785398 : 0,
          child: Container(
            width: _d(s),
            height: _d(s),
            decoration: BoxDecoration(
              color: _purple,
              borderRadius: BorderRadius.circular(_d(4)),
            ),
          ),
        );
    return Container(
      color: Colors.white,
      padding: EdgeInsets.symmetric(vertical: _d(30)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          dot(12, diamond: true),
          SizedBox(width: _d(14)),
          Text('限时特卖',
              style: TextStyle(
                  fontSize: _d(32),
                  fontWeight: FontWeight.w700,
                  color: _purple)),
          SizedBox(width: _d(14)),
          dot(12, diamond: true),
        ],
      ),
    );
  }

  ///品牌专场卡(背景图头 + 2列商品)
  Widget _prefectureCard(CmsPrefecture p) {
    return Container(
      margin: EdgeInsets.fromLTRB(_d(20), 0, _d(20), _d(20)),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(_d(16)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          //头部背景图(点logo/整块进品牌详情)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _openBrand(p.brandId, p.brandName, p.brandLogo),
            child: Stack(
              children: [
                if (p.backimage.isNotEmpty)
                  Image.network(p.backimage,
                      width: double.infinity,
                      height: _d(180),
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                          height: _d(180), color: _purple)),
                if (p.backimage.isEmpty)
                  Container(height: _d(180), color: _purple),
                //暗化渐变
                Container(
                  height: _d(180),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [Color(0x66000000), Color(0x11000000)],
                    ),
                  ),
                ),
                Positioned(
                  right: _d(16),
                  top: _d(14),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                        horizontal: _d(14), vertical: _d(6)),
                    decoration: BoxDecoration(
                      color: const Color(0x99000000),
                      borderRadius: BorderRadius.circular(_d(22)),
                    ),
                    child: Text('仅剩 ${_leftTime(p.endtime)}',
                        style: TextStyle(
                            fontSize: _d(22),
                            fontWeight: FontWeight.w600,
                            color: Colors.white)),
                  ),
                ),
                Positioned(
                  left: _d(16),
                  top: _d(14),
                  right: _d(180),
                  bottom: _d(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      //白底logo卡
                      Container(
                        width: _d(140),
                        height: _d(152),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(_d(12)),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.all(_d(8)),
                                child: Image.network(p.brandLogo,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) =>
                                        const SizedBox()),
                              ),
                            ),
                            Container(
                              height: _d(34),
                              color: Colors.white,
                              alignment: Alignment.center,
                              child: Text('${p.brandName} >',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: _d(18),
                                      color: const Color(0xff333333))),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: _d(16)),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(height: _d(6)),
                            Text(p.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: _d(28),
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white)),
                            SizedBox(height: _d(12)),
                            Wrap(
                              spacing: _d(10),
                              runSpacing: _d(8),
                              children: p.labels
                                  .map((l) => Container(
                                        padding: EdgeInsets.symmetric(
                                            horizontal: _d(10), vertical: _d(3)),
                                        decoration: BoxDecoration(
                                          border: Border.all(
                                              color: Colors.white, width: 1),
                                          borderRadius:
                                              BorderRadius.circular(_d(6)),
                                        ),
                                        child: Text(l,
                                            style: TextStyle(
                                                fontSize: _d(19),
                                                color: Colors.white)),
                                      ))
                                  .toList(),
                            ),
                            SizedBox(height: _d(10)),
                            Row(
                              children: [
                                Icon(Icons.person,
                                    size: _d(22), color: Colors.white),
                                SizedBox(width: _d(4)),
                                Text('${_wan(p.fans)}粉丝',
                                    style: TextStyle(
                                        fontSize: _d(20),
                                        color: Colors.white)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          //2列商品
          Padding(
            padding: EdgeInsets.all(_d(16)),
            child: _goodsGrid(p.items),
          ),
        ],
      ),
    );
  }

  ///2列商品网格
  Widget _goodsGrid(List<CmsGoods> items) {
    if (items.isEmpty) {
      return SizedBox(
          height: _d(160),
          child: const Center(child: SheepLoading()));
    }
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += 2) {
      rows.add(Padding(
        padding: EdgeInsets.only(bottom: _d(16)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _goodsCard(items[i])),
            SizedBox(width: _d(16)),
            Expanded(
              child: i + 1 < items.length
                  ? _goodsCard(items[i + 1])
                  : const SizedBox(),
            ),
          ],
        ),
      ));
    }
    return Column(children: rows);
  }

  ///商品卡(点击直接转链跳淘宝)
  Widget _goodsCard(CmsGoods g) {
    return GestureDetector(
      onTap: () => _buy(g),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          //图+角标+品牌标
          Stack(
            children: [
              AspectRatio(
                aspectRatio: 1,
                child: Container(
                  color: const Color(0x0a000000),
                  child: Image.network(g.pic,
                      fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox()),
                ),
              ),
              //左上活动角标
              if (g.activityIcon.isNotEmpty || g.activityName.isNotEmpty)
                Positioned(
                  left: 0,
                  top: 0,
                  child: g.activityIcon.isNotEmpty
                      ? Image.network(g.activityIcon,
                          width: _d(130),
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => _activityBadge(g.activityName))
                      : _activityBadge(g.activityName),
                ),
              //左下品牌标
              if (g.brandName.isNotEmpty)
                Positioned(
                  left: 0,
                  bottom: _d(10),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                        horizontal: _d(12), vertical: _d(5)),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.only(
                        topRight: Radius.circular(20),
                        bottomRight: Radius.circular(20),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: _d(200)),
                          child: Text(g.brandName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: _d(20),
                                  fontWeight: FontWeight.w500,
                                  color: const Color(0xff5b3fa8))),
                        ),
                        Icon(Icons.chevron_right,
                            size: _d(24), color: const Color(0xff5b3fa8)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: _d(10)),
          //标题
          Text(g.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: _d(25),
                  fontWeight: FontWeight.w700,
                  color: const Color(0xff1d1d1d),
                  height: 1.3)),
          SizedBox(height: _d(8)),
          //label粉标
          if (g.labels.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(bottom: _d(8)),
              child: Wrap(
                  spacing: _d(8),
                  runSpacing: _d(6),
                  children: g.labels
                      .take(2)
                      .map((l) => Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: _d(10), vertical: _d(2)),
                            decoration: BoxDecoration(
                              color: const Color(0xfffff0f4),
                              borderRadius: BorderRadius.circular(_d(6)),
                            ),
                            child: Text(l,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: _d(19),
                                    color: const Color(0xffff2e63))),
                          ))
                      .toList()),
            ),
          //价格行
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text('券后',
                  style: TextStyle(
                      fontSize: _d(20), color: const Color(0xfffe2e36))),
              Text('¥${_price(g.endPrice)}',
                  style: TextStyle(
                      fontSize: _d(36),
                      fontWeight: FontWeight.w700,
                      color: const Color(0xfffe2e36))),
              SizedBox(width: _d(8)),
              Flexible(
                child: Text('¥${_price(g.price)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: _d(20),
                        color: const Color(0xff999999),
                        decoration: TextDecoration.lineThrough)),
              ),
            ],
          ),
          SizedBox(height: _d(6)),
          //已售+券
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('已售${_wan(g.sale)}件',
                  style: TextStyle(
                      fontSize: _d(20), color: const Color(0xff999999))),
              if (g.couponMoney > 0)
                Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: _d(10), vertical: _d(3)),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                        colors: [Color(0xffff4b42), Color(0xffff753c)]),
                    borderRadius: BorderRadius.circular(_d(6)),
                  ),
                  child: Text('券 ${_price(g.couponMoney)}元',
                      style: TextStyle(
                          fontSize: _d(19), color: Colors.white)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _activityBadge(String name) {
    if (name.isEmpty) return const SizedBox();
    return Container(
      padding: EdgeInsets.symmetric(horizontal: _d(10), vertical: _d(4)),
      decoration: const BoxDecoration(
        gradient:
            LinearGradient(colors: [Color(0xffff274b), Color(0xffff5b3c)]),
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(10),
          bottomRight: Radius.circular(10),
        ),
      ),
      child: Text(name,
          style: TextStyle(fontSize: _d(18), color: Colors.white)),
    );
  }

  // ================= 分类 tab =================

  List<Widget> _categorySlivers() {
    final cats = _choiceness?.cats ?? const <CmsCategory>[];
    final idx = _tabIndex - 1;
    if (idx >= cats.length) return [];
    final catId = cats[idx].catId;
    final groups = _catGroups[catId] ?? const <CmsBrandGroup>[];
    final done = _catDone[catId] ?? false;
    final widgets = <Widget>[];
    if (groups.isEmpty && !done) {
      widgets.add(const SliverToBoxAdapter(
          child: SizedBox(
              height: 200,
              child: Center(child: SheepLoading()))));
    }
    for (final g in groups) {
      widgets.add(SliverToBoxAdapter(child: _brandGroupCard(g)));
    }
    if (groups.isNotEmpty) {
      widgets.add(SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: _d(30)),
          child: Center(
            child: Text('已为您加载完毕',
                style: TextStyle(fontSize: _d(24), color: const Color(0xff999999))),
          ),
        ),
      ));
    }
    return widgets;
  }

  ///分类品牌分组卡(logo+名称+3列商品)
  Widget _brandGroupCard(CmsBrandGroup g) {
    return Container(
      margin: EdgeInsets.fromLTRB(_d(20), 0, _d(20), _d(20)),
      padding: EdgeInsets.all(_d(20)),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(_d(16)),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              //logo卡(点击进入品牌详情)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _openBrand(g.id, g.name2, g.logo),
                child: Container(
                  width: _d(186),
                  height: _d(120),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: const Color(0xfff0eafb)),
                    borderRadius: BorderRadius.circular(_d(12)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.all(_d(10)),
                          child: Image.network(g.logo,
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) => const SizedBox()),
                        ),
                      ),
                      Container(
                        height: _d(30),
                        alignment: Alignment.center,
                        child: Text('${g.name2} >',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: _d(18), color: _purple)),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(width: _d(20)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(g.name.isNotEmpty ? g.name : g.name2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: _d(30),
                            fontWeight: FontWeight.w800,
                            color: const Color(0xff1d1d1d))),
                    SizedBox(height: _d(12)),
                    Row(
                      children: [
                        Icon(Icons.local_fire_department,
                            size: _d(26), color: const Color(0xffff6a3c)),
                        SizedBox(width: _d(6)),
                        Text('已售${_wan(g.brandSum)}件',
                            style: TextStyle(
                                fontSize: _d(22),
                                color: const Color(0xff999999))),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: _d(20)),
          //3列商品
          if (g.items.isNotEmpty)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < g.items.take(3).length; i++) ...[
                  if (i > 0) SizedBox(width: _d(14)),
                  Expanded(child: _groupGoodsCell(g.items[i], g.name)),
                ],
              ],
            ),
        ],
      ),
    );
  }

  ///分组卡内3列小商品格
  Widget _groupGoodsCell(CmsGoods g, String brand) {
    return GestureDetector(
      onTap: () => _buy(g),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              AspectRatio(
                aspectRatio: 1,
                child: Container(
                  color: const Color(0x0a000000),
                  child: Image.network(g.pic,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox()),
                ),
              ),
              if (g.activityIcon.isNotEmpty || g.activityName.isNotEmpty)
                Positioned(
                  left: 0,
                  top: 0,
                  child: g.activityIcon.isNotEmpty
                      ? Image.network(g.activityIcon,
                          width: _d(110),
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => _activityBadge(g.activityName))
                      : _activityBadge(g.activityName),
                ),
              //底部已售黑条
              Positioned(
                left: 0,
                bottom: 0,
                child: Container(
                  padding: EdgeInsets.symmetric(
                      horizontal: _d(10), vertical: _d(3)),
                  color: const Color(0x8c000000),
                  child: Text('已售${_wan(g.sale)}件',
                      style: TextStyle(
                          fontSize: _d(17), color: Colors.white)),
                ),
              ),
            ],
          ),
          SizedBox(height: _d(10)),
          //品牌icon+标题
          Row(
            children: [
              Text(brand.characters.take(1).toString(),
                  style: TextStyle(
                      fontSize: _d(18),
                      fontWeight: FontWeight.w700,
                      color: const Color(0xffd43737))),
              SizedBox(width: _d(4)),
              Expanded(
                child: Text(g.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: _d(22),
                        fontWeight: FontWeight.w600,
                        color: const Color(0xff1d1d1d))),
              ),
            ],
          ),
          SizedBox(height: _d(6)),
          //价格行
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text('¥${_price(g.endPrice)}',
                  style: TextStyle(
                      fontSize: _d(28),
                      fontWeight: FontWeight.w700,
                      color: const Color(0xfffe2e36))),
              SizedBox(width: _d(6)),
              if (g.couponMoney > 0)
                Container(
                  padding: EdgeInsets.symmetric(
                      horizontal: _d(6), vertical: _d(1)),
                  decoration: BoxDecoration(
                    border: Border.all(color: const Color(0xffff4b42)),
                    borderRadius: BorderRadius.circular(_d(4)),
                  ),
                  child: Text('券${_price(g.couponMoney)}元',
                      style: TextStyle(
                          fontSize: _d(16),
                          color: const Color(0xffff4b42))),
                ),
            ],
          ),
          SizedBox(height: _d(4)),
          Text('¥${_price(g.price)}',
              style: TextStyle(
                  fontSize: _d(18),
                  color: const Color(0xffbbbbbb),
                  decoration: TextDecoration.lineThrough)),
        ],
      ),
    );
  }
}

///吸顶分类tab(白底,选中紫色加粗+短横线)
class _BrandTabsDelegate extends SliverPersistentHeaderDelegate {
  final List<String> tabs;
  final int tabIndex;
  final ValueChanged<int> onTap;
  final double Function(num) d;

  _BrandTabsDelegate({
    required this.tabs,
    required this.tabIndex,
    required this.onTap,
    required this.d,
  });

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    return Container(
      color: Colors.white,
      alignment: Alignment.center,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: d(20)),
        itemCount: tabs.length,
        separatorBuilder: (_, __) => SizedBox(width: d(8)),
        itemBuilder: (_, i) {
          final active = i == tabIndex;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onTap(i),
            child: Container(
              width: d(96),
              alignment: Alignment.center,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(tabs[i],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: d(26),
                          fontWeight:
                              active ? FontWeight.bold : FontWeight.w500,
                          color: active
                              ? const Color(0xff7a3ff2)
                              : const Color(0xff333333))),
                  SizedBox(height: d(6)),
                  Container(
                    width: d(45),
                    height: d(6),
                    decoration: BoxDecoration(
                      color: active
                          ? const Color(0xff7a3ff2)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(d(3)),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  double get maxExtent => d(78);

  @override
  double get minExtent => d(78);

  @override
  bool shouldRebuild(_BrandTabsDelegate oldDelegate) =>
      oldDelegate.tabIndex != tabIndex ||
      oldDelegate.tabs != tabs;
}

// ================= 品牌详情页(点击品牌卡/品牌logo进入) =================
///参考站 #/special-sale/details?id=68&ho=999 → brandItem/detail
///紫色头 + 品牌信息(logo/粉丝/月销/标签/简介) + 综合|销量|券后价排序
///商品横排大卡,点击直接走好单库转链(hdkOpenUrl)跳淘宝

class CmsBrandDetailPage extends ConsumerStatefulWidget {
  final int brandId;
  final String brandName;
  final String brandLogo;

  const CmsBrandDetailPage({
    super.key,
    required this.brandId,
    this.brandName = '',
    this.brandLogo = '',
  });

  @override
  ConsumerState<CmsBrandDetailPage> createState() => _CmsBrandDetailState();
}

class _CmsBrandDetailState extends ConsumerState<CmsBrandDetailPage> {
  double get _r => MediaQuery.of(context).size.width / 750;
  double _d(num v) => v * _r;

  static const _purple = Color(0xff7a3ff2);

  int _sort = 0; //0=综合 3=销量 8=券后价
  int _page = 0;
  int _pageCount = 1;
  int _seq = 0;
  bool _busy = false;
  bool _error = false;
  bool _expanded = false;
  CmsBrandDetailInfo? _info;
  List<CmsGoods> _items = [];
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _load(reset: true);
    _scroll.addListener(() {
      if (_scroll.position.pixels >=
          _scroll.position.maxScrollExtent - 500) {
        _load();
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (!reset && (_busy || _page >= _pageCount)) return;
    final seq = ++_seq;
    final target = reset ? 1 : _page + 1;
    _busy = true;
    if (mounted && reset) setState(() => _error = false);
    try {
      final res = await CmsBrandDetailApi().request(RequestParams(
        showDefaultLoading: false,
        data: {
          'brandId': '${widget.brandId}',
          'page': '$target',
          'sort': '$_sort',
        },
      ));
      if (!mounted || seq != _seq) return;
      setState(() {
        _page = target;
        _pageCount = res?.pageCount ?? 1;
        if (res?.info != null) _info = res!.info;
        if (reset) _items = [];
        _items.addAll(res?.items ?? const <CmsGoods>[]);
        _error = false;
      });
    } catch (_) {
      if (mounted && seq == _seq) setState(() => _error = true);
    } finally {
      _busy = false;
    }
  }

  void _changeSort(int s) {
    if (_sort == s) return;
    setState(() {
      _sort = s;
      _items = [];
      _page = 0;
      _pageCount = 1;
    });
    _load(reset: true);
  }

  String _wan(int v) {
    if (v >= 10000) {
      final w = v / 10000;
      final s = w >= 100 ? w.toStringAsFixed(0) : w.toStringAsFixed(1);
      return '${s.endsWith('.0') ? s.substring(0, s.length - 2) : s}万';
    }
    return '$v';
  }

  String _price(num v) {
    final s = v.toStringAsFixed(2);
    return s.endsWith('.00')
        ? s.substring(0, s.length - 3)
        : s.endsWith('0')
            ? s.substring(0, s.length - 1)
            : s;
  }

  ///好单库CMS数据 → 走好单库自己的转链(绑定用户PID)
  void _buy(CmsGoods g) {
    if (g.itemid.isEmpty && g.couponUrl.isEmpty) {
      SmartDialog.showToast('商品已失效');
      return;
    }
    hdkOpenUrl(context, ref, g.couponUrl,
        itemId: g.itemid, title: g.title.isEmpty ? '品牌好货' : g.title);
  }

  @override
  Widget build(BuildContext context) {
    final name = _info?.name.isNotEmpty == true
        ? _info!.name
        : widget.brandName;
    final logo = _info?.logo.isNotEmpty == true
        ? _info!.logo
        : widget.brandLogo;
    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF121212) : const Color(0xfff5f3fb),
      body: _error && _items.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('加载失败,请重试',
                      style:
                          TextStyle(fontSize: _d(26), color: Colors.grey)),
                  SizedBox(height: _d(20)),
                  FilledButton(
                      onPressed: () => _load(reset: true),
                      child: const Text('重试')),
                ],
              ),
            )
          : AppRefresh(
              onRefresh: () => _load(reset: true),
              child: CustomScrollView(
                controller: _scroll,
                slivers: [
                  _header(name),
                  SliverToBoxAdapter(child: _infoCard(name, logo)),
                  SliverToBoxAdapter(child: _sortBar()),
                  if (_items.isEmpty && !_error)
                    const SliverToBoxAdapter(
                        child: SizedBox(
                            height: 200,
                            child: Center(
                                child: SheepLoading()))),
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (_, i) => _goodsRow(_items[i]),
                      childCount: _items.length,
                    ),
                  ),
                  if (_items.isNotEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: _d(30)),
                        child: Center(
                          child: Text('已为您加载完毕',
                              style: TextStyle(
                                  fontSize: _d(24),
                                  color: const Color(0xff999999))),
                        ),
                      ),
                    ),
                  const SliverToBoxAdapter(child: SizedBox(height: 30)),
                ],
              ),
            ),
    );
  }

  Widget _header(String name) {
    return SliverToBoxAdapter(
      child: Container(
        height: _d(220),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomCenter,
            colors: [Color(0xffa46cf7), Color(0xff8148f3), Color(0xff6b2ee8)],
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: ClipRect(
                child: OverflowBox(
                  maxWidth: double.infinity,
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: _d(1100),
                    height: _d(220),
                    child: Wrap(
                      spacing: _d(30),
                      runSpacing: _d(-18),
                      children: [
                        for (final n in const [
                          'OLAY', 'SWAROVSKI', 'SK-II', 'L\'OREAL',
                          'NIVEA', 'P&G', 'GUESS', 'KANS'
                        ])
                          Text(n,
                              style: TextStyle(
                                  fontSize: _d(40),
                                  fontStyle: FontStyle.italic,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0x22ffffff))),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.topLeft,
                child: Padding(
                  padding: EdgeInsets.all(_d(16)),
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).maybePop(),
                    child: Icon(Icons.arrow_back_ios_new,
                        color: Colors.white, size: _d(38)),
                  ),
                ),
              ),
            ),
            Center(
              child: Padding(
                padding: EdgeInsets.only(top: _d(40)),
                child: Text('品牌详情',
                    style: TextStyle(
                        fontSize: _d(36),
                        fontWeight: FontWeight.w700,
                        color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoCard(String name, String logo) {
    final info = _info;
    return Container(
      margin: EdgeInsets.fromLTRB(_d(20), _d(-40), _d(20), _d(20)),
      padding: EdgeInsets.all(_d(24)),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(_d(16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: _d(180),
                height: _d(180),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(_d(12)),
                  boxShadow: const [
                    BoxShadow(color: Color(0x12000000), blurRadius: 8)
                  ],
                ),
                alignment: Alignment.center,
                child: logo.isNotEmpty
                    ? Padding(
                        padding: EdgeInsets.all(_d(16)),
                        child: Image.network(logo,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => const SizedBox()))
                    : const SizedBox(),
              ),
              SizedBox(width: _d(24)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: _d(32),
                            fontWeight: FontWeight.w800,
                            color: const Color(0xff1d1d1d))),
                    SizedBox(height: _d(14)),
                    Wrap(
                      spacing: _d(10),
                      children: [
                        _chip('粉丝${_wan(info?.fans ?? 0)}'),
                        _chip('月销${_wan(info?.todaySale ?? 0)}'),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if ((info?.tags ?? const []).isNotEmpty) ...[
            SizedBox(height: _d(22)),
            Wrap(
              spacing: _d(12),
              runSpacing: _d(10),
              children: info!.tags
                  .map((t) => Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: _d(14), vertical: _d(6)),
                        decoration: BoxDecoration(
                          color: const Color(0xfff3f2f7),
                          borderRadius: BorderRadius.circular(_d(8)),
                        ),
                        child: Text(t,
                            style: TextStyle(
                                fontSize: _d(20),
                                color: const Color(0xff555555))),
                      ))
                  .toList(),
            ),
          ],
          if ((info?.introduce ?? '').isNotEmpty) ...[
            SizedBox(height: _d(20)),
            GestureDetector(
              onTap: () => setState(() => _expanded = !_expanded),
              child: Text(info!.introduce,
                  maxLines: _expanded ? 99 : 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: _d(22),
                      color: const Color(0xff666666),
                      height: 1.5)),
            ),
            SizedBox(height: _d(8)),
            GestureDetector(
              onTap: () => setState(() => _expanded = !_expanded),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_expanded ? '收起' : '展开',
                      style: TextStyle(
                          fontSize: _d(20), color: _purple)),
                  Icon(_expanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                      size: _d(26), color: _purple),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _chip(String text) => Container(
        padding: EdgeInsets.symmetric(horizontal: _d(12), vertical: _d(5)),
        decoration: BoxDecoration(
          color: const Color(0xfff1ecff),
          borderRadius: BorderRadius.circular(_d(6)),
        ),
        child: Text(text,
            style:
                TextStyle(fontSize: _d(19), color: _purple)),
      );

  Widget _sortBar() {
    const sorts = [0, 3, 8];
    const names = ['综合', '销量', '券后价'];
    return Container(
      height: _d(80),
      color: Colors.white,
      margin: EdgeInsets.only(bottom: _d(16)),
      child: Row(
        children: [
          for (var i = 0; i < sorts.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _changeSort(sorts[i]),
                child: Center(
                  child: Text(names[i],
                      style: TextStyle(
                          fontSize: _d(28),
                          fontWeight: _sort == sorts[i]
                              ? FontWeight.w700
                              : FontWeight.w400,
                          color: _sort == sorts[i]
                              ? const Color(0xffe8384f)
                              : const Color(0xff333333))),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _goodsRow(CmsGoods g) {
    return GestureDetector(
      onTap: () => _buy(g),
      child: Container(
        margin: EdgeInsets.fromLTRB(_d(20), 0, _d(20), _d(20)),
        padding: EdgeInsets.all(_d(16)),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(_d(14)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(_d(10)),
                  child: Image.network(g.pic,
                      width: _d(210),
                      height: _d(210),
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                          width: _d(210),
                          height: _d(210),
                          color: const Color(0x0a000000))),
                ),
                if (g.activityIcon.isNotEmpty)
                  Positioned(
                    left: 0,
                    top: 0,
                    child: Image.network(g.activityIcon,
                        width: _d(100),
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const SizedBox()),
                  ),
              ],
            ),
            SizedBox(width: _d(16)),
            Expanded(
              child: SizedBox(
                height: _d(210),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(g.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: _d(24),
                            fontWeight: FontWeight.w700,
                            color: const Color(0xff1d1d1d),
                            height: 1.3)),
                    SizedBox(height: _d(8)),
                    if (g.labels.isNotEmpty)
                      Wrap(
                        spacing: _d(8),
                        children: g.labels
                            .take(2)
                            .map((l) => Container(
                                  padding: EdgeInsets.symmetric(
                                      horizontal: _d(8), vertical: _d(2)),
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                        color: const Color(0xffff9aa8)),
                                    borderRadius:
                                        BorderRadius.circular(_d(20)),
                                  ),
                                  child: Text(l,
                                      style: TextStyle(
                                          fontSize: _d(17),
                                          color: const Color(0xffff2e63))),
                                ))
                            .toList(),
                      ),
                    const Spacer(),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text('券后¥',
                            style: TextStyle(
                                fontSize: _d(19),
                                color: const Color(0xfffe2e36))),
                        Text(_price(g.endPrice),
                            style: TextStyle(
                                fontSize: _d(36),
                                fontWeight: FontWeight.w700,
                                color: const Color(0xfffe2e36))),
                        SizedBox(width: _d(8)),
                        if (g.couponMoney > 0)
                          Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: _d(8), vertical: _d(2)),
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(colors: [
                                Color(0xffff4b42),
                                Color(0xffff753c)
                              ]),
                              borderRadius: BorderRadius.only(
                                topLeft: Radius.circular(6),
                                bottomRight: Radius.circular(6),
                              ),
                            ),
                            child: Text('券${_price(g.couponMoney)}元',
                                style: TextStyle(
                                    fontSize: _d(17), color: Colors.white)),
                          ),
                      ],
                    ),
                    SizedBox(height: _d(6)),
                    Text('已售${_wan(g.sale)}件  ¥${_price(g.price)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: _d(19),
                            color: const Color(0xff999999))),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
