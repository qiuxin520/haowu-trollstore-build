part of 'index.dart';

///二级页面(点进去的页面)固定浅色:页面内 Theme.of(context) 取浅色主题,不再跟随系统深色。
///首页等主分支不套用,继续跟随系统深浅色。
Widget forceLightPage(Widget child) {
  final base = MyAppTheme.getTheme(0);
  return Theme(
    data: base.copyWith(
      scaffoldBackgroundColor: Colors.white,
      cardTheme: const CardThemeData(
          elevation: 0, margin: EdgeInsets.zero, color: Colors.white),
      bottomNavigationBarTheme:
          const BottomNavigationBarThemeData(backgroundColor: Colors.white),
    ),
    child: child,
  );
}

/// App 不申请系统定位权限:打车/酒店等 H5 活动页按网络(IP)定位当前城市。
/// Android 直接拒绝 WebView 的 geolocation 请求,让 H5 走自身 IP 定位兜底,
/// 不再弹系统授权框;iOS 同理不声明定位用途,由 H5 自行网络定位。
Future<void> _enableWebviewGeolocation(WebViewController controller) async {
  try {
    if (Platform.isAndroid) {
      final platform = controller.platform;
      if (platform is android_webview.AndroidWebViewController) {
        await platform.setGeolocationEnabled(true);
        await platform.setGeolocationPermissionsPromptCallbacks(
          onShowPrompt: (_) async =>
              const android_webview.GeolocationPermissionsResponse(
                  allow: false, retain: false),
        );
      }
    }
  } catch (_) {
    //定位不可用时不影响页面正常浏览
  }
}

PagerUtil pagerUtil = GetIt.instance.get<PagerUtil>();

class PagerUtil {
  ///首页
  Pager get app => const Pager(routername: '/app');

  /// home
  Pager get home => const Pager(routername: '/home');

  ///设置
  Pager get setting => const Pager(routername: '/setting');

  ///登录
  Pager get login => const Pager(routername: '/login');

  ///大淘客热销榜
  Pager get hotRank => const Pager(routername: '/hot-rank');

  ///实时疯抢榜(大淘客实时榜)
  Pager get hotRankLive => const Pager(routername: '/hot-rank-live');

  ///细分类目热销榜(详情页疯抢榜「查看」进入)
  Pager get subdivisionRank => const Pager(routername: '/subdivision-rank');

  ///应用内商家店铺页(详情页店铺卡「全部商品」进入)
  Pager get shop => const Pager(routername: '/shop');

  ///复购榜
  Pager get hotRankRebuy => const Pager(routername: '/hot-rank-rebuy');

  ///折上折
  Pager get zhe => const Pager(routername: '/zhe');

  ///定时抢购(整点秒杀)
  Pager get ddq => const Pager(routername: '/ddq');

  ///线报中心
  Pager get xianbao => const Pager(routername: '/xianbao');

  ///优惠情报(抢购排行榜)
  Pager get panic => const Pager(routername: '/panic');

  ///大淘客活动商品列表
  Pager get dtkActivityGoods => const Pager(routername: '/dtk-activity-goods');

  ///品牌
  Pager get brand => const Pager(routername: '/brand');

  ///搜索
  Pager get search => const Pager(routername: '/search');

  ///订单
  Pager get order => const Pager(routername: '/order');

  ///产品详情
  Pager get goodsDetail => const Pager(routername: "/goods");

  ///9.9
  Pager get nineNine => const Pager(routername: '/nine-nine');

  ///小编推荐(CMS种草社区)
  Pager get editorRecommend => const Pager(routername: '/editor-recommend');

  ///大分类
  Pager get mainCategory => const Pager(routername: '/cates');

  /// 我的喜欢(收藏商品列表)
  Pager get fav => const Pager(routername: '/fav');

  ///收藏商品列表(从「我的」宫格进入)
  Pager get myLikes => const Pager(routername: '/my-likes');

  ///浏览足迹
  Pager get footprint => const Pager(routername: '/footprint');

  ///聚推客福利(星返本地生活同款)
  Pager get jutuike => const Pager(routername: '/jutuike');

  ///个人中心
  Pager get profile => const Pager(routername: '/profile');

  ///AI 导购助手(小淘)
  Pager get aiGuide => const Pager(routername: '/ai-guide');
}

FutureOr<String?> redirectToLogin(BuildContext context, GoRouterState state) {
  if (UserApi.userToken.isEmpty) {
    return pagerUtil.login.routername;
  }
  return null;
}

///页面路由
final routers = GoRouter(
  //根导航器也挂首页观察者:详情页等顶层路由返回时通知首页刷新
  observers: [kHomeRouteObserver, kPerfRouteObserver],
  initialLocation: pagerUtil.home.routername,
  routes: [
    StatefulShellRoute.indexedStack(
      branches: [
        //首页分支:挂路由观察者,详情页返回时自动刷新首页数据
        StatefulShellBranch(
          observers: [kHomeRouteObserver, kPerfRouteObserver],
          routes: [
            GoRoute(
              path: pagerUtil.home.routername,
              builder: (context, state) => const IndexHomeNew(),
            ),
          ],
        ),
        StatefulShellBranch(routes: [
          GoRoute(
            path: pagerUtil.editorRecommend.routername,
            builder: (context, state) => const HdkFindIndex(),
          ),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(
            path: pagerUtil.xianbao.routername,
            builder: (context, state) => const XianbaoIndex(),
          ),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(
            path: pagerUtil.mainCategory.routername,
            builder: (context, state) => forceLightPage(const CategoryIndexPage()),
          ),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(
            path: pagerUtil.fav.routername,
            builder: (context, state) => const MineIndexHome(),
          ),
        ])
      ],
      builder: (context, state, child) {
        final isDesk = context.isDesktop;
        final view =
            isDesk ? DesktopApp(child: child) : MobileApp(child: child);
        return InitView(view);
      },
    ),
    GoRoute(
      path: pagerUtil.app.routername,
      builder: (context, state) => const IndexHomeNew(),
    ),
    GoRoute(
      path: pagerUtil.setting.routername,
      builder: (context, state) {
        return forceLightPage(const SettingIndex());
      },
    ),
    GoRoute(
      path: pagerUtil.login.routername,
      builder: (context, state) {
        return forceLightPage(const UserLoginPage());
      },
    ),
    GoRoute(
      path: pagerUtil.hotRank.routername,
      builder: (context, state) {
        return forceLightPage(const HotRankPage());
      },
    ),
    GoRoute(
      path: pagerUtil.hotRankLive.routername,
      builder: (context, state) {
        return forceLightPage(const HotRankPage(initialRank: 1));
      },
    ),
    GoRoute(
      path: pagerUtil.hotRankRebuy.routername,
      builder: (context, state) {
        return forceLightPage(const HotRankPage(initialRank: 4));
      },
    ),
    GoRoute(
      path: pagerUtil.subdivisionRank.routername,
      builder: (context, state) {
        final q = state.uri.queryParameters;
        return forceLightPage(SubdivisionRankPage(
          subdivisionId: q['id'] ?? '',
          subdivisionName: q['name'] ?? '',
        ));
      },
    ),
    GoRoute(
      path: pagerUtil.shop.routername,
      builder: (context, state) {
        final q = state.uri.queryParameters;
        return forceLightPage(ShopPage(
          sellerId: q['sellerId'] ?? '',
          shopName: q['shopName'] ?? '',
          shopLogo: q['shopLogo'] ?? '',
          shopType: num.tryParse(q['shopType'] ?? '0') ?? 0,
          descScore: num.tryParse(q['descScore'] ?? '0') ?? 0,
          serviceScore: num.tryParse(q['serviceScore'] ?? '0') ?? 0,
          shipScore: num.tryParse(q['shipScore'] ?? '0') ?? 0,
        ));
      },
    ),
    GoRoute(
      path: pagerUtil.zhe.routername,
      builder: (context, state) {
        return forceLightPage(const ZheIndex());
      },
    ),
    GoRoute(
      path: pagerUtil.ddq.routername,
      builder: (context, state) {
        return forceLightPage(const DdqIndexHome());
      },
    ),
    GoRoute(
      path: pagerUtil.nineNine.routername,
      builder: (context, state) {
        return forceLightPage(const JiuJiuIndex());
      },
    ),
    GoRoute(
      path: '/bybt',
      builder: (context, state) {
        return forceLightPage(const ByBtIndex());
      },
    ),
    GoRoute(
      path: '/big-coupon',
      builder: (context, state) {
        return forceLightPage(const BigCouponIndex());
      },
    ),
    GoRoute(
      path: pagerUtil.xianbao.routername,
      builder: (context, state) {
        return forceLightPage(const XianbaoIndex());
      },
    ),
    GoRoute(
      path: pagerUtil.panic.routername,
      builder: (context, state) {
        return forceLightPage(const PanicBuyingPage());
      },
    ),
    GoRoute(
      path: pagerUtil.dtkActivityGoods.routername,
      builder: (context, state) {
        final params = state.extra as Map<String, dynamic>;
        return forceLightPage(DtkActivityGoodsPage(
            activityId: params['activityId'] as int,
            name: params['name'] as String));
      },
    ),
    GoRoute(
      path: pagerUtil.brand.routername,
      builder: (context, state) {
        return forceLightPage(const BrandListPage());
      },
    ),
    GoRoute(
      path: pagerUtil.search.routername,
      // iOS 用 CupertinoPage 才有系统左滑返回手势,MaterialPage 没有。
      pageBuilder: (context, state) {
        final child = forceLightPage(const SearchPage());
        return defaultTargetPlatform == TargetPlatform.iOS
            ? CupertinoPage<void>(key: state.pageKey, child: child)
            : MaterialPage<void>(key: state.pageKey, child: child);
      },
    ),
    GoRoute(
      path: pagerUtil.order.routername,
      builder: (context, state) => forceLightPage(const UserOrderIndex()),
    ),
    GoRoute(
      path: pagerUtil.aiGuide.routername,
      builder: (context, state) => forceLightPage(const AiGuidePage()),
    ),
    GoRoute(
      path: pagerUtil.footprint.routername,
      builder: (context, state) => forceLightPage(const FootprintPage()),
    ),
    GoRoute(
      path: pagerUtil.myLikes.routername,
      builder: (context, state) => forceLightPage(const FavoriteIndexHome()),
    ),
    GoRoute(
      path: pagerUtil.jutuike.routername,
      builder: (context, state) => forceLightPage(const JutuikPage()),
    ),
    GoRoute(
      path: pagerUtil.goodsDetail.routername,
      // iOS 用 CupertinoPage:MaterialPageRoute 没有左滑返回手势,
      // 详情页由 context.push 入栈,换 CupertinoPage 即恢复系统左滑返回
      pageBuilder: (context, state) {
        //剪贴板识别等库外商品:extra 传入 _DetailExtra,APP内直接渲染不走详情接口
        final extra = state.extra;
        final detailExtra = extra is DetailExtra ? extra : null;
        final child = forceLightPage(HaoDanKuDetailItem(
          goodsId: detailExtra?.product.goodsId ??
              (extra is String ? extra : null) ??
              state.uri.queryParameters['goodsId'] ??
              '',
          initialProduct: detailExtra?.product,
          initialCouponLink: detailExtra?.couponLink,
        ));
        return defaultTargetPlatform == TargetPlatform.iOS
            ? CupertinoPage<void>(key: state.pageKey, child: child)
            : MaterialPage<void>(key: state.pageKey, child: child);
      },
    ),
    GoRoute(
        path: '/webview',
        builder: (context, state) {
          final q = state.uri.queryParameters;
          // back=home：返回直接回 APP 首页（聚推客底栏落地页用），否则默认逐级返回
          final backHome = q['back'] == 'home';
          final loading = ValueNotifier<bool>(true);
          final controller = WebViewController();
          controller
            ..setJavaScriptMode(JavaScriptMode.unrestricted)
            ..setBackgroundColor(Colors.white)
            ..setNavigationDelegate(NavigationDelegate(
              //加载期间显示白色loading占位,避免H5首屏黑屏
              onPageStarted: (_) => loading.value = true,
              // 兜底 WebView 里若出现淘宝 scheme，也交给全站统一入口唤端，
              // 避免在 WebView 内直接失败（https 页面仍留在 WebView，自动领券脚本继续生效）。
              onNavigationRequest: (request) async {
                final u = request.url;
                if (u.startsWith('taobao://') ||
                    u.startsWith('tmall://') ||
                    u.startsWith('tbopen') ||
                    u.startsWith('haowuanli://')) {
                  if (!kIsWeb) await TaobaoLauncher.open(u);
                  return NavigationDecision.prevent;
                }
                return NavigationDecision.navigate;
              },
              onPageFinished: (url) async {
                loading.value = false;
                //外部唤起/浏览器都失败时的兜底:App内WebView里自动点掉「立即领取」,
                //用户不必再手动领券(只匹配领券按钮,不会点「立即购买」等下单按钮)
                for (var i = 0; i < 10; i++) {
                  await Future.delayed(const Duration(milliseconds: 600));
                  try {
                    await controller.runJavaScript(_autoClaimCouponJs);
                    await controller.runJavaScript(_hideMisleadingCouponTierJs);
                  } catch (_) {
                    return;
                  }
                }
              },
            ))
            ..loadRequest(Uri.parse(q['url'] ?? 'about:blank'));
          //不申请系统定位权限:H5 活动页自行按网络(IP)定位,WebView 拒绝 geolocation
          if (!kIsWeb) _enableWebviewGeolocation(controller);
          return forceLightPage(PopScope(
            canPop: !backHome,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop && backHome) context.go('/home');
            },
            child: Scaffold(
              appBar: AppBar(
                title: Text(q['title'] ?? ''),
                leading: backHome
                    ? IconButton(
                        icon: const Icon(Icons.arrow_back_ios),
                        onPressed: () => context.go('/home'),
                      )
                    : null,
              ),
              body: ValueListenableBuilder<bool>(
                valueListenable: loading,
                builder: (context, isLoading, _) {
                  return Stack(
                    children: [
                      WebViewWidget(controller: controller),
                      if (isLoading)
                        Container(
                          color: Colors.white,
                          alignment: Alignment.center,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SheepLoading(),
                              const SizedBox(height: 14),
                              Text('正在加载…',
                                  style: TextStyle(
                                      color: Colors.grey.shade600,
                                      fontSize: 13)),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ));
        })
  ],
);

///WebView 兜底自动领券脚本:页面加载完成后轮询查找「立即领取 / 领券购买」等按钮并点击一次。
///只匹配领券类文案,明确排除「已领取」与不含「领券」的「立即购买」,避免误触发下单。
const String _autoClaimCouponJs = r'''
(function(){
  if (window.__wbAutoClaimed) return;
  var words = ['立即领取','立即领券','领券购买','领取优惠券','马上领取','点击领取','领券'];
  var nodes = document.querySelectorAll('a,button,div,span,li,p,input');
  for (var i=0;i<nodes.length;i++){
    var e=nodes[i];
    var t=(e.innerText||e.value||e.textContent||'').replace(/\s/g,'');
    if(!t||t.length>14) continue;
    if(t.indexOf('已领')>=0||t.indexOf('已抢')>=0||t.indexOf('立即购买')>=0) continue;
    var hit=false;
    for(var j=0;j<words.length;j++){ if(t.indexOf(words[j])>=0){hit=true;break;} }
    if(!hit) continue;
    var r=e.getBoundingClientRect();
    if(r.width===0&&r.height===0) continue;
    window.__wbAutoClaimed=1;
    e.click();
    if(e.parentElement&&e.parentElement.click) e.parentElement.click();
    break;
  }
})();
''';

///「任选N件」多件优惠商品：淘宝粉丝福利购 H5 会同时渲染「买1件 每件省X元」
///和「买N件 每件省Y元」两行，前者是凑单门槛造成的误导展示（大淘客只展示
///多件优惠那一行）。这里只在页面明确写了「任选N件」且确实存在对应「买N件」
///行时，隐藏那条单件行，避免用户误以为买1件也能省全额券。
const String _hideMisleadingCouponTierJs = r'''
(function(){
  if (window.__wbHideMisleadingTier) return;
  var body = (document.body.innerText||document.body.textContent||'').replace(/\s/g,'');
  var m = body.match(/任选([2-9])件/);
  if (!m) return;
  var n = m[1];
  var nodes = document.querySelectorAll('div,section,li,p,span');
  var hasMulti = false;
  var singles = [];
  for (var i=0;i<nodes.length;i++){
    var e=nodes[i];
    var t=(e.innerText||e.textContent||'').replace(/\s/g,'');
    if (!t || t.length>160) continue;
    var multiRe = new RegExp('买'+n+'件[\\s\\S]{0,30}每件省');
    if (multiRe.test(t)) hasMulti = true;
    if (!/买[1一]件[\s\S]{0,30}每件省/.test(t)) continue;
    //只取最内层命中节点，避免把整块优惠券区一起隐藏
    var childHit = false;
    var children = e.querySelectorAll('div,section,li,p,span');
    for (var j=0;j<children.length;j++){
      var ct=(children[j].innerText||children[j].textContent||'').replace(/\s/g,'');
      if (/买[1一]件[\s\S]{0,30}每件省/.test(ct)) { childHit = true; break; }
    }
    if (!childHit) singles.push(e);
  }
  if (!hasMulti || !singles.length) return;
  window.__wbHideMisleadingTier = 1;
  for (var k=0;k<singles.length;k++){
    var box = singles[k];
    //向上最多找两层，连同「立即领券」按钮整行隐藏，避免出现空白色块
    for (var p=0;p<2 && box.parentElement;p++){
      var parent = box.parentElement;
      var pt=(parent.innerText||parent.textContent||'').replace(/\s/g,'');
      //父节点若同时包含多件行，说明是两行共用的外层容器，不能一起隐藏
      if (pt.length<200 && pt.indexOf('立即领券')>=0 &&
          pt.indexOf('买'+n+'件')<0) { box = parent; }
      break;
    }
    box.style.display = 'none';
  }
})();
''';
