part of '../index.dart';

///线报中心(还原好单库CMS线报站样式):
///浅粉背景 + 大标题"好单线报" + 红色副标题胶囊 + 分类胶囊标签(选中橙红渐变)
///+ 白卡片(平台头像+昵称+时间 / 左图右文案 / 马上抢描边钮 / 右下角复制文案)
///+ 底部悬浮"立即分享"大按钮
///数据仍来自服务端 /api/hdk/xianbao(好单库 wire_report 实时线报API)

///线报中心(1:1还原好单库CMS线报站 #/sp):
///红渐变 banner(白字大标题+白底红字胶囊副标题) + 官方分类胶囊标签(weal_category 动态生成,
///选中橙红渐变,服务端按 label_id 过滤) + 白卡片(平台logo头像+昵称+时间 / 左图右文案 /
///马上抢描边钮 / 右下角复制文案) + 底部悬浮"立即分享"大按钮
///数据源:服务端 /api/hdk/xianbao(v3 wire_report_new,官方分类过滤) + /api/hdk/weal-category

///平台logo头像(参考站:淘系含飞猪共用淘宝logo,京东用京东logo)
const kXianbaoTaoLogo =
    'https://img-haodanku-com.cdn.fudaiapp.com/Fgj3o1aNeDaQe0BRrAqXSDx1pyz0';
const kXianbaoJdLogo =
    'https://img-haodanku-com.cdn.fudaiapp.com/Fi4ijtJvI0QJWqmMpwI2sWQ5gOJn';

///线报中心列表数据源(好单库v3 wire_report_new,官方 min_id 页号式游标翻页,分类服务端过滤)
class XianbaoCenterResponse extends MyLoadingModel<HdkXianbaoItem> {
  final _api = MyNewApiByHdkXianbao();
  int _minId = 1;
  bool _hasMore = true;

  final _seen = <String>{};

  ///当前选中的官方分类(weal_category 的 category_id,线报接口 label_id 参数)
  String? activeLabelId;
  String? activeLabelName;

  ///切换分类时有加载正在进行 → 记为待重载,本次加载结束后按新分类重跑
  bool _pendingReload = false;

  ///切换官方分类(重置游标重新加载;若正在加载中,等本次结束后自动重载)
  void applyCategory(String id, String name) {
    if (activeLabelId == id) return;
    activeLabelId = id;
    activeLabelName = name;
    if (isLoading) {
      _pendingReload = true;
    } else {
      refresh(true);
    }
  }

  @override
  Future<bool> loadData([bool isLoadMoreAction = false]) async {
    try {
      final data = <String, String>{'min_id': '$_minId'};
      if (activeLabelId != null && activeLabelId!.isNotEmpty) {
        data['label_id'] = activeLabelId!;
      }
      final r = await _api.request(R(showDefaultLoading: false, data: data));
      for (final e in r) {
        if (_seen.add(e.uniqueKey)) add(e);
      }
      //官方页号式游标:响应里的 min_id 即下一页参数
      _minId = _api.lastMinId;
      _hasMore = r.isNotEmpty;
      //加载期间用户切了分类 → 清空后按新分类重跑一次
      if (_pendingReload) {
        _pendingReload = false;
        _minId = 1;
        _hasMore = true;
        _seen.clear();
        clear();
        setState();
        return await loadData(false);
      }
      return true;
    } catch (e) {
      Logger().e(e);
      return false;
    }
  }

  @override
  Future<bool> refresh([bool notifyStateChanged = false]) async {
    _minId = 1;
    _hasMore = true;
    _seen.clear();
    return super.refresh(notifyStateChanged);
  }

  ///静默实时刷新:拉取最新一页线报,新内容去重后插入顶部,
  ///保留已加载数据与滚动位置,不打断浏览(定时器/回前台时调用)
  Future<int> refreshSilently() async {
    if (isLoading) return 0;
    try {
      final data = <String, String>{'min_id': '1'};
      if (activeLabelId != null && activeLabelId!.isNotEmpty) {
        data['label_id'] = activeLabelId!;
      }
      final r = await _api.request(R(showDefaultLoading: false, data: data));
      final fresh = <HdkXianbaoItem>[];
      for (final e in r) {
        if (_seen.add(e.uniqueKey)) fresh.add(e);
      }
      if (fresh.isNotEmpty) {
        //倒序插入,保持最新一条在最上面
        for (var i = fresh.length - 1; i >= 0; i--) {
          insert(0, fresh[i]);
        }
        setState();
      }
      return fresh.length;
    } catch (_) {
      return 0;
    }
  }

  @override
  bool get hasMore => _hasMore;
}

class XianbaoCenterPage extends StatefulWidget {
  const XianbaoCenterPage({super.key});

  @override
  State<XianbaoCenterPage> createState() => _XianbaoCenterPageState();
}

class _XianbaoCenterPageState extends State<XianbaoCenterPage>
    with WidgetsBindingObserver {
  final _response = XianbaoCenterResponse();

  ///实时更新定时器:每60秒静默拉一次最新线报(新内容插入顶部,不打断浏览)
  Timer? _realtimeTimer;

  ///列表滚动控制器
  final ScrollController _scrollController = ScrollController();

  ///官方分类列表(weal_category 动态生成)
  List<HdkWealCategory> _categories = const [];

  ///分类是否已就绪(就绪前列表不渲染,避免首屏按"无分类"加载产生竞态)
  bool _categoriesReady = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadCategories();
    //实时更新:每15秒静默拉一次最新线报(与好单库CMS线报站刷新节奏一致,
    //新内容插入顶部,不打断浏览)
    _realtimeTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) _response.refreshSilently();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    //App/浏览器标签页回到前台时立即拉一次最新线报
    if (state == AppLifecycleState.resumed && mounted) {
      _response.refreshSilently();
    }
  }

///分类展示顺序(用户指定):淘宝实时线报→京东实时线报→淘宝百亿补贴→飞猪旅行,
///不在表内的分类排最后;默认选中排序后的第一个
static const kXianbaoCategoryOrder = <String>[
  '淘宝实时线报',
  '京东实时线报',
  '淘宝百亿补贴',
  '飞猪旅行',
];

int _categoryOrder(String name) {
  final i = kXianbaoCategoryOrder.indexOf(name);
  return i >= 0 ? i : kXianbaoCategoryOrder.length;
}

///分类接口失败/超时时的内置兜底(实测服务端分类ID),
///避免接口抖动时页面永久停在"小羊加载中"
static const _fallbackCategories = <HdkWealCategory>[
  HdkWealCategory(name: '淘宝实时线报', categoryId: '10003'),
  HdkWealCategory(name: '京东实时线报', categoryId: '10004'),
  HdkWealCategory(name: '淘宝百亿补贴', categoryId: '10005'),
  HdkWealCategory(name: '飞猪旅行', categoryId: '10367'),
];

///拉取官方分类列表,按固定顺序排列,默认选中第一个
///6秒超时或异常时用内置兜底分类,保证列表一定能加载
Future<void> _loadCategories() async {
  if (!mounted) return;
  List<HdkWealCategory> list = const [];
  try {
    list = await MyNewApiByHdkWealCategory()
        .request(const R())
        .timeout(const Duration(seconds: 6),
            onTimeout: () => const <HdkWealCategory>[]);
  } catch (e) {
    Logger().e(e);
  }
  //注意:_fallbackCategories 是 const 不可变列表,sort 会抛 UnsupportedError,
  //必须复制成可修改列表再排序
  if (list.isEmpty) list = List<HdkWealCategory>.from(_fallbackCategories);
  list.sort((a, b) =>
      _categoryOrder(a.name).compareTo(_categoryOrder(b.name)));
  if (!mounted) return;
  setState(() {
    _categories = list;
    _categoriesReady = true;
  });
  //带定位目标进入时不套分类过滤(目标线报可能不属于默认分类,过滤后找不到)
  if (_response.activeLabelId == null && list.isNotEmpty) {
    _response.applyCategory(list.first.categoryId, list.first.name);
  }
}

  @override
  Widget build(BuildContext context) {
    return ImmersiveStatusBar(
      color: const Color(0xFFE93B47),
      darkIcons: false,
      transparent: true,
      child: Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF121212) : const Color(0xFFF4F4F6),
      // "立即分享"悬浮钮暂隐藏(需要时恢复为 _ShareButton(onTap: _share))
      // floatingActionButton: _ShareButton(onTap: _share),
      body: AppRefresh(
        onRefresh: () => _response.refresh(true),
        child: MyLoadingMoreCustomScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            const SliverToBoxAdapter(child: _XianbaoCenterHeader()),
            //分类胶囊标签(官方 weal_category 动态生成,选中橙红渐变)
            SliverToBoxAdapter(
                child: _CategoryChips(
              categories: _categories,
              response: _response,
            )),
            //分类就绪后才渲染列表(默认分类在就绪时已带上,避免无分类竞态)
            if (_categoriesReady)
              MyLoadingMoreSliverList(
                MySliverListConfig<HdkXianbaoItem>(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 100),
                  itemBuilder: (context, item, index) =>
                      _XianbaoCenterItem(item),
                  sourceList: _response,
                  indicatorBuilder: CustomLoadingMoreWidgetWithSliver.new,
                ),
              )
            else
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 160),
                  child: Center(
                      child: SheepLoading()),
                ),
              ),
          ],
        ),
      ),
    ));
  }

  ///立即分享(分享文案)
  // ignore: unused_element
  Future<void> _share() async {
    await SharePlus.instance.share(ShareParams(
        text: '【羊毛线报】网罗全网福利单,实时更新不错过!快来一起抢~'));
  }

  @override
  void dispose() {
    _realtimeTimer?.cancel();
    _scrollController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
    _response.dispose();
  }
}

///顶部标题区:设计稿banner整图(assets/images/xianbao_banner.jpg,含"羊毛线报"标题+副标题)
///状态栏区域用同色红垫底;返回箭头覆盖在左上角(作为底部tab根页面时不显示)
class _XianbaoCenterHeader extends StatelessWidget {
  const _XianbaoCenterHeader();

  @override
  Widget build(BuildContext context) {
    final topPad = context.paddingTop;
    return Stack(
      children: [
        //banner整图延伸到状态栏;顶部下移一点,避免"羊毛线报"标题被状态栏图标压住
        Container(
          width: double.infinity,
          color: const Color(0xFFE93B47),
          child: Padding(
            padding: EdgeInsets.only(top: topPad * 0.55),
            child: Image.asset(
              'assets/images/xianbao_banner.jpg',
              width: double.infinity,
              fit: BoxFit.fitWidth,
              alignment: Alignment.topCenter,
            ),
          ),
        ),
        //右上角分享按钮:分享本页(与左上角返回箭头对称)
        Positioned(
          right: 10,
          top: topPad > 0 ? topPad + 4 : 6,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _sharePage,
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.3),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.share_rounded,
                  color: Colors.white, size: 16),
            ),
          ),
        ),
        //左上角:返回箭头(可pop时) + Web端"下载APP"胶囊(跳下载站)
        Positioned(
          left: 10,
          top: topPad > 0 ? topPad + 4 : 6,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (Navigator.of(context).canPop())
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(context).maybePop(),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.3),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.arrow_back_ios_new,
                        color: Colors.white, size: 16),
                  ),
                ),
              //Web端下载APP入口:点击跳下载站 #download(外部浏览器新标签)
              if (kIsWeb) ...[
                if (Navigator.of(context).canPop()) const SizedBox(width: 8),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _openDownloadPage,
                  child: Container(
                    height: 34,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.download_rounded,
                            color: Color(0xFFE93B47), size: 16),
                        SizedBox(width: 4),
                        Text('下载APP',
                            style: TextStyle(
                                color: Color(0xFFE93B47),
                                fontSize: 13,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  ///Web端"下载APP":新标签打开下载站(带 #download 锚点)
  Future<void> _openDownloadPage() async {
    const url = 'https://qiuxin520.github.io/haowu-anli/#download';
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      //部分内嵌环境 externalApplication 不可用:退回默认方式
      try {
        await launchUrl(Uri.parse(url));
      } catch (_) {}
    }
  }

  ///右上角分享本页:文案+链接(Web 端附加当前页面地址,App 端附加网站线报页地址),
  ///对方点开链接即可直接打开线报页
  Future<void> _sharePage() async {
    const text = '【羊毛线报】网罗全网福利单,实时更新不错过!快来一起抢~';
    const siteLink = 'https://cms.520596.xyz/#/xianbao';
    final shareText =
        kIsWeb ? '$text\n${Uri.base.toString()}' : '$text\n$siteLink';
    try {
      await SharePlus.instance.share(ShareParams(text: shareText));
    } catch (_) {
      //系统分享面板不可用(部分环境):退化为复制内容
      await Clipboard.setData(ClipboardData(text: shareText));
      SmartDialog.showToast('分享不可用,内容已复制到剪贴板');
    }
  }
}

///分类胶囊标签栏(官方 weal_category 动态生成;选中橙红渐变,未选中白底)
class _CategoryChips extends StatefulWidget {
  final List<HdkWealCategory> categories;
  final XianbaoCenterResponse response;

  const _CategoryChips({required this.categories, required this.response});

  @override
  State<_CategoryChips> createState() => _CategoryChipsState();
}

class _CategoryChipsState extends State<_CategoryChips> {
  @override
  void initState() {
    super.initState();
    //数据每次加载/刷新后刷新标签
    widget.response.addListener(_onDataChanged);
  }

  void _onDataChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant _CategoryChips oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.response != widget.response) {
      oldWidget.response.removeListener(_onDataChanged);
      widget.response.addListener(_onDataChanged);
    }
  }

  @override
  void dispose() {
    widget.response.removeListener(_onDataChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: Wrap(spacing: 10, runSpacing: 10, children: [
        for (final c in widget.categories)
          _CategoryChip(
            text: c.name,
            selected: c.categoryId == widget.response.activeLabelId,
            onTap: () =>
                widget.response.applyCategory(c.categoryId, c.name),
          ),
      ]),
    );
  }
}

///单个分类胶囊(选中:橙红渐变白字;未选中:白底黑字)
class _CategoryChip extends StatelessWidget {
  final String text;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryChip({
    required this.text,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 9),
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(colors: [
                  Color(0xFFFF9A3C),
                  Color(0xFFFF5638),
                ])
              : null,
          color: selected
              ? null
              : ((Theme.of(context).brightness == Brightness.dark ? const Color(0xFF121212) : Colors.white)),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(text,
            style: TextStyle(
                fontSize: 15,
                fontWeight: selected ? FontWeight.bold : FontWeight.w400,
                color: selected
                    ? Colors.white
                    : (context.isDarkModel
                        ? Colors.white70
                        : const Color(0xFF222222)))),
      ),
    );
  }
}

///线报卡片(参考站样式):
///头像+昵称+时间 → 左图右文案(文案下"马上抢") → 右下角"复制文案"
class _XianbaoCenterItem extends StatelessWidget {
  final HdkXianbaoItem item;

  const _XianbaoCenterItem(this.item);

  @override
  Widget build(BuildContext context) {
    //文案里是否已有链接/商品ID按钮(决定是否退回用线报主链接)
    final hasAnyButton = item.contentLines
            .any((s) => s.urls.isNotEmpty || s.itemIds.isNotEmpty) ||
        item.url.trim().isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(14),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: (Theme.of(context).brightness == Brightness.dark ? const Color(0xFF121212) : Colors.white),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          //第一行:平台logo头像(加载失败回退色块字) + 来源标题 + 时间
          Row(
            children: [
              ClipOval(
                child: SizedBox(
                  width: 36,
                  height: 36,
                  child: Image.network(
                    item.platformNum == 2
                        ? kXianbaoJdLogo
                        : kXianbaoTaoLogo,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: item.platformColor,
                        shape: BoxShape.circle,
                      ),
                      child: Text(item.platformAvatar,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(item.labelText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: context.isDarkModel
                            ? Colors.white
                            : const Color(0xFF111111))),
              ),
              Text(item.timeText,
                  style: const TextStyle(
                      fontSize: 13, color: Color(0xFF999999))),
            ],
          ),
          const SizedBox(height: 12),
          //第二行:左商品图 + 右文案/马上抢
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (item.image.isNotEmpty) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 130,
                    height: 130,
                    child: SimpleImage(
                      url: item.image,
                      radius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    //文案逐行渲染:普通行显示文本;含链接行/动态ID标记行渲染成"马上抢"按钮(和参考站一致)
                    for (final seg in item.contentLines) ...[
                      if (seg.text.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: SelectableText(seg.text,
                              style: TextStyle(
                                  fontSize: 15,
                                  height: 1.45,
                                  color: context.isDarkModel
                                      ? Colors.white70
                                      : const Color(0xFF222222))),
                        ),
                    for (final url in seg.urls)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: _GrabButton(url: url),
                      ),
                    for (final iid in seg.itemIds)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: _GrabButton(itemId: iid),
                      ),
                    ],
                    //文案里没有任何链接/商品ID时,退回用线报主链接
                    if (!hasAnyButton && item.url.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: _GrabButton(url: item.url.trim()),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          //第三行:右下角复制文案(橙红渐变胶囊)
          Row(
            children: [
              const Spacer(),
              GestureDetector(
                onTap: _copyText,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [
                      Color(0xFFFF9A3C),
                      Color(0xFFFF5638),
                    ]),
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: const Text('复制文案',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w500)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  ///复制线报文案:把商品标记经服务端转成带自己PID的推广链接后再复制
  Future<void> _copyText() async {
    SmartDialog.showLoading(msg: '正在生成链接...');
    String text;
    try {
      text = await item.copyTextWithLinks;
    } catch (_) {
      text = item.copyText;
    } finally {
      SmartDialog.dismiss();
    }
    // Web 端(HTTP 非安全上下文 navigator.clipboard 被禁用)只用 textarea 兜底复制;
    // APP 端用原生剪贴板。Web 端绝不调用 Clipboard.setData(会触发未实现的 MethodChannel)。
    if (kIsWeb) {
      webCopyText(text);
    } else {
      await Clipboard.setData(ClipboardData(text: text));
    }
    SmartDialog.showToast('已复制文案');
  }
}

///底部悬浮"立即分享"大按钮(橙红渐变胶囊)
// ignore: unused_element
class _ShareButton extends StatelessWidget {
  final VoidCallback onTap;

  const _ShareButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 240,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [
            Color(0xFFFF9A3C),
            Color(0xFFFF5638),
          ]),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFF5638).withValues(alpha: 0.35),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.share_rounded, color: Colors.white, size: 20),
            SizedBox(width: 8),
            Text('立即分享',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}

///"马上抢"按钮(白底红描边红字)
///url 或 itemId 二选一:链接先转链;淘宝动态ID走服务端纯itemid转链(ratesurl)
///手机端内嵌 Webview,Web 预览端新标签页
class _GrabButton extends ConsumerWidget {
  final String url;
  final String itemId;

  const _GrabButton({this.url = '', this.itemId = ''});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GestureDetector(
      onTap: () => hdkOpenUrl(context, ref, url,
          itemId: itemId, title: '线报详情'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 4),
        decoration: BoxDecoration(
          color: (Theme.of(context).brightness == Brightness.dark ? const Color(0xFF121212) : Colors.white),
          border: Border.all(color: const Color(0xFFFC3650), width: 1),
          borderRadius: BorderRadius.circular(4),
        ),
        child: const Text('马上抢',
            style: TextStyle(fontSize: 14, color: Color(0xFFFC3650))),
      ),
    );
  }
}

///兼容保留:原线报首页(旧tab布局)已由 [XianbaoCenterPage] 替代
///router /xianbao 指向线报中心页
class XianbaoIndex extends StatelessWidget {
  const XianbaoIndex({super.key});

  @override
  Widget build(BuildContext context) {
    return const XianbaoCenterPage();
  }
}
