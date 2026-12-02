part of '../../index.dart';

//是否展示轮播图上面的返回箭头
final satteShowBackButton = StateProvider((ref) => true);

extension ProductModelEx on ProductModel {
  ProductShare get shareModel {
    return ProductShare(
      productId: goodsId,
      title: dtitle,
      price: '$actualPrice',
      image: mainPic,
    );
  }
}

//详情页面
class HaoDanKuDetailItem extends ConsumerStatefulWidget {
  final String goodsId;

  ///剪贴板识别等场景:商品不在大淘客库内,详情接口报10099,
  ///直接把解析出的商品数据传进来渲染,不再请求网络。
  final ProductModel? initialProduct;
  final CouponLinkResult? initialCouponLink;

  const HaoDanKuDetailItem({
    required this.goodsId,
    this.initialProduct,
    this.initialCouponLink,
    super.key,
  });

  @override
  HaoDanKuDetailItemState createState() => HaoDanKuDetailItemState();
}

class HaoDanKuDetailItemState extends ConsumerState<HaoDanKuDetailItem>
    with TickerProviderStateMixin {
  ProductModel? info;
  CouponLinkResult? couponLinkResult;

  /// 领券按钮防重入 + 转链补全中标志,避免用户点太早弹「加载中」后无下文
  bool _buying = false;
  List<Product> similarGoods = [];

  /// 价格历史走势(查询失败时为空,静默降级不影响详情)
  PriceHistory _priceHistory = const PriceHistory();
  late Future<String> futureBuildData = initDatas();
  int curentSwaiperIndex = 0;
  final double _topAppbarHei = 0; // 顶部显影工具条的高度
  double _initImagesTopHei = 0; // 图片详情距离顶部的高度 (包含转态栏)
  bool _showToTopButton = false; // 显示返回顶部按钮
  bool _headerScrolled = false; // 主图滚走后切换为吸顶 tab 头部(参考站交互)

  late TabController _tabController;
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _swaperGlogbalKey = GlobalKey();
  final GlobalKey _detailImagesGlogbalKey = GlobalKey();

  ///「酷品推荐」文案:按当前商品标题去线报列表里匹配对应线报;
  ///匹配不到时用商品自己的标题(dtitle),再回退实时desc
  List<HdkXianbaoItem> _xianbaoItems = const [];

  ///大淘客实时线报(适配成 HdkXianbaoItem,linkSource='dtk')。
  ///大淘客商品详情 goodsId 与大淘客线报 productId 同属一套加密,且主图 O1CN
  ///指纹完全一致,是跨体系判同款最可靠的依据;优先于好单库线报匹配。
  List<HdkXianbaoItem> _dtkXbItems = const [];

  ///商品主图 + 线报图的 pHash 结果(O1CN 缺失时的同款兜底)。
  ///异步拉取后 setState 触发酷品推荐重算;拉取失败保持空,功能退化为原 O1CN+标题逻辑。
  ImgPhashResult _imgPhash = const ImgPhashResult();
  String _imgPhashKey = ''; //已拉取过的 (主图+线报图集合) 指纹,避免重复请求

  ///线报有效性检测已停用(活动页/会场链接无法转商品推广链但本身有效),不再缓存失效状态。

  /// 省钱方案(凑单建议 + 优惠最大化路径),来自海纳真实好价。
  /// null=还没加载/没结果,展示层回退原线报标题逻辑。
  HainaOffer? _offer;

  /// 用商品标题拉省钱方案(凑单 + 优惠最大化文案)
  Future<void> _loadOffer(String keyword) async {
    if (keyword.trim().isEmpty) return;
    final offer = await HainaOfferApi.fetch(keyword);
    if (offer != null && !offer.isEmpty && mounted) {
      setState(() => _offer = offer);
    }
  }

  /// 详情区「为你推荐」首选源:大淘客猜你喜欢接口(similar),按当前商品 ID
  /// 返回相似商品(实测牙膏详情返回参半/冷酸灵/舒适达等牙膏,远比标题搜索相关)。
  /// 返回空时才回退详情接口 similarList / 标题聚合搜索。
  Future<void> _loadSimilarRecommend(String goodsId) async {
    if (goodsId.trim().isEmpty) return;
    try {
      final list = await MyNewApiBySimilarProducts().request(R(
        showDefaultLoading: false,
        showErrorMsg: false,
        data: {'id': goodsId, 'size': '10'},
      ));
      if (!mounted || list.isEmpty) return;
      final selfId = widget.goodsId;
      final filtered =
          list.where((c) => c.goodsId.isEmpty || c.goodsId != selfId).toList();
      if (filtered.isNotEmpty) {
        setState(() => similarGoods = filtered);
      }
    } catch (_) {
      //猜你喜欢接口失败:保持现有 similarList/兜底推荐
    }
  }

  /// 详情区「为你推荐」兜底:详情接口 similarList 为空时,先按商品标题核心词
  /// 走聚合搜索(淘宝),搜不到再用通用词兜底,保证详情区始终有双列推荐卡,
  /// 不会停在「推荐加载中」空白。
  Future<void> _loadFallbackRecommend(String keyword) async {
    // 取核心词:去掉常见营销后缀,避免整句长标题搜不到结果
    var term = keyword.trim();
    for (final suffix in ['任选', '小样组合', '组合装', '正品', '官方旗舰店']) {
      term = term.replaceAll(suffix, ' ');
    }
    term = term.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (term.isEmpty) term = keyword.trim();

    // 依次尝试:标题核心词 -> 通用热词。任一命中即停止。
    final terms = <String>[if (term.isNotEmpty) term, '好物', '优惠券'];
    final selfId = widget.goodsId;
    for (final t in terms) {
      final result = await AggregateSearchPageApi.search(
        t,
        page: 1,
        pageSize: 10,
        platforms: const {'taobao'},
      );
      if (!mounted) return;
      final list = result.list
          .where((c) => c.goodsId.isEmpty || c.goodsId != selfId)
          .map((c) => c.toProduct())
          .toList();
      if (list.isNotEmpty && similarGoods.isEmpty) {
        setState(() => similarGoods = list);
        return;
      }
      if (similarGoods.isNotEmpty) return;
    }
  }

  ///按当前商品匹配同款线报:
  ///1) 主图 O1CN 指纹精确比对(跨"好单库线报ID / 大淘客详情goodsId"两套加密体系,
  ///   实测核桃/三全两边主图完全一致)——大淘客线报池优先,好单库线报池次之;
  ///2) 主图对不上(线报无图或商品主图缺失)时,回退标题核心词匹配兜底。
  ///不再做"线报是否有效"检测:活动页/会场链接无法转商品推广链,但本身有效,照常展示。
  HdkXianbaoItem? _matchedXianbaoFor(ProductModel product) {
    if (_xianbaoItems.isEmpty && _dtkXbItems.isEmpty) return null;
    //不排除任何线报,全部按有效展示
    bool linkUsable(HdkXianbaoItem it) => true;

    //取 O1CN 图片指纹做比对,避免 CDN 域名/尺寸后缀差异
    String picKey(String u) {
      final m = RegExp(r'(O1CN[0-9A-Za-z]+)').firstMatch(u);
      return m?.group(1) ?? u.trim();
    }

    //①主图精确比对:大淘客线报池优先(商品本身来自大淘客),再好单库线报池
    final mainPic = product.mainPic.trim();
    final mainKey = picKey(mainPic);
    final hasMainO1cn = mainPic.isNotEmpty && mainKey != mainPic;
    if (hasMainO1cn) {
      final key = mainKey;
      for (final pool in [_dtkXbItems, _xianbaoItems]) {
        for (final item in pool) {
          if (!linkUsable(item)) continue;
          final img = item.image.trim();
          if (img.isNotEmpty && picKey(img) == key) return item;
        }
      }
    }

    //②主图未命中:回退标题核心词匹配(兼容线报无图等情况)
    final title = product.dtitle.trim().isNotEmpty
        ? product.dtitle.trim()
        : product.title.trim();
    if (title.isEmpty) return null;

    //统一清洗:去掉促销前缀/符号/emoji,只留中英文数字,再抽取核心词
    String clean(String s) => s.replaceAll(
        RegExp(r'[【\[］】\]「」『』♥️🎀🔸‼️❤️❤\s‖|,，、/\\\-·.。!！:：()（）]+'), '');
    //核心词必须含至少2个连续中文字(品牌/品类名),纯规格词(120g/240ml/88vip)
    //不能算同款依据——否则不同品牌商品靠相同规格就串线报。
    bool isCoreWord(String s) => RegExp(r'[\u4e00-\u9fa5]{2,}').hasMatch(s);
    final cleanTitle = clean(title);
    if (cleanTitle.isEmpty) return null;

    //候选词:完整标题 + 切分片段 + 4~10字滑动窗口(线报标题常是商品标题的核心短词)
    final candidates = <String>{cleanTitle};
    for (final part in title.split(RegExp(r'[\s‖|,，、/\\\-【】\[\]「」]+'))) {
      final p = clean(part);
      if (p.length >= 4) candidates.add(p);
    }
    //4字即可命中「三全水饺」这类品牌+品类核心词;纯通用短词由下方黑名单排除
    const minLen = 4;
    final genericWords = <String>{
      '包邮', '早餐', '半成品', '速食', '任选', '官方', '旗舰', '组合', '优惠', '推荐',
      //纯品类/材质/规格词:不同品牌靠这些词串线报(如名创优品 vs 啄木鸟都叫"保暖内衣")
      '保暖内衣', '羊绒蚕丝', '秋衣秋裤', '加绒加厚', '儿童保暖', '纯棉', '德绒',
      '男士套装', '家居服', '上衣裤子', '加厚睡衣',
    };
    for (var i = 0; i + minLen <= cleanTitle.length; i++) {
      for (var len = 10; len >= minLen; len--) {
        if (i + len <= cleanTitle.length) {
          candidates.add(cleanTitle.substring(i, i + len));
        }
      }
    }

    //匹配:线报 headline 与商品标题互为子串,或共享足够长(>=4字)的核心词;
    //纯通用词(包邮/早餐/速食等)不算命中,避免不同商品串线报;
    //优先命中带可下单步骤的线报,避免挑到纯文字线报。
    HdkXianbaoItem? fallback;
    for (final item in [..._dtkXbItems, ..._xianbaoItems]) {
      if (!linkUsable(item)) continue; //链接已失效,跳过
      //主图差异排除:两边都有 O1CN 指纹但不同 → 铁定不是同款,跳过标题兜底。
      //(同款商品主图必然一致;这一步专治不同品牌靠"保暖内衣/羊绒蚕丝"等通用词串线报)
      final img = item.image.trim();
      final imgKey = picKey(img);
      if (hasMainO1cn && img.isNotEmpty && imgKey != img && imgKey != mainKey) {
        continue;
      }
      final h = clean(item.headline);
      if (h.length < minLen || genericWords.contains(h) || !isCoreWord(h))
        continue;
      bool hit = false;
      for (final c in candidates) {
        if (c.length >= minLen &&
            !genericWords.contains(c) &&
            isCoreWord(c) &&
            (h.contains(c) || c.contains(h))) {
          hit = true;
          break;
        }
      }
      if (!hit) continue;

      //pHash 二次确认(O1CN 缺失时的图片层兜底):
      //标题命中只是"候选",不能单独判同款。当 pHash 结果可用且主图无 O1CN 时,
      //若两张图被判定为不同图(汉明距离 >3),否决这条标题命中,专治不同品牌靠通用词串线报。
      //pHash 算不出(图床不支持/网络失败)返回 null,不否决,保持原逻辑避免功能退化。
      if (!hasMainO1cn && _imgPhash.hashes.isNotEmpty && img.isNotEmpty) {
        final same = _imgPhash.isSame(mainPic, img);
        if (same == false) continue; //明确不同图 → 否决
      }

      final hasStep = item.contentLines
          .any((s) => s.urls.isNotEmpty || s.itemIds.isNotEmpty);
      if (hasStep || item.url.trim().isNotEmpty) return item;
      fallback ??= item;
    }
    return fallback;
  }

  //线报链接有效性检测已停用:淘宝活动页/领券会场(pages.tmall.com/wow/a/act/...)
  //无法转成商品推广链,但链接本身有效,不能再判失效隐藏线报。

  bool _scrollListenerAdded = false;

  @override
  void initState() {
    super.initState();
    //参考站只有「商品 / 推荐」两个 tab
    _tabController = TabController(length: 2, vsync: this, initialIndex: 0);

    //线报池由首页提前加载并常驻；这里直接复用缓存，进详情页不再重复请求。
    final cached = ref.read(xianbaoPoolProvider).maybeWhen(
          data: (v) => v,
          orElse: () => null,
        );
    if (cached != null) {
      _xianbaoItems = cached.hdkItems;
      _dtkXbItems = cached.dtkItems;
    }
    //缓存还没回来时监听一次，回来后自动刷新酷品推荐。
    ref.listen<AsyncValue<XianbaoPool>>(xianbaoPoolProvider, (_, next) {
      next.whenData((pool) {
        if (!mounted) return;
        if (_xianbaoItems == pool.hdkItems && _dtkXbItems == pool.dtkItems) {
          return;
        }
        setState(() {
          _xianbaoItems = pool.hdkItems;
          _dtkXbItems = pool.dtkItems;
        });
        _loadImgPhash();
      });
    });
  }

  ///后台拉取商品主图 + 候选线报图的 pHash,供 O1CN 缺失时做同款兜底。
  ///只在 O1CN 真正缺失时才发请求(最省):当前商品主图有 O1CN 就跳过。
  Future<void> _loadImgPhash() async {
    final p = info;
    if (p == null) return;
    final mainPic = p.mainPic.trim();
    //主图有 O1CN 时走精确比对即可,不必算 pHash
    final hasO1cn = RegExp(r'O1CN[0-9A-Za-z]+').hasMatch(mainPic);
    if (hasO1cn) return;

    final urls = <String>{if (mainPic.isNotEmpty) mainPic};
    for (final item in [..._dtkXbItems, ..._xianbaoItems]) {
      final img = item.image.trim();
      if (img.isNotEmpty && !RegExp(r'O1CN[0-9A-Za-z]+').hasMatch(img)) {
        urls.add(img);
      }
    }
    if (urls.length < 2) return; //没有可比的线报图

    final key = urls.toList()..sort();
    final fingerprint = key.join('|');
    if (fingerprint == _imgPhashKey) return;
    _imgPhashKey = fingerprint;

    final result = await ImgPhashApi.fetch(key);
    if (!mounted || result.hashes.isEmpty) return;
    setState(() => _imgPhash = result);
  }

  void addScrollListener() {
    if (_scrollListenerAdded) return;
    _scrollListenerAdded = true;
    _scrollController.addListener(() {
      final scrollHeight = _scrollController.offset;

      //主图滚走后:头部从「悬浮圆形按钮」切换为「商品/推荐」吸顶 tab
      final shouldShowTab = scrollHeight > context.screenWidth * 0.55;
      if (shouldShowTab != _headerScrolled && mounted) {
        setState(() => _headerScrolled = shouldShowTab);
        _syncStatusBar();
      }

      //计算详情widget到顶部距离,联动 tab 选中态
      final detailCtx = _detailImagesGlogbalKey.currentContext;
      if (detailCtx == null) return;
      final topHei = getY(detailCtx);
      if (topHei <= _topAppbarHei + context.paddingTop) {
        if (_tabController.index != 1) _tabController.animateTo(1);
      } else {
        if (_tabController.index != 0) _tabController.animateTo(0);
      }
    });
  }

  // 顶部选项卡被切换
  void tabOnChange(int index) {
    if (index == 0) {
      //商品:回到顶部
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 600),
        curve: Curves.ease,
      );
    } else if (index == 1) {
      //推荐:滚动到「为你推荐」区块
      final ctx = _detailImagesGlogbalKey.currentContext;
      final target = ctx != null
          ? getY(ctx) - context.paddingTop - _topAppbarHei + 5
          : _initImagesTopHei - context.paddingTop - _topAppbarHei + 5;
      _scrollController.animateTo(
        target < 0 ? 0 : target,
        duration: const Duration(milliseconds: 600),
        curve: Curves.ease,
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scrollController.addListener(() {
      var scrollHeight = _scrollController.offset;
      if (scrollHeight >= 2) {
        ref.read(satteShowBackButton.notifier).state = false;
      } else {
        ref.read(satteShowBackButton.notifier).state = true;
      }
      var t = scrollHeight / (MediaQuery.of(context).size.width * 0.85);
      if (scrollHeight == 0) {
        t = 0;
      } else if (t > 1.0) {
        t = 1.0;
        _showToTopButton = true;
      } else if (scrollHeight < 200) {
        _showToTopButton = false;
      }
    });
  }

  /// 顶部未滚走时图片通栏,状态栏透明+白色图标;滚走后白色吸顶栏+深色图标
  void _syncStatusBar() {
    if (!mounted) return;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarColor: _headerScrolled
          ? (isDark ? const Color(0xFF121212) : Colors.white)
          : Colors.transparent,
      statusBarIconBrightness: _headerScrolled
          ? (isDark ? Brightness.light : Brightness.dark)
          : Brightness.light,
      statusBarBrightness: _headerScrolled
          ? (isDark ? Brightness.dark : Brightness.light)
          : Brightness.dark,
      systemNavigationBarColor: isDark ? const Color(0xFF121212) : Colors.white,
    ));
  }

  @override
  Widget build(BuildContext context) {
    _syncStatusBar();
    return Scaffold(
      body: FutureBuilder(
        future: AsyncMemoizer<String>().runOnce(() => futureBuildData),
        builder: (BuildContext context, AsyncSnapshot snapshot) {
          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            switchInCurve: Curves.fastOutSlowIn,
            child: snapshot.hasData
                ? buildCustomScrollViewShop()
                : snapshot.hasError
                    ? Center(
                        child: GestureDetector(
                          onTap: () {
                            //加载失败(如大淘客偶发限流10099)点击重试
                            setState(() {
                              futureBuildData = initDatas();
                            });
                          },
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              NoDataWidget(
                                title: snapshot.error?.errorMessage ?? '-',
                              ),
                              Text('点击重试',
                                  style: TextStyle(
                                      fontSize: 13, color: Colors.grey[600])),
                              const BackButton(),
                            ],
                          ),
                        ),
                      )
                    : const LoadingWidget(),
          );
        },
      ),
    );
  }

  Widget buildCustomScrollViewShop() {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: buildOpacityAppbar(),
      body: NotificationListener<LayoutChangedNotification>(
        onNotification: (notification) {
          if (_topAppbarHei == 0) {
            setState(() {
              _initImagesTopHei = getY(_detailImagesGlogbalKey.currentContext!);
            });
            addScrollListener();
          }
          return true;
        },
        child: Stack(
          children: <Widget>[
            ExtendedNestedScrollView(
              controller: _scrollController,
              headerSliverBuilder: (
                BuildContext context,
                bool innerBoxIsScrolled,
              ) {
                return <Widget>[
                  SliverToBoxAdapter(child: buildGoodsSwiper()),
                  buildSliverToBoxAdapterRank(),
                  buildSliverToBoxAdapterOne(),
                  buildSliverToBoxAdapterThree(),
                  buildSloganCapsule(),
                  buildTakeoutEntryCapsule(),
                  buildSliverToBoxAdapterFive(),
                  buildSliverToBoxAdapterSix(),
                  buildSliverToBoxAdapterPlaceholder(),
                  buildSliverToBoxAdapterShop(),
                  buildSliverToBoxAdapterPlaceholder(),
                  //价格走势紧邻「为你推荐」上方，先看完商品信息/好价再看历史价。
                  buildPriceHistoryCard(),
                ];
              },
              body: buildGoodsDetailImaegs(),
            ),

            // 返回顶部按钮(参考站样式:白圆 ︿ 顶部)
            Positioned(
              bottom: MediaQuery.of(context).padding.bottom + 60,
              right: 12,
              child: BackTopButton(
                onTap: () {
                  _scrollController.animateTo(
                    0,
                    duration: const Duration(milliseconds: 600),
                    curve: Curves.ease,
                  );
                },
              ),
            ).visible(_showToTopButton),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: EdgeInsets.only(
          left: 12,
          right: 12,
          bottom: context.paddingBottom,
          top: 12,
        ),
        decoration: BoxDecoration(color: context.cardColor),
        child: SingleChildScrollView(
          child: Column(
            children: [
              buildBottomRow(context),
            ],
          ),
        ),
      ),
    );
  }

  AddFavoritesParams get _addFavoritesParams {
    return AddFavoritesParams(
      productid: info!.goodsId,
      type: "淘宝",
      endtime: info!.couponEndTime,
      imageurl: info!.mainPic,
      title: info!.dtitle,
      amount: '${info!.originalPrice}',
      arrivalprice: '${info!.actualPrice}',
      shopname: info!.shopName,
      monthsales: info!.monthSales.toInt(),
      couponprice: info!.couponPrice.toDouble(),
      specialtext: info!.specialText
          .map((e) => e is String
              ? e.trim()
              : (e is Map ? (e['content']?.toString().trim() ?? '') : ''))
          .where((s) => s.isNotEmpty)
          .toList(),
    );
  }

  ///券链接对象是否无任何可用的跳转地址(空壳对象)
  bool _linkHasNoUrl(CouponLinkResult l) =>
      (l.couponClickUrl ?? '').trim().isEmpty &&
      (l.itemUrl ?? '').trim().isEmpty &&
      (l.shortUrl ?? '').trim().isEmpty &&
      (l.tpwd ?? '').trim().isEmpty &&
      (l.longTpwd ?? '').trim().isEmpty;

  ///打开购买链接
  ///优先级:领券下单链接 → 商品推广短链(itemUrl) → 推广短链(shortUrl) → 淘口令
  ///注意:无券商品(百亿补贴/直播价等)couponClickUrl 为空,但 itemUrl/shortUrl 一定有,
  ///同样能唤起淘宝App,不能因为没券就直接退化成"复制淘口令"。
  Future<void> _openCouponLink() async {
    if (_buying) return;
    var link = couponLinkResult;
    // 榜单/搜索秒开进来的商品,转链是后台异步补全的。用户点得早时 link 还没回来,
    // 这里主动同步补拉一次详情接口(带 PID 的推广链接),成功就直接继续打开,
    // 不再只弹一句「加载中」让用户点了没反应。
    if (link == null || _linkHasNoUrl(link)) {
      _buying = true;
      try {
        final relationId = ref.user?.relationId ?? '';
        final result = await MyNewApiDetailInfo().request(
          RequestParams(
            showDefaultLoading: false,
            showErrorMsg: false,
            urlParseFormat: (uri, queryParameters) => '$uri${widget.goodsId}',
            data: <String, dynamic>{
              "relationId": relationId.isEmpty ? null : relationId,
            },
          ),
        );
        final fetched = result.couponInfo;
        if (!_linkHasNoUrl(fetched)) {
          link = fetched;
          if (mounted) setState(() => couponLinkResult = fetched);
        }
      } catch (_) {
        // 转链失败走下面的兜底提示
      } finally {
        _buying = false;
      }
    }
    if (link == null || _linkHasNoUrl(link)) {
      // 【淘秒】等 superSearch 商品没有数字 id,详情接口拿不到券链接,
      // 但加密 goodsId 走大淘客「高效转链」能换到带自己 PID 的推广链接。
      _buying = true;
      try {
        final linked = await MyNewApiPrivilegeLink.fetch(widget.goodsId);
        if (linked != null && !_linkHasNoUrl(linked)) {
          link = linked;
          if (mounted) setState(() => couponLinkResult = linked);
        }
      } catch (_) {
        // 转链失败走下面的兜底提示
      } finally {
        _buying = false;
      }
    }
    if (link == null || _linkHasNoUrl(link)) {
      toast('暂无购买链接,请稍后再试');
      return;
    }
    // 领券即记账:券额=原价-券后价,累加到全局省钱账本(仿粉象"已帮你省了")
    final saved = (info?.originalPrice ?? 0) - (info?.actualPrice ?? 0);
    if (saved > 0) SavedMoneyStore.add(saved.toDouble());
    final candidates = <String>[
      link.couponClickUrl?.trim() ?? '',
      link.itemUrl?.trim() ?? '',
      link.shortUrl?.trim() ?? '',
    ].where((e) => e.isNotEmpty).toList();
    if (candidates.isNotEmpty) {
      await utils.openTaobao(candidates.first);
      return;
    }
    final tpwd = link.tpwd?.trim() ?? '';
    final tkl = tpwd.isNotEmpty ? tpwd : (link.longTpwd?.trim() ?? '');
    if (tkl.isNotEmpty) {
      await Clipboard.setData(ClipboardData(text: tkl));
      if (kIsWeb) {
        toast('该商品暂无优惠券,淘口令已复制:$tkl');
        return;
      }
      toast('该商品暂无优惠券,淘口令已复制,正在打开淘宝APP');
      // 走统一入口：原生显式包名唤端（带返回小把手），失败回退 scheme / https
      await TaobaoLauncher.openHome();
      return;
    }
    toast('暂无购买链接,请稍后再试');
  }

  ///分享商品:优先分享短链(分享不可用时降级为复制),无短链时回退到文案分享
  Future<void> _shareGoods() async {
    final shortUrl = couponLinkResult?.kuaiZhanUrl?.trim() ?? '';
    if (shortUrl.isNotEmpty) {
      try {
        await SharePlus.instance.share(
          ShareParams(text: shortUrl, title: '分享商品'),
        );
        return;
      } catch (e) {
        utils.copy(shortUrl, message: '分享不可用,短链已复制到剪贴板');
        return;
      }
    }
    final dtitle = info?.dtitle.trim() ?? '';
    final title = dtitle.isNotEmpty ? dtitle : (info?.title.trim() ?? '');
    final tpwd = couponLinkResult?.longTpwd?.trim() ?? '';
    final price = info?.actualPrice;
    final buffer = StringBuffer();
    if (title.isNotEmpty) buffer.writeln(title);
    if (price != null) buffer.writeln('券后价:¥$price');
    if (tpwd.isNotEmpty) {
      buffer.writeln('复制这条信息,打开淘宝APP即可领券购买:');
      buffer.writeln(tpwd);
    }
    final text = buffer.toString().trim();
    if (text.isEmpty) {
      toast('暂无可分享内容');
      return;
    }
    try {
      await SharePlus.instance.share(
        ShareParams(text: text, subject: title, title: '分享商品'),
      );
    } catch (e) {
      utils.copy(text, message: '分享不可用,内容已复制到剪贴板');
    }
  }

  ///参考站 wap 详情页同款底部购买按钮
  ///红→橙渐变全圆角胶囊;有券时两行(券后价 + 半透明划线原价 / 领券购买),
  ///无券时与网站 .c-buy 一致,只显示「立即购买」单行。
  static const List<Color> _kBuyGradient = <Color>[
    Color(0xFFFF1F4B),
    Color(0xFFFE3C35),
  ];

  Widget _buildBuyButton() {
    final hasCoupon = info!.couponPrice > 0;
    return Container(
      height: 46,
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: _kBuyGradient),
        borderRadius: BorderRadius.all(Radius.circular(23)),
      ),
      alignment: Alignment.center,
      child: hasCoupon
          ? Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: <Widget>[
                    Text('¥${_fmtPrice(info!.actualPrice)}',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            height: 1.0)),
                    const SizedBox(width: 4),
                    Text('¥${_fmtPrice(info!.originalPrice)}',
                        style: TextStyle(
                            color: Colors.white.withValues(alpha: .6),
                            fontSize: 11,
                            decoration: TextDecoration.lineThrough,
                            decorationColor: Colors.white.withValues(alpha: .6),
                            height: 1.0)),
                  ],
                ),
                const SizedBox(height: 3),
                const Text('领券购买',
                    style: TextStyle(
                        color: Colors.white, fontSize: 12, height: 1.0)),
              ],
            )
          : const Text('立即购买',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold)),
    );
  }

  Widget buildBottomRow(BuildContext context) {
    return Row(
      children: <Widget>[
        InkWell(
          onTap: _shareGoods,
          child: const _BottomActionItem(icon: Icons.share, label: '分享'),
        ),
        const SizedBox(width: 20),
        FavoriteAddBtn.vertical(_addFavoritesParams),
        const SizedBox(width: 16),
        // 省钱助手入口:省钱攻略 / 跨平台比价 / 商品百科
        InkWell(
          onTap: () => SavingsHubSheet.show(context, info?.dtitle ?? ''),
          child: const _BottomActionItem(
              icon: Icons.savings_outlined, label: '省钱'),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: InkWell(
            onTap: () async {
              await _openCouponLink();
            },
            borderRadius: const BorderRadius.all(Radius.circular(23)),
            child: _buildBuyButton(),
          ),
        ),
      ],
    );
  }

  // 详情区:始终展示「❤ 为你推荐」双列商品卡(参考站同款),数据来自详情接口
  // similarList,为空时由 _loadFallbackRecommend 按标题聚合搜索兜底;不再显示
  // 「宝贝详情/暂无图文」的空白块。
  Widget buildGoodsDetailImaegs() {
    final list = similarGoods.take(10).toList();
    return Container(
      key: _detailImagesGlogbalKey,
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: [
          // 红心 + 为你推荐(居中,参考站样式)
          Container(
            margin: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.max,
              children: [
                Icon(Icons.favorite, color: Color(0xFFFC3F78), size: 18),
                SizedBox(width: 6),
                Text(
                  '为你推荐',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ],
            ),
          ),
          if (list.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: Text('推荐加载中...')),
            )
          else
            GridView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              physics: const NeverScrollableScrollPhysics(),
              shrinkWrap: true,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 0.66,
              ),
              itemCount: list.length,
              itemBuilder: (context, index) => WaterfallGoodsCard(list[index]),
            ),
        ],
      ),
    );
  }

  // 店铺信息
  Widget buildSliverToBoxAdapterShop({bool isSliver = true}) {
    final hasShop = info!.shopName.trim().isNotEmpty;
    var widget = hasShop
        ? containerWarp(
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: context.isDarkModel
                    ? const Color(0xFF242631)
                    : Colors.white,
                borderRadius: const BorderRadius.all(Radius.circular(8)),
              ),
              child: Row(
                children: [
                  //店铺logo
                  ClipRRect(
                    borderRadius: const BorderRadius.all(Radius.circular(6)),
                    child: info!.shopLogo.isNotEmpty
                        ? ImageView(
                            image: MyImage.network(
                              url: info!.shopLogo,
                              params: ImageParams(
                                  width: 46, height: 46, fit: BoxFit.cover),
                            ),
                          )
                        : Container(
                            width: 46,
                            height: 46,
                            color: const Color(0xFFFFEEEE),
                            alignment: Alignment.center,
                            child: const Icon(Icons.storefront,
                                size: 24, color: Color(0xFFE02020)),
                          ),
                  ),
                  const SizedBox(width: 10),
                  //店名 + 三项评分
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(info!.shopName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF222222))),
                        const SizedBox(height: 5),
                        Text.rich(
                          TextSpan(children: [
                            _scoreSpan('描述: ', info!.descScore),
                            const TextSpan(text: '   '),
                            _scoreSpan('卖家: ', info!.serviceScore),
                            const TextSpan(text: '   '),
                            _scoreSpan('物流: ', info!.shipScore),
                          ]),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  //红色「全部商品」胶囊:店铺转链后唤起淘宝进店
                  GestureDetector(
                    onTap: _openShopAllGoods,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 7),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(colors: [
                          Color(0xFFFF7A66),
                          Color(0xFFFE2E46),
                        ]),
                        borderRadius: BorderRadius.all(Radius.circular(16)),
                      ),
                      child: const Text('全部商品',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600)),
                    ),
                  ),
                ],
              ),
            ),
            height: 12,
          )
        : const SizedBox.shrink();
    if (!isSliver) {
      return widget;
    }
    return SliverToBoxAdapter(child: widget);
  }

  ///店铺评分片段:灰色 label + 深色数值
  TextSpan _scoreSpan(String label, num score) {
    return TextSpan(
      text: label,
      style: const TextStyle(color: Colors.grey, fontSize: 12),
      children: [
        TextSpan(
          text: '$score',
          style: const TextStyle(
              color: Color(0xFF333333),
              fontSize: 12,
              fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  ///「全部商品」:进入应用内「商家店铺」页,浏览该店铺的推广商品(大淘客 api/goods/list-by-shop)
  void _openShopAllGoods() {
    final info = this.info;
    if (info == null || info.sellerId.trim().isEmpty) {
      toast('店铺信息加载中,请稍后再试');
      return;
    }
    context.navToWidget(
        to: ShopPage(
      sellerId: info.sellerId,
      shopName: info.shopName,
      shopLogo: info.shopLogo,
      shopType: info.shopType,
      descScore: info.descScore,
      serviceScore: info.serviceScore,
      shipScore: info.shipScore,
    ));
  }

  // 占位
  Widget buildSliverToBoxAdapterPlaceholder({bool isSliver = true}) {
    Widget widget = Container(height: 12);
    if (!isSliver) {
      return widget;
    }
    return SliverToBoxAdapter(child: Container(height: 12));
  }

  // 第六行,酷品推荐:
  // 1) 同款优惠线报命中 -> 直接展示线报的完整购买步骤(逐行文案 + 马上抢按钮 + 复制),
  //    与「优惠线报」页同一套数据/转链,佣金走用户自己的PID;
  // 2) 否则 -> 什么值得买当天淘系好价(省钱攻略);
  // 3) 都没有 -> 回退商品标题。
  Widget buildSliverToBoxAdapterSix({bool isSliver = true}) {
    final offer = _offer;
    final hasOffer = offer != null && !offer.isEmpty;
    final dtitle = info!.dtitle.trim();
    final ownTitle = dtitle.isNotEmpty ? dtitle : info!.title.trim();
    final matchedXianbao = _matchedXianbaoFor(info!);
    //线报链接有效性检测已停用:活动页/会场链接照常展示,不再异步校验。

    Widget content;
    String titleText;

    if (matchedXianbao != null) {
      //同款线报:渲染完整购买步骤(和优惠线报页一致)
      titleText = '－ 酷品推荐 －';
      content = _buildXianbaoSteps(matchedXianbao);
    } else {
      //无同款线报:省钱攻略(海纳当天好价)或大淘客详情 desc(达人推荐种草文案)。
      //desc 是 product-detail-all 返回的达人推荐语,比商品标题信息更全;为空再回退标题。
      final descText = info!.desc.trim();
      final fallbackText = descText.isNotEmpty
          ? descText
          : (ownTitle.isNotEmpty ? ownTitle : descText);
      final List<TextSpan> spans = <TextSpan>[];
      final String copyText;
      if (hasOffer) {
        titleText = '－ 省钱攻略 －';
        copyText = offer.copyText.isNotEmpty ? offer.copyText : offer.content;
        if (offer.savingTip.isNotEmpty) {
          spans.add(TextSpan(
            text: offer.savingTip,
            style: const TextStyle(
                color: Colors.redAccent,
                fontWeight: FontWeight.bold,
                height: 1.5),
          ));
          if (offer.content.isNotEmpty) spans.add(const TextSpan(text: '\n'));
        }
        if (offer.content.isNotEmpty) {
          spans.add(TextSpan(
            text: offer.content,
            style: const TextStyle(color: Colors.grey, height: 1.5),
          ));
        }
      } else {
        titleText = '－ 酷品推荐 －';
        copyText = fallbackText;
        spans.add(TextSpan(
          text: fallbackText,
          style: const TextStyle(color: Colors.grey, height: 1.4),
        ));
      }
      spans.add(TextSpan(
        text: '【复制】',
        style: const TextStyle(color: Colors.blue),
        recognizer: TapGestureRecognizer()..onTap = () => utils.copy(copyText),
      ));
      content = FSuper(
        lightOrientation: FLightOrientation.LeftBottom,
        textAlign: TextAlign.start,
        spans: spans,
      );
    }

    final widget = containerWarp(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Text(titleText,
                style: TextStyle(color: Colors.grey, fontSize: 14)),
          ),
          const SizedBox(height: 10),
          content,
        ],
      ),
      height: 12,
    );
    if (!isSliver) {
      return widget;
    }
    return SliverToBoxAdapter(child: widget);
  }

  ///渲染同款线报的完整购买步骤:
  ///普通行=文案;含链接/动态商品ID的行=马上抢按钮(走 hdkOpenUrl 转链);
  ///末尾复制按钮=把标记转成带自己PID的推广链接后再复制。
  Widget _buildXianbaoSteps(HdkXianbaoItem item) {
    final lines = item.contentLines;
    final hasAnyButton =
        lines.any((s) => s.urls.isNotEmpty || s.itemIds.isNotEmpty) ||
            item.url.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final seg in lines) ...[
          if (seg.text.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: SelectableText(seg.text,
                  style: const TextStyle(
                      fontSize: 14, height: 1.45, color: Colors.grey)),
            ),
          for (final url in seg.urls)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: _xianbaoGrabButton(url: url, source: item.linkSource),
            ),
          for (final iid in seg.itemIds)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: _xianbaoGrabButton(itemId: iid, source: item.linkSource),
            ),
        ],
        if (!hasAnyButton && item.url.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: _xianbaoGrabButton(
                url: item.url.trim(), source: item.linkSource),
          ),
        const SizedBox(height: 6),
        GestureDetector(
          onTap: () => _copyXianbaoWithLinks(item),
          child: const Text('【复制文案】',
              style: TextStyle(color: Colors.blue, fontSize: 14)),
        ),
      ],
    );
  }

  Widget _xianbaoGrabButton(
      {String url = '', String itemId = '', String source = 'hdk'}) {
    return GestureDetector(
      onTap: () => hdkOpenUrl(context, ref, url,
          itemId: itemId, source: source, title: '线报详情'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 4),
        decoration: BoxDecoration(
          color: context.isDarkModel
              ? const Color(0xFF242631)
              : Colors.white,
          border: Border.all(color: const Color(0xFFFC3650), width: 1),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text('马上抢',
            style: TextStyle(
                fontSize: 14,
                color: context.isDarkModel
                    ? const Color(0xFFFF5A6E)
                    : const Color(0xFFFC3650))),
      ),
    );
  }

  ///复制线报购买文案:把商品标记经服务端转成带自己PID的推广链接后再复制
  Future<void> _copyXianbaoWithLinks(HdkXianbaoItem item) async {
    String text;
    try {
      text = await item.copyTextWithLinks;
    } catch (_) {
      text = item.copyText;
    }
    //Web 端 HTTP 非安全上下文 navigator.clipboard 被禁用,只用 textarea 兜底,
    //绝不调用原生 Clipboard.setData(会触发未实现的 MethodChannel)
    if (kIsWeb) {
      webCopyText(text);
    } else {
      utils.copy(text);
    }
  }

  // 第五行,优惠券横幅(红底+金额+有效期+金色"领"圆钮);无券商品不展示
  Widget buildSliverToBoxAdapterFive({bool isSliver = true}) {
    if (info!.couponPrice <= 0) {
      return isSliver
          ? const SliverToBoxAdapter(child: SizedBox.shrink())
          : const SizedBox.shrink();
    }
    final couponPrice = _fmtPrice(info!.couponPrice);
    final widget = containerWarp(
      InkWell(
        onTap: () async {
          await _openCouponLink();
        },
        child: Container(
          height: 72,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [
              Color.fromRGBO(255, 138, 118, 1.0),
              Color.fromRGBO(254, 46, 70, 1.0),
            ]),
            borderRadius: BorderRadius.all(Radius.circular(8)),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: <Widget>[
                        const Text('¥',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.bold)),
                        const SizedBox(width: 2),
                        Text(couponPrice,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 24,
                                fontWeight: FontWeight.bold)),
                        const SizedBox(width: 6),
                        const Text('优惠券',
                            style:
                                TextStyle(color: Colors.white, fontSize: 14)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '有效期至 ${getTimeStr(info!.couponEndTime)}',
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 11),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              //票券虚线分隔(对齐参考图)
              SizedBox(
                width: 1.5,
                height: 44,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(
                    6,
                    (i) => Container(
                      width: 1.5,
                      height: 4,
                      color: Colors.white.withValues(alpha: .55),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: const BorderRadius.all(Radius.circular(20)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: .08),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Text('立即领券',
                    style: TextStyle(
                        color: Color.fromRGBO(254, 46, 70, 1.0),
                        fontSize: 16,
                        fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
      height: 12,
    );
    if (!isSliver) {
      return widget;
    }
    return SliverToBoxAdapter(child: widget);
  }

  // 第三行,标题(与大淘客网站一致:优先 dtitle 短标题,空才回退 title 长标题)
  Widget buildSliverToBoxAdapterThree({bool isSliver = true}) {
    final displayTitle = info!.dtitle.trim().isNotEmpty
        ? info!.dtitle.trim()
        : info!.title.trim();
    var widget = containerWarp(
      SizedBox(
        width: context.screenWidth,
        child: DrawableStartText(
          key: ValueKey(displayTitle), //标题从长变短时强制重建,避免自绘缓存旧文字
          lettersCountOfAfterImage: displayTitle.length,
          assetImage: info!.shopType == 1
              ? 'assets/icons/tianmao2.png'
              : 'assets/icons/taobao2.png',
          text: ' $displayTitle',
          textStyle: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color:
                  context.isDarkModel ? Colors.white : const Color(0xFF222222),
              height: 1.35),
        ),
      ),
      height: 20,
    );
    if (!isSliver) {
      return widget;
    }
    return SliverToBoxAdapter(child: widget);
  }

  // 第二行,原价+销量(已并入价格行,保留兼容)
  Widget buildSliverToBoxAdapterTwo({bool isSliver = true}) {
    var widget = containerWarp(
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          FSuper(
            lightOrientation: FLightOrientation.LeftBottom,
            spans: <TextSpan>[
              TextSpan(
                text: '原价 ¥ ${info!.originalPrice}',
                style: const TextStyle(
                  color: Colors.grey,
                  decoration: TextDecoration.lineThrough,
                ),
              ),
            ],
          ),
          FSuper(
            lightOrientation: FLightOrientation.LeftBottom,
            text: '已售 ${info!.monthSales}',
          ),
        ],
      ),
    );
    if (!isSliver) {
      return widget;
    }
    return SliverToBoxAdapter(child: widget);
  }

  // 价格行:券后价(大红字)+划线原价+月销
  String _fmtPrice(num v) {
    final s = v.toString();
    return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
  }

  ///已售富文本:参考站 wap 详情页「已售1万+件」——
  ///「已售」「件」灰色,中间数字(含 万+)红色。
  Widget _buildSoldText() {
    final v = info!.monthSales;
    final String numberPart;
    if (v >= 10000) {
      numberPart = '${(v / 10000).floor()}万+';
    } else {
      numberPart = '$v';
    }
    return RichText(
      text: TextSpan(
        style: const TextStyle(color: Colors.grey, fontSize: 12),
        children: <TextSpan>[
          const TextSpan(text: '已售'),
          TextSpan(
            text: numberPart,
            style: const TextStyle(
              color: Color(0xFFE02020),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const TextSpan(text: '件'),
        ],
      ),
    );
  }

  ///卖点文案:接口 specialText[0](兼容 String 和 {content:...} 两种格式)
  String? get _goodsSlogan {
    for (final e in info!.specialText) {
      final s = e is String
          ? e.trim()
          : (e is Map ? (e['content']?.toString().trim() ?? '') : '');
      if (s.isNotEmpty) return s;
    }
    return null;
  }

  ///疯抢榜横幅:黄色渐变底 + 红色「疯抢榜」标 + 「xxx热销排行第N名」+ 白色「查看>」胶囊
  ///仅当详情接口返回了细分类目排名(subdivisionRank/subdivisionName)时展示
  Widget buildSliverToBoxAdapterRank({bool isSliver = true}) {
    final rank = info!.subdivisionRank;
    final name = info!.subdivisionName.trim();
    final hasRank = rank > 0 && name.isNotEmpty;
    final widget = hasRank
        ? containerWarp(
            InkWell(
              onTap: () {
                //跳该品类热销榜(大淘客细分类目榜)
                context.navToWidget(
                    to: SubdivisionRankPage(
                  subdivisionId: '${info!.subdivisionId}',
                  subdivisionName: name,
                ));
              },
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(colors: [
                    Color(0xFFFFF8E1),
                    Color(0xFFFFE9B0),
                  ]),
                  borderRadius: BorderRadius.all(Radius.circular(8)),
                ),
                child: Row(
                  children: [
                    //红色「疯抢榜」原版logo(用户提供图,金疯抢+红圆卷+金榜)
                    Image.asset('assets/icons/rank_fengqiang_logo.png',
                        height: 22, fit: BoxFit.contain),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          text: '$name热销排行第 ',
                          style: const TextStyle(
                              fontSize: 13, color: Color(0xFF333333)),
                          children: [
                            TextSpan(
                              text: '$rank',
                              style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFFE02020)),
                            ),
                            const TextSpan(
                              text: ' 名',
                              style: TextStyle(
                                  fontSize: 13, color: Color(0xFF333333)),
                            ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 4),
                    //右侧金色羽毛装饰(参考站样式)
                    const SizedBox(
                      width: 40,
                      height: 44,
                      child: CustomPaint(painter: _RankBannerFeatherPainter()),
                    ),
                    const SizedBox(width: 6),
                    //白色「查看 >」胶囊:点击跳该品类热销榜
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.all(Radius.circular(12)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('查看',
                              style: TextStyle(
                                  fontSize: 12, color: Color(0xFFB47A00))),
                          Icon(Icons.chevron_right,
                              size: 14, color: Color(0xFFB47A00)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            height: 10,
          )
        : const SizedBox.shrink();
    if (!isSliver) {
      return widget;
    }
    return SliverToBoxAdapter(child: widget);
  }

  ///粉色卖点胶囊:「🛒 任选」样式,取接口 specialText[0]
  ///注意:Sliver 交叉轴是 tight 约束,Container 会被撑满通栏,
  ///必须用 Align 收窄到内容宽度,呈现为贴内容的小药丸
  Widget buildSloganCapsule({bool isSliver = true}) {
    final slogan = _goodsSlogan;
    final widget = (slogan == null)
        ? const SizedBox.shrink()
        : containerWarp(
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: const BoxDecoration(
                  color: Color(0xFFFFECEC),
                  borderRadius: BorderRadius.all(Radius.circular(12)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.shopping_cart_outlined,
                        size: 12, color: Color(0xFFE02020)),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(slogan,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFFE02020),
                              fontWeight: FontWeight.w500)),
                    ),
                  ],
                ),
              ),
            ),
            height: 8,
          );
    if (!isSliver) {
      return widget;
    }
    return SliverToBoxAdapter(child: widget);
  }

  ///外卖入口胶囊(仿「淘金币频道抵扣0.1元」药丸样式):
  ///美团用参考站黄圆图标,淘宝闪购用橙红圆图标,点击进各自外卖频道页
  Widget buildTakeoutEntryCapsule() {
    return SliverToBoxAdapter(
      child: containerWarp(
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Row(
            children: [
              Expanded(
                child: _takeoutCapsule(
                  label: '美团外卖',
                  icon: 'assets/images/grid_mt.png',
                  bg: const Color(0xFFFFF7DE),
                  text: const Color(0xFFB8860B),
                  onTap: () => context.navToWidget(
                      to: const takeout.TakeoutPage(
                          platform: 'mt', title: '美团外卖')),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _takeoutCapsule(
                  label: '淘宝闪购',
                  icon: 'assets/images/grid_sg.png',
                  bg: const Color(0xFFFFF0E8),
                  text: const Color(0xFFE04A10),
                  onTap: () => context.navToWidget(
                      to: const takeout.TakeoutPage(
                          platform: 'elm', title: '淘宝闪购')),
                ),
              ),
            ],
          ),
        ),
        height: 8,
      ),
    );
  }

  Widget _takeoutCapsule({
    required String label,
    required String icon,
    required Color bg,
    required Color text,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(icon, width: 18, height: 18, fit: BoxFit.contain),
            const SizedBox(width: 6),
            Expanded(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12, color: text, fontWeight: FontWeight.w500)),
            ),
            const Icon(Icons.chevron_right, size: 14, color: Color(0xFFBBBBBB)),
          ],
        ),
      ),
    );
  }

  Widget buildSliverToBoxAdapterOne({bool isSliver = true}) {
    final widget = containerWarp(
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Text('¥',
              style: const TextStyle(
                  color: Color(0xFFFF2B22),
                  fontSize: 18,
                  fontWeight: FontWeight.bold)),
          Text(_fmtPrice(info!.actualPrice),
              style: const TextStyle(
                  color: Color(0xFFFF2B22),
                  fontSize: 32,
                  fontWeight: FontWeight.w900)),
          const SizedBox(width: 8),
          Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Text('原价¥${_fmtPrice(info!.originalPrice)}',
                  style: const TextStyle(color: Colors.grey, fontSize: 14)),
              // 一整条贯穿的划线(比 TextDecoration.lineThrough 在 Web/部分字体下更连贯)
              Positioned(
                left: 0,
                right: 0,
                child: Container(
                  height: 1,
                  color: Colors.grey.withValues(alpha: .7),
                ),
              ),
            ],
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: _buildSoldText(),
          ),
        ],
      ),
      height: 10,
    );
    if (!isSliver) {
      return widget;
    }
    return SliverToBoxAdapter(child: widget);
  }

  /// 价格历史走势卡片:历史低价徽章 + 自绘折线 + 最低/最高标注。
  /// 少于2个快照点时静默隐藏(冷启动期间不占位、不误导)。
  Widget buildPriceHistoryCard() {
    if (!_priceHistory.hasData) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    final h = _priceHistory;
    final isDark = context.isDarkModel;
    final cardBg = isDark ? const Color(0xFF242631) : Colors.white;
    final titleColor = isDark ? Colors.white : const Color(0xFF222222);
    final subColor = isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    return SliverToBoxAdapter(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: .08)
                : const Color(0xFFF0EDF7),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.show_chart,
                    size: 17, color: const Color(0xFF6A4FE0)),
                const SizedBox(width: 6),
                Text('价格走势',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: titleColor)),
                const Spacer(),
                if (h.isLowest)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFEBEE),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text('历史低价',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFE53935))),
                  )
                else if (h.dropFromMax > 0)
                  Text('较最高降 ¥${_fmtPrice(h.dropFromMax)}',
                      style: TextStyle(fontSize: 11, color: subColor)),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 64,
              child: CustomPaint(
                painter: _PriceTrendPainter(
                  points: h.points.map((e) => e.price).toList(),
                  lineColor: const Color(0xFF6A4FE0),
                  isDark: isDark,
                ),
                size: Size.infinite,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('最低 ¥${_fmtPrice(h.minPrice)}',
                    style: TextStyle(fontSize: 11, color: subColor)),
                Text('${h.count} 次记录',
                    style: TextStyle(fontSize: 11, color: subColor)),
                Text('最高 ¥${_fmtPrice(h.maxPrice)}',
                    style: TextStyle(fontSize: 11, color: subColor)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget containerWarp(Widget child, {double height = 0}) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 12, vertical: height),
      child: child,
    );
  }

  // 轮播
  Widget buildGoodsSwiper() {
    var swiper = Swiper(
      key: _swaperGlogbalKey,
      autoplay: getImages().isNotEmpty,
      duration: 1000,
      loop: true,
      itemBuilder: (BuildContext context, int index) {
        return ImageView(
          image: MyImage.network(
            url: getImages().get(index),
            params: ImageParams(
              width: double.infinity,
              height: context.screenWidth,
              fit: BoxFit.cover,
            ),
          ),
        );
      },
      onIndexChanged: (index) {
        setState(() {
          curentSwaiperIndex = index;
        });
      },
      itemCount: getImages().length,
    );

    return Stack(
      children: <Widget>[
        buildContainer(swiper: swiper),

        // 参考站同款「刚领券购买」氛围滚动条:叠在主图左下角,3秒切换一条
        // (网站端分钟数也是 Math.random 随机,这里保持同样行为)
        if (getImages().isNotEmpty)
          Positioned(
            left: 10,
            bottom: 12,
            child: const BuyHistoryTicker(),
          ),

        Positioned(
          right: 12,
          bottom: 12,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.black26.withValues(alpha: .3),
              borderRadius: const BorderRadius.all(Radius.circular(5)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            child: Text(
              '${curentSwaiperIndex + 1} / ${getImages().length}',
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }

  /// 返回:优先退掉当前页;无路由栈时兜底回首页(iOS 无系统返回键必须有入口)
  void _back() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      context.go('/home');
    }
  }

  /// 右上角「···」菜单:首页 / 搜索
  Widget _moreButton({required bool scrolled}) {
    return PopupMenuButton<String>(
      tooltip: '',
      padding: EdgeInsets.zero,
      color: context.cardColor,
      icon: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color:
              scrolled ? Colors.black87.withValues(alpha: .45) : Colors.black45,
        ),
        child: const Icon(Icons.more_horiz, color: Colors.white, size: 22),
      ),
      offset: const Offset(0, 40),
      onSelected: (value) {
        if (value == 'home') {
          context.go('/home');
        } else if (value == 'search') {
          context.navToWidget(to: const SearchPage());
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem<String>(
          value: 'home',
          child: Row(
            children: [
              Icon(Icons.home_outlined, size: 18),
              SizedBox(width: 8),
              Text('首页'),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'search',
          child: Row(
            children: [
              Icon(Icons.search, size: 18),
              SizedBox(width: 8),
              Text('搜索'),
            ],
          ),
        ),
      ],
    );
  }

  // 顶部显影appbar:未滚动透明悬浮圆钮,滚走后白色吸顶「商品/推荐」
  AppBar buildOpacityAppbar() {
    final scrolled = _headerScrolled;
    return AppBar(
      automaticallyImplyLeading: false,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      backgroundColor: scrolled
          ? (Theme.of(context).brightness == Brightness.dark
              ? const Color(0xFF121212)
              : Colors.white)
          : Colors.transparent,
      toolbarHeight: 52,
      //iOS 没有系统返回键,深链打开时路由栈为空 → 固定按钮并兜底回首页
      leading: Padding(
        padding: const EdgeInsets.only(left: 12),
        child: GestureDetector(
          onTap: _back,
          behavior: HitTestBehavior.opaque,
          child: Center(
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scrolled
                    ? Colors.black87.withValues(alpha: .45)
                    : Colors.black45,
              ),
              child:
                  const Icon(Icons.chevron_left, color: Colors.white, size: 26),
            ),
          ),
        ),
      ),
      title: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOut,
        child: scrolled
            ? SizedBox(
                key: const ValueKey('tabbar'),
                height: 52,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 240),
                    child: TabBar(
                      tabs: const [Tab(text: '商品'), Tab(text: '推荐')],
                      controller: _tabController,
                      onTap: tabOnChange,
                      dividerColor: Colors.transparent,
                      isScrollable: true,
                      labelPadding: const EdgeInsets.symmetric(horizontal: 22),
                      labelColor:
                          Theme.of(context).brightness == Brightness.dark
                              ? Colors.white
                              : Colors.black87,
                      unselectedLabelColor: Colors.grey,
                      labelStyle: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w600),
                      unselectedLabelStyle: const TextStyle(fontSize: 15),
                      indicatorSize: TabBarIndicatorSize.label,
                      indicator: const UnderlineTabIndicator(
                        borderSide: BorderSide(
                          color: Color(0xFFF7436A),
                          width: 3,
                        ),
                        insets: EdgeInsets.only(bottom: 6),
                      ),
                    ),
                  ),
                ),
              )
            : const SizedBox(key: ValueKey('empty')),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Center(child: _moreButton(scrolled: scrolled)),
        ),
      ],
    );
  }

  Widget buildContainer({Widget? swiper, double? width}) {
    return SizedBox(height: width ?? context.screenWidth, child: swiper);
  }

  String getTimeStr(String time) {
    return DateUtil.formatDateStr(time, format: DateFormats.y_mo_d);
  }

  List<String> getImages() {
    //库外商品(AI卡片/剪贴板识别)只带 mainPic，没有大淘客详情接口的 imgs。
    //优先 imgs，为空回退 mainPic；并过滤空串，避免空串被当成一张图显示成灰块。
    var str = info!.imgs.trim();
    if (str.isEmpty) str = info!.mainPic.trim();
    if (str.isEmpty) return const <String>[];
    return str
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  String getCatName(String fqcat) {
    var cats = <String>[
      '女装',
      '男装',
      '内衣',
      '美妆',
      '配饰',
      '鞋品',
      '箱包',
      '儿童',
      '母婴',
      '居家',
      '美食',
      '数码',
      '家电',
      '其他',
      '车品',
      '文体',
      '宠物',
    ];
    return cats[int.parse(fqcat) - 1];
  }

  /// 列表预传商品秒开后,后台静默补全券链接/相似商品。
  /// 首屏已用卡片数据渲染,这里失败不影响浏览,领取按钮在补全后可正常跳转。
  Future<void> _refillDetailInBackground() async {
    try {
      final relationId = ref.user?.relationId ?? '';
      final result = await MyNewApiDetailInfo().request(
        RequestParams(
          showDefaultLoading: false,
          showErrorMsg: false,
          urlParseFormat: (uri, queryParameters) => '$uri${widget.goodsId}',
          data: <String, dynamic>{
            "relationId": relationId.isEmpty ? null : relationId,
          },
        ),
      );
      if (!mounted) return;
      setState(() {
        //券链接始终以接口返回为准(佣金归自己的PID)
        couponLinkResult = result.couponInfo;
        //相似商品用接口数据补全秒开时的空列表
        if (result.similarProducts.isNotEmpty) {
          similarGoods = result.similarProducts;
        }
        //店铺卡片字段:秒开用的列表卡片不含 logo/评分,这里从详情接口回填,
        //否则店铺头部一直是占位图和 0 分。只覆盖店铺字段,不动主图/价格等已渲染数据。
        final full = result.info;
        if (info != null && full != null) {
          info = info!.copyWith(
            shopName: full.shopName.trim().isNotEmpty
                ? full.shopName
                : info!.shopName,
            shopLogo: full.shopLogo.isNotEmpty ? full.shopLogo : info!.shopLogo,
            descScore: full.descScore > 0 ? full.descScore : info!.descScore,
            serviceScore:
                full.serviceScore > 0 ? full.serviceScore : info!.serviceScore,
            shipScore: full.shipScore > 0 ? full.shipScore : info!.shipScore,
            dsrScore: full.dsrScore > 0 ? full.dsrScore : info!.dsrScore,
            sellerId: full.sellerId.isNotEmpty ? full.sellerId : info!.sellerId,
            shopType: full.shopType != 0 ? full.shopType : info!.shopType,
            //达人推荐文案(酷品推荐无同款线报时展示),列表卡片没有该字段
            desc: full.desc.trim().isNotEmpty ? full.desc : info!.desc,
            //标题:列表卡片给的是长 title,详情接口的 dtitle 短标题才与网站一致,
            //这里回填保证详情页标题区/推荐区都用同一套短标题。
            dtitle: full.dtitle.trim().isNotEmpty ? full.dtitle : info!.dtitle,
            title: full.title.trim().isNotEmpty ? full.title : info!.title,
          );
        }
      });
      //「为你推荐」首选大淘客猜你喜欢接口(比详情 similarList 更相关),失败再按标题兜底
      _loadSimilarRecommend(widget.goodsId);
      if (similarGoods.isEmpty) {
        final t = info?.dtitle.trim().isNotEmpty == true
            ? info!.dtitle
            : info?.title ?? '';
        _loadFallbackRecommend(t);
      }
    } catch (_) {
      //库外商品/网络异常:保持卡片数据,点击领取时静默补拉链接后跳淘宝
      final t = info?.dtitle.trim().isNotEmpty == true
          ? info!.dtitle
          : info?.title ?? '';
      _loadFallbackRecommend(t);
    }
  }

  ///CMS 到手价比价:openapi 券后价只算券,不含淘宝平台促销(如超级立减),
  ///官网/CMS 的 actualPrice 才是用户真实到手价(例:润丝丹 69-20立减-30券=19,openapi 只有 39)。
  ///CMS 更低时用它覆盖显示,价格与官网一致;CMS 更贵/失败则保持原价不动。
  Future<void> _alignCheapestPrice() async {
    final gid = widget.goodsId.trim();
    if (gid.isEmpty) return;
    try {
      final cms = await MyNewApiByCmsGoodsDetails.fetch(gid);
      if (!mounted || cms == null) return;
      final cur = info;
      if (cur == null) return;
      final cmsPrice = cms.actualPrice;
      if (cmsPrice <= 0 || cmsPrice >= cur.actualPrice) return;
      setState(() {
        info = cur.copyWith(
          actualPrice: cmsPrice,
          originalPrice:
              cms.originalPrice > 0 ? cms.originalPrice : cur.originalPrice,
          couponPrice: cms.couponPrice > 0 ? cms.couponPrice : cur.couponPrice,
        );
      });
    } catch (_) {
      //比价失败静默忽略,保持 openapi 券后价
    }
  }

  @Doc(message: '初始化页面数据')
  Future<String> initDatas() async {
    kLog('加载产品信息:${widget.goodsId}');
    //剪贴板识别/列表预传商品:直接用已加载数据渲染首屏(秒开),跳过网络请求
    if (widget.initialProduct != null) {
      info = widget.initialProduct;
      couponLinkResult = widget.initialCouponLink;
      similarGoods = [];
      _loadPriceHistory();
      final t = info!.dtitle.trim().isNotEmpty ? info!.dtitle : info!.title;
      _loadOffer(t);
      //后台静默补全:券链接 + 相似商品 + 店铺logo/评分(列表卡片没有这些字段)
      if (widget.goodsId.isNotEmpty) {
        _refillDetailInBackground();
      }
      //比价取低:CMS 到手价(含平台促销)低于列表价时覆盖显示
      _alignCheapestPrice();
      _loadImgPhash();
      return 'success';
    }
    try {
      final relationId = ref.user?.relationId ?? '';
      final result = await MyNewApiDetailInfo().request(
        RequestParams(
          showDefaultLoading: false,
          urlParseFormat: (uri, queryParameters) => '$uri${widget.goodsId}',
          data: <String, dynamic>{
            "relationId": relationId.isEmpty ? null : relationId,
          },
        ),
      );
      if (mounted) {
        setState(() {
          info = result.info;
          couponLinkResult = result.couponInfo;
          similarGoods = result.similarProducts;
        });
        _loadPriceHistory();
        final t = info!.dtitle.trim().isNotEmpty ? info!.dtitle : info!.title;
        _loadOffer(t);
        //比价取低:CMS 到手价(含平台促销)低于 openapi 券后价时覆盖显示
        _alignCheapestPrice();
        //「为你推荐」首选大淘客猜你喜欢接口,similarList 仅作即时占位
        _loadSimilarRecommend(widget.goodsId);
        if (similarGoods.isEmpty) _loadFallbackRecommend(t);
        //O1CN 缺失时后台算 pHash,供酷品推荐同款兜底
        _loadImgPhash();
      }
      return 'success';
    } catch (e) {
      rethrow;
    }
  }

  /// 查询价格走势,同时把当前价格作为一条快照落库(打开详情页即采集)
  Future<void> _loadPriceHistory() async {
    final p = info;
    if (p == null || widget.goodsId.isEmpty) return;
    // 打开详情页即记录一条浏览足迹(静默失败,不影响浏览)
    recordFootprint(
      goodsId: widget.goodsId,
      title: p.dtitle.isNotEmpty ? p.dtitle : p.title,
      imageUrl: p.mainPic,
      price: p.actualPrice.toDouble(),
      originalPrice: p.originalPrice.toDouble(),
      platform: 'taobao',
    );
    final result = await PriceHistoryApi.query(
      widget.goodsId,
      price: p.actualPrice.toDouble(),
      originalPrice: p.originalPrice.toDouble(),
      couponPrice: p.couponPrice.toDouble(),
      title: p.dtitle.isNotEmpty ? p.dtitle : p.title,
      dtkId: p.id.toInt(),
    );
    if (!mounted || !result.hasData) return;
    setState(() => _priceHistory = result);
  }

  @override
  void dispose() {
    super.dispose();
    _scrollController.dispose();
  }

  // 获取widget距离顶部的位置
  double getY(BuildContext buildContext) {
    final box = buildContext.findRenderObject() as RenderBox;
    final topLeftPosition = box.localToGlobal(Offset.zero);
    return topLeftPosition.dy;
  }

  @override
  void setState(VoidCallback fn) {
    if (mounted) {
      super.setState(fn);
    }
  }
}

///为你推荐商品卡(大淘客相似商品)
class _SimilarGoodsCard extends StatelessWidget {
  final Product product;

  const _SimilarGoodsCard(this.product);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        NavigatorUtil.gotoGoodsDetailPage(context, product.id.toString(),
            newViewPage: true, product: product);
      },
      child: Container(
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(8),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ExtendedImage.network(
                MImageUtils.magesProcessor(product.mainPic),
                fit: BoxFit.cover,
                width: double.infinity,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.dtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, height: 1.2),
                  ),
                  const SizedBox(height: 6),
                  Text.rich(
                    TextSpan(children: [
                      const TextSpan(
                          text: '券后 ¥',
                          style: TextStyle(
                              fontSize: 11,
                              color: Color.fromRGBO(252, 54, 74, 1.0))),
                      TextSpan(
                          text: '${product.actualPrice}',
                          style: const TextStyle(
                              fontSize: 15,
                              color: Color.fromRGBO(252, 54, 74, 1.0),
                              fontWeight: FontWeight.bold)),
                    ]),
                    maxLines: 1,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class Test extends StatelessWidget {
  const Test({super.key});

  @override
  Widget build(BuildContext context) {
    return Image.asset('assets/icons/fanli.png');
  }
}

///底部操作栏的竖排图标按钮(图标+文字)
class _BottomActionItem extends StatelessWidget {
  final IconData icon;
  final String label;

  const _BottomActionItem({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 22, color: Color(0xFF888888)),
        const SizedBox(height: 3),
        Text(label,
            style: const TextStyle(color: Color(0xFF888888), fontSize: 10)),
      ],
    );
  }
}

///疯抢榜横幅右侧的金色羽毛装饰(参考站样式):
///几片金色弧形「羽毛/叶片」错落排布,朝右上方向
class _RankBannerFeatherPainter extends CustomPainter {
  const _RankBannerFeatherPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.55, size.height * 0.5);

    //一片羽毛:细长水滴形,沿主轴旋转
    Path featherPath(double len, double wid) {
      final p = Path();
      p.moveTo(0, 0);
      p.quadraticBezierTo(len * 0.5, -wid, len, 0);
      p.quadraticBezierTo(len * 0.5, wid, 0, 0);
      p.close();
      return p;
    }

    final specs = <List<double>>[
      // [长度, 宽度, 旋转角度, x偏移, y偏移, 不透明度]
      [26, 9, -0.45, 14, 6, 0.95],
      [20, 7, -0.75, 30, 16, 0.8],
      [15, 6, -0.15, 6, 26, 0.7],
    ];
    final paints = <int, Paint>{};
    for (final s in specs) {
      final p = featherPath(s[0], s[1]);
      final paint = Paint()
        ..color = const Color(0xFFF6C453).withValues(alpha: s[5]);
      paints[p.hashCode] = paint;
      canvas.save();
      canvas.translate(center.dx + s[3] - 20, center.dy + s[4] - 16);
      canvas.rotate(s[2]);
      canvas.drawPath(p, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 详情页商品主图上的「刚领券购买」氛围滚动条(参考站同款)。
/// 网站实现:头像/昵称来自 goods-buy-history 接口,「过去 X 分钟」为前端 Math.random 随机,
/// 每 3 秒垂直切换一条。这里保持完全一致的观感:3 秒定时切换 + 随机分钟数 + 脱敏昵称。
/// 头像走网络加载,失败时降级为默认人物图标,避免出现空白。
class BuyHistoryTicker extends StatefulWidget {
  const BuyHistoryTicker({super.key});

  @override
  State<BuyHistoryTicker> createState() => _BuyHistoryTickerState();
}

class _BuyHistoryTickerState extends State<BuyHistoryTicker> {
  // 头像取自参考站使用的淘宝用户头像 CDN;昵称为脱敏后的展示文本
  static const List<MapEntry<String, String>> _users = [
    MapEntry(
        'https://wwc.alicdn.com/avatar/getAvatar.do?userIdStrV2=GBeiqJ2bi6-EpPBEcrFyxNTT&type=taobao',
        'tb**7'),
    MapEntry(
        'https://wwc.alicdn.com/avatar/getAvatar.do?userIdStrV2=XOuf*bfN7Do-2zBrjQoveQTT&type=taobao',
        '淘**9'),
    MapEntry(
        'https://wwc.alicdn.com/avatar/getAvatar.do?userIdStrV2=tNM8OoaOcpuu7vSAtKVtogTT&type=taobao',
        '小**乐'),
    MapEntry(
        'https://wwc.alicdn.com/avatar/getAvatar.do?userIdStrV2=JFjoiMrl5aQELmtBc_4s7gTT&type=taobao',
        '阳**3'),
    MapEntry(
        'https://wwc.alicdn.com/avatar/getAvatar.do?userIdStrV2=GjXgtVsXuKuFPM6YR6Pm3WTT&type=taobao',
        '幸**8'),
    MapEntry(
        'https://wwc.alicdn.com/avatar/getAvatar.do?userIdStrV2=4KBMQmk2bLXzh6yEpKF1nWTT&type=taobao',
        '甜**5'),
    MapEntry(
        'https://wwc.alicdn.com/avatar/getAvatar.do?userIdStrV2=jop5jdoki65MWDRZZGFdygTT&type=taobao',
        '佳**2'),
    MapEntry(
        'https://wwc.alicdn.com/avatar/getAvatar.do?userIdStrV2=1iKvQl7N03*uPvI7xE9toQTT&type=taobao',
        '宝**6'),
  ];

  final Random _random = Random();
  late Timer _timer;
  int _index = 0;
  late int _minutes = _randMinutes();

  int _randMinutes() => 1 + _random.nextInt(30);

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted) return;
      setState(() {
        _index = (_index + 1) % _users.length;
        _minutes = _randMinutes();
      });
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = _users[_index];
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      transitionBuilder: (child, anim) => SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.8),
          end: Offset.zero,
        ).animate(anim),
        child: FadeTransition(opacity: anim, child: child),
      ),
      child: Container(
        key: ValueKey<int>(_index),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: .55),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipOval(
              child: SizedBox(
                width: 20,
                height: 20,
                child: Image.network(
                  user.key,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    color: Colors.grey.shade500,
                    alignment: Alignment.center,
                    child:
                        const Icon(Icons.person, size: 14, color: Colors.white),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '${user.value}过去$_minutes分钟刚领券购买了这个商品~',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                shadows: [Shadow(color: Colors.black38, blurRadius: 2)],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 价格走势折线:在给定宽高内把价格序列画成带渐变填充的折线。
class _PriceTrendPainter extends CustomPainter {
  final List<double> points;
  final Color lineColor;
  final bool isDark;

  _PriceTrendPainter({
    required this.points,
    required this.lineColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final min = points.reduce((a, b) => a < b ? a : b);
    final max = points.reduce((a, b) => a > b ? a : b);
    final span = (max - min).abs() < 0.01 ? 1.0 : (max - min);
    const padY = 8.0;
    final usableH = size.height - padY * 2;
    final dx =
        points.length > 1 ? size.width / (points.length - 1) : size.width;
    Offset pos(int i) {
      final y = padY + (1 - (points[i] - min) / span) * usableH;
      return Offset(i * dx, y);
    }

    // 渐变填充区域
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withValues(alpha: .28),
          lineColor.withValues(alpha: .02),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.fill;
    final path = Path()
      ..moveTo(0, size.height)
      ..lineTo(pos(0).dx, pos(0).dy);
    for (var i = 1; i < points.length; i++) {
      path.lineTo(pos(i).dx, pos(i).dy);
    }
    path
      ..lineTo(pos(points.length - 1).dx, size.height)
      ..close();
    canvas.drawPath(path, fillPaint);

    // 折线
    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final linePath = Path()..moveTo(pos(0).dx, pos(0).dy);
    for (var i = 1; i < points.length; i++) {
      linePath.lineTo(pos(i).dx, pos(i).dy);
    }
    canvas.drawPath(linePath, linePaint);

    // 末点高亮
    final last = pos(points.length - 1);
    canvas.drawCircle(last, 3.5, Paint()..color = lineColor);
    canvas.drawCircle(
        last,
        3.5,
        Paint()
          ..color = isDark ? const Color(0xFF242631) : Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);
  }

  @override
  bool shouldRepaint(covariant _PriceTrendPainter old) =>
      old.points != points ||
      old.lineColor != lineColor ||
      old.isDark != isDark;
}
