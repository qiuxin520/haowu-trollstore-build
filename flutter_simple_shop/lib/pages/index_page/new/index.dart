part of '../../index.dart';

///首页分支的路由观察者:从首页进入详情页等返回时通知刷新数据
///挂在 GoRouter 的首页 StatefulShellBranch.observers 上
final kHomeRouteObserver = RouteObserver<PageRoute<void>>();

///首页模块刷新计数器:各模块 provider 内部 watch 它,自增即全部重新拉取
///(切回首页tab/回前台/详情页返回时自增;用依赖变更触发,比 invalidate 更可靠)
final _homeRefreshTick = StateProvider<int>((ref) => 0);

///首页模块刷新通知(纯 Flutter ValueNotifier,不走 riverpod)
///页面被详情页覆盖再返回时 riverpod 的监听会被切断,ValueNotifier 不会;
///各模块在 build 外层监听它强制重建,重建时 ref.watch 会重新订阅 provider 并拉新数据
final kHomeRefreshNotifier = ValueNotifier<int>(0);

/// 新版首页
class IndexHomeNew extends ConsumerStatefulWidget {
  const IndexHomeNew({super.key});

  @override
  IndexHomeNewState createState() => IndexHomeNewState();
}

class IndexHomeNewState extends ConsumerState<IndexHomeNew>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  late TabController tabController = TabController(
      length: ref
              .watch(categoryRiverpod.select((value) => value.categorys))
              .length +
          1,
      vsync: this);

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      appBar: IndexHomeAppbar(
        tabController: tabController,
      ),
      body: TabBarView(
        controller: tabController,
        children: [
          const HomeWidgets(),
          ...ref
              .watch(categoryRiverpod.select((value) => value.categorys))
              .map(CategoryGoodsList.new)
        ],
      ),
    );
  }

  @override
  bool get wantKeepAlive => true;
}

class HomeWidgets extends ConsumerStatefulWidget {
  const HomeWidgets({super.key});

  @override
  ConsumerState<HomeWidgets> createState() => _HomeWidgetsState();
}

class _HomeWidgetsState extends ConsumerState<HomeWidgets>
    with AutomaticKeepAliveClientMixin, WidgetsBindingObserver, RouteAware {
  final repository = NewProductsLoadMore();

  ///首页滚动控制器:用于「返回顶部」按钮
  final ScrollController _homeScrollController = ScrollController();

  ///是否显示「返回顶部」按钮(下滑超过一屏后出现)
  bool _showBackTop = false;

  ///上一次自动刷新时间(节流,避免来回切tab/前后台反复切换时重复请求)
  DateTime? _lastAutoRefresh;

  ///上一次的可见状态:切到其它tab时 go_router 会把本分支 TickerMode 置为 false
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    //剪贴板淘口令/链接识别(大淘客万能解析,移动端,每次启动最多提示一次)
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) ClipboardRecognizer.checkAndPrompt(context);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    //订阅路由变化:从首页分支内打开的页面返回(didPopNext)时自动刷新
    final route = ModalRoute.of(context);
    if (route is PageRoute<void>) {
      kHomeRouteObserver.subscribe(this, route);
    }
    final visible = TickerMode.of(context);
    //切回首页 tab 不再自动刷新:首页 widget 有 keepAlive,数据/滚动位置都还在,
    //返回即恢复原样。需要更新时用户下拉刷新即可。
    _visible = visible;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    //App 从后台回到前台:静默刷新全部模块 + 检查剪贴板是否有新复制的淘口令/链接
    if (state == AppLifecycleState.resumed) {
      _autoRefresh();
      ClipboardRecognizer.checkOnResumed(context);
    }
  }

  @override
  void didPopNext() {
    //从详情页等上层路由返回首页:不自动刷新(避免每次返回都重新加载)。
    //首页是 StatefulShellRoute 分支 + keepAlive,返回时数据和滚动位置原样保留。
  }

  ///静默刷新:只更新数据,不出现加载态,20 秒内不重复触发
  void _autoRefresh() {
    if (!mounted) return;
    final now = DateTime.now();
    final last = _lastAutoRefresh;
    if (last != null && now.difference(last) < const Duration(seconds: 20)) {
      return;
    }
    _lastAutoRefresh = now;
    Future.delayed(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      _invalidateHomeModules();
    });
  }

  ///下拉刷新:首页所有模块一起刷新。
  ///刷新头不等慢接口:商品流最多等 3 秒,超时就收起刷新头,数据在后台继续到位;
  ///其余模块由 tick 各自异步重拉,不阻塞刷新动画。
  Future<void> _refreshAll() async {
    _lastAutoRefresh = DateTime.now();
    //自增刷新计数器,轮播/线报/热销榜/限时秒杀/大家都在领同步重拉
    ref.read(_homeRefreshTick.notifier).state++;
    try {
      await repository.refresh(true).timeout(
        const Duration(seconds: 3),
        onTimeout: () => false,
      );
    } catch (_) {
      //单个模块失败不影响其它模块,也不让下拉刷新卡住
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return AppRefresh(
      onRefresh: _refreshAll,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          //滚动超过 600px 显示「返回顶部」按钮
          if (n.metrics.axis == Axis.vertical && n.depth == 0) {
            final show = n.metrics.pixels > 600;
            if (show != _showBackTop && mounted) {
              setState(() => _showBackTop = show);
            }
          }
          return false;
        },
        child: Stack(
          children: [
            LoadingMoreCustomScrollView(
              controller: _homeScrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: kDefaultPadding),
                  sliver: SliverList.list(children: [
                    _Space(),
                    IndexCarousel(),
                    _Space(),
                    GridMenuComponent(),
                    _Space(),
                    XianbaoBar(),
                    _Space(),
                    //淘金币/超级红包横幅:挪到线报条正下方(好单库CMS tile_long,GO按钮已含在图内)
                    const IndexSuperRedPacket(),
                    _Space(),
                    //热销榜与限时秒杀并排一行(各占一半,各展示2个商品)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: HotSaleSection(compact: true)),
                        Expanded(child: FlashSaleSection(compact: true)),
                      ],
                    ),
                    _Space(),
                    ChoiceGoodsSection(),
                    _Space(),
                    //天猫超市优惠攻略:banner + 猫超商品横向流(tchaoshi=1,跟随大淘客更新)
                    ChaoshiSection(),
                    _Space(),
                    IndexProductTitle(),
                  ]),
                ),
                LoadingMoreSliverList(
                  SliverListConfig<ProductModel>(
                      //卡片内部自动匹配全局线报池并显示线报价格。
                      itemBuilder: (c, ite, index) => WaterfallGoodsCard(ite),
                      sourceList: repository,
                      lock: false,
                      indicatorBuilder: CustomLoadingMoreWidgetWithSliver.new,
                      extendedListDelegate:
                          SliverWaterfallFlowDelegateWithFixedCrossAxisCount(
                        crossAxisCount: context.waterfallFlowCrossAxisCount,
                        crossAxisSpacing: kDefaultPadding,
                        mainAxisSpacing: kDefaultPadding,
                      ),
                      padding: const EdgeInsets.all(kDefaultPadding)),
                )
              ],
            ),
            //「返回顶部」悬浮按钮:下滑一屏后出现在右下角
            Positioned(
              right: 12,
              bottom: 90,
              child: BackTopButton(
                onTap: () {
                  if (_homeScrollController.hasClients) {
                    _homeScrollController.animateTo(0,
                        duration: const Duration(milliseconds: 400),
                        curve: Curves.ease);
                  }
                },
              ).visible(_showBackTop),
            ),
          ],
        ),
      ),
    );
  }

  ///静默刷新首页全部模块(切回首页/回前台/详情页返回时用,不等待结果)
  void _invalidateHomeModules() {
    //provider 侧:provider 仍存活时(切tab回来/详情覆盖返回)通过依赖变更直接重拉
    final v = ref.read(_homeRefreshTick.notifier).state;
    ref.read(_homeRefreshTick.notifier).state = v + 1;
    //widget 侧:强制各模块重建。各模块 provider 已改为常驻缓存(非 autoDispose),
    //滚出/滚回视口都不销毁、不重拉,避免闪小羊;这里的通知只用于下拉/回前台主动刷新。
    kHomeRefreshNotifier.value++;
  }

  @override
  void dispose() {
    kHomeRouteObserver.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    _homeScrollController.dispose();
    super.dispose();
    repository.dispose();
  }

  @override
  bool get wantKeepAlive => true;
}

///首页全部数据模块(轮播/线报条/热销榜/限时秒杀/大家都在领)
///模块 provider 内部 watch _homeRefreshTick,自增即全部重拉

///无限下拉瀑布流标题:左侧「今日值得买」图标后台可换,右侧固定文案
class IndexProductTitle extends StatelessWidget {
  const IndexProductTitle({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, left: 12, right: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          //左侧:图标(后台可换)+文字,整体一行
          FutureBuilder<AppLogoConfigItem>(
            future: MyNewApiByAppLogo.loadConfig(),
            initialData: MyNewApiByAppLogo.fallback,
            builder: (context, snapshot) {
              final url = (snapshot.data ?? MyNewApiByAppLogo.fallback)
                  .sectionIconUrl
                  .trim();
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildSectionIcon(url),
                  const SizedBox(width: 4),
                  Text(
                    '今日值得买',
                    style: context.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                    ),
                  ),
                ],
              );
            },
          ),
          Text(
            '好物安利,天天低价',
            style: context.textTheme.bodyMedium
                ?.copyWith(color: Colors.grey, fontSize: 12),
          )
        ],
      ),
    );
  }

  ///标题左侧图标:后台配了URL用网络图(svg用SvgPicture.network),否则用内置图标
  Widget _buildSectionIcon(String url) {
    const size = 26.0;
    if (url.isNotEmpty) {
      final isSvg = url.toLowerCase().split('?').first.endsWith('.svg');
      if (isSvg) {
        return SvgPicture.network(
          url,
          width: size,
          height: size,
          fit: BoxFit.contain,
          placeholderBuilder: (_) => _defaultIcon(),
        );
      }
      return Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => _defaultIcon(),
      );
    }
    return _defaultIcon();
  }

  ///内置默认图标(点赞手势+星星)
  Widget _defaultIcon() => SvgPicture.asset(
        'assets/svg/jrzdm_icon.svg',
        width: 26,
        height: 26,
        fit: BoxFit.contain,
      );
}

///首页"热门推荐"上方的超级红包横幅(好单库CMS tile_long,与参考站hdkcmsc88首页GO横幅一模一样)
///无数据时整块隐藏
class IndexSuperRedPacket extends ConsumerWidget {
  const IndexSuperRedPacket({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ValueListenableBuilder<int>(
      valueListenable: kHomeRefreshNotifier,
      builder: (context, _, __) => ref.watch(_hdkTilesFuture).when(
            data: (items) => items.isEmpty
                ? const SizedBox.shrink()
                : _HdkTileBanner(items: items),
            error: (e, s) => const SizedBox.shrink(),
            loading: () => const SizedBox.shrink(),
          ),
    );
  }
}

///参考站首页同款GO横幅轮播:官方素材图(GO按钮已含在图内),底部红色指示点
class _HdkTileBanner extends StatefulWidget {
  final List<AppCarouselItem> items;

  const _HdkTileBanner({required this.items});

  @override
  State<_HdkTileBanner> createState() => _HdkTileBannerState();
}

class _HdkTileBannerState extends State<_HdkTileBanner> {
  int _cur = 0;

  ///点击横幅:openType=taobao/url/jd 直接唤起淘宝/京东(不经过网站);
  ///douyin 复制口令+唤起抖音;subject 原生专题页;兜底 hdk=APP 内 WebView 打开参考站专题页
  void _open(AppCarouselItem item) {
    switch (item.clickType) {
      case 'taobao':
      case 'jd':
      case 'url':
        if (item.location.isNotEmpty) {
          TaobaoLauncher.open(item.location);
          return;
        }
        break;
      case 'douyin':
        if (item.location.isNotEmpty || item.deeplink.isNotEmpty) {
          openHdkActivity(context,
              type: 'douyin',
              url: item.location,
              deeplink: item.deeplink,
              command: item.taoCode,
              title: item.title);
          return;
        }
        break;
      case 'subject':
        if (item.location.isNotEmpty) {
          context.navToWidget(
              to: SubjectPage(
                  id: item.location, title: item.title, imgUrl: item.imgUrl));
          return;
        }
        break;
    }
    final url = item.location;
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) return;
    if (kIsWeb) {
      launchUrl(uri, webOnlyWindowName: '_blank');
    } else {
      context.push('/webview?url=${Uri.encodeQueryComponent(url)}'
          '&title=${Uri.encodeQueryComponent(item.title.isNotEmpty ? item.title : '活动专场')}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kDefaultPadding),
      child: Column(
        children: [
          //官方tile_long素材:722x169,GO按钮在图内,contain完整展示不裁切
          AspectRatio(
            aspectRatio: 4.27,
            child: Swiper(
              autoplay: items.length > 1,
              loop: items.length > 1,
              itemCount: items.length,
              onIndexChanged: (i) {
                if (mounted && i != _cur) setState(() => _cur = i);
              },
              onTap: (i) => _open(items[i]),
              itemBuilder: (context, index) {
                final item = items[index];
                return ExtendedImage.network(
                  item.imgUrl,
                  fit: BoxFit.contain,
                  width: double.infinity,
                  height: double.infinity,
                  cache: true,
                  loadStateChanged: (state) {
                    if (state.extendedImageLoadState == LoadState.failed) {
                      return _tileFallback(item.title);
                    }
                    return null;
                  },
                );
              },
            ),
          ),
          //底部红色指示点(与参考站一致)
          if (items.length > 1) ...[
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                items.length,
                (i) => Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i == _cur
                        ? const Color(0xFFE5333F)
                        : const Color(0xFFFFC9D4),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  ///素材加载失败时兜底:红底白字活动名
  Widget _tileFallback(String title) {
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            colors: [Color(0xFFFF4E00), Color(0xFFFE2E45)]),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(title.isEmpty ? '领红包领福利' : title,
          style: const TextStyle(
              color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
    );
  }
}

///首页的产品瀑布流列表
class IndexProducts extends ConsumerWidget {
  const IndexProducts({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final products =
        ref.watch(riverpodIndexProducts.select((value) => value.products));
    return SliverPadding(
        padding: const EdgeInsets.all(8),
        sliver: SliverWaterfallFlow.count(
          crossAxisCount: 2,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: products.map(WaterfallGoodsCard.new).toList(),
        ));
  }
}

class _Space extends StatelessWidget {
  const _Space();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: kDefaultPadding,
    );
  }
}
