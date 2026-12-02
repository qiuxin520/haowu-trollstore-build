import '../../widgets/sheep_loading_widget.dart';
import 'package:dd_js_util/model/models.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../api/new/part.dart';

/// 聚推客 wap 落地页同款首页（gczwc12n.jutuike.cn）。
/// 数据全部来自服务端代理的真实接口；点击走服务端转链，佣金归自己。
/// 底栏「电商购物」跳 APP 搜索页。
class JutuikPage extends StatefulWidget {
  const JutuikPage({super.key});

  @override
  State<JutuikPage> createState() => _JutuikPageState();
}

class _JutuikPageState extends State<JutuikPage> {
  // 页面级缓存：从搜索页/落地页返回时直接复用，避免重新请求导致「重新加载」转圈
  static JutuikWapHome? _cachedHome;
  static List<JutuikMovie>? _cachedMovies;
  static List<JutuikCoupon>? _cachedCoupons;

  JutuikWapHome _home = JutuikWapHome.empty;
  List<JutuikMovie> _movies = const [];
  List<JutuikCoupon> _coupons = const [];
  bool _loading = true;
  int _catIndex = 0;
  late final PageController _swiperCtrl;
  int _swiperIndex = 0;
  final Set<String> _opening = {};

  @override
  void initState() {
    super.initState();
    _swiperCtrl = PageController(viewportFraction: 0.92);
    _load();
  }

  @override
  void dispose() {
    _swiperCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    // 有缓存先秒显，再后台刷新；下拉刷新会强制重新拉取
    final cached = _cachedHome != null;
    if (cached) {
      setState(() {
        _home = _cachedHome!;
        _movies = _cachedMovies ?? const [];
        _coupons = _cachedCoupons ?? const [];
        _loading = false;
      });
    } else {
      setState(() => _loading = true);
    }
    final results = await Future.wait([
      MyJutuikWapHomeApi().request(RequestParams(
          showDefaultLoading: false, showErrorMsg: false)),
      MyJutuikMoviesApi().request(RequestParams(
          showDefaultLoading: false, showErrorMsg: false)),
      MyJutuikCouponsApi().request(RequestParams(
          showDefaultLoading: false, showErrorMsg: false)),
    ]);
    if (!mounted) return;
    final home = results[0] as JutuikWapHome;
    final movies = (results[1] as List).cast<JutuikMovie>();
    final coupons = (results[2] as List).cast<JutuikCoupon>();
    // 接口失败返回空时不覆盖已有缓存，避免闪成空白
    if (home.bottomBar.isEmpty && cached) return;
    _cachedHome = home;
    _cachedMovies = movies;
    _cachedCoupons = coupons;
    setState(() {
      _home = home;
      _movies = movies;
      _coupons = coupons;
      _loading = false;
    });
  }

  Future<void> _open(String actId, {String title = ''}) async {
    if (actId.isEmpty || _opening.contains(actId)) return;
    _opening.add(actId);
    try {
      final link = await MyJutuikLinkApi.query(actId);
      final url = link['url'] ?? link['h5'] ?? link['longH5'] ?? '';
      // 原生 App scheme(imeituan:// / tbopen:// / eleme://)，优先拉起对应 App；
      // 未安装/拉起失败/无 deeplink 则在 APP 内 WebView 打开 H5 落地页。
      final deeplink = link['deeplink'] ?? '';
      if (!kIsWeb && deeplink.isNotEmpty) {
        final deepUri = Uri.tryParse(deeplink);
        if (deepUri != null && deepUri.hasScheme) {
          try {
            if (await canLaunchUrl(deepUri)) {
              final opened = await launchUrl(deepUri,
                  mode: LaunchMode.externalApplication);
              if (opened) return;
            }
          } catch (_) {
            // 拉起失败继续在 APP 内打开 H5
          }
        }
      }
      if (url.isEmpty) {
        if (mounted) _toast('活动链接获取失败，请稍后重试');
        return;
      }
      final uri = Uri.tryParse(url);
      if (uri == null || !uri.hasScheme) {
        if (mounted) _toast('活动链接无效');
        return;
      }
      if (kIsWeb) {
        // Web 端不支持应用内 WebView，开新标签页
        launchUrl(uri, webOnlyWindowName: '_blank');
      } else {
        // APP 内打开：返回时回到聚推客页（从哪来回哪去）
        final name = title.isNotEmpty ? title : (link['actName'] ?? '活动详情');
        if (mounted) {
          context.push('/webview?url=${Uri.encodeQueryComponent(url)}'
              '&title=${Uri.encodeQueryComponent(name)}');
        }
      }
    } catch (_) {
      if (mounted) _toast('打开失败，请稍后重试');
    } finally {
      _opening.remove(actId);
    }
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), duration: const Duration(seconds: 2)));
  }

  void _onBottomTap(JutuikBottom item) {
    // 首页 -> APP 首页
    if (item.title.contains('首页') || item.source == 'home') {
      context.go('/home');
      return;
    }
    // 电商购物 -> APP 搜索页。先 go 回首页重置路由栈，再 push 搜索页：
    // 这样搜索页的返回（头部箭头/物理键/iOS 左滑）都会回到 APP 首页，
    // 而不是因为 go 清空了栈、搜索页成为根路由导致 pop 直接退出 APP。
    if (item.source == 'dianshang_all' || item.title.contains('购物')) {
      context.go('/home');
      // go 是异步调度的，等它生效后再 push，避免被同一次导航覆盖
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.push('/search');
      });
      return;
    }
    // 美团团购 / 酒店 -> 打开真实频道落地页（带自己的 code）
    // APP 走应用内 WebView（back=home 返回直接回首页）；Web 端 webview 不支持，开新标签页
    if (item.imagesBg.isNotEmpty) {
      final uri = Uri.parse(item.imagesBg);
      if (kIsWeb) {
        launchUrl(uri, webOnlyWindowName: '_blank');
      } else {
        context.push('/webview?url=${Uri.encodeQueryComponent(item.imagesBg)}'
            '&title=${Uri.encodeQueryComponent(item.title)}&back=home');
      }
      return;
    }
    _toast('${item.title}功能开发中');
  }

  /// 返回：优先 pop 回到上一个页面（宫格是 context.push 进来的）。
  /// 不能直接用 context.go('/home')：Web 端 push 不改 URL hash，路由状态
  /// 仍视为 /home，go('/home') 会被判为"已在该路由"而不触发导航，导致
  /// 点返回没反应。APP 端 push 有真实栈，pop 同样正确回到首页。
  void _goHome() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF121212)
          : const Color(0xFFF5F5F5),
      body: Stack(
        children: [
          _loading
              ? const Center(
                  child: SheepLoading())
              : RefreshIndicator(
                  onRefresh: _load,
                  color: const Color(0xFFF0453A),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.zero,
                    children: [
                      _buildSwiper(),
                      _buildCategoryTabs(),
                      _buildGrid(),
                      const SizedBox(height: 10),
                      _buildBigCards(),
                      _buildSmallCards(),
                      const SizedBox(height: 10),
                      _buildMovies(),
                      const SizedBox(height: 10),
                      _buildCoupons(),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
          // 悬浮返回按钮：点它直接回 APP 首页
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            left: 12,
            child: GestureDetector(
              onTap: _goHome,
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: Colors.black38,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.arrow_back_ios_new,
                    color: Colors.white, size: 18),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomBar(),
    );
  }

  // ---------- 顶部轮播 ----------
  Widget _buildSwiper() {
    final items = _home.swiper;
    if (items.isEmpty) return const SizedBox(height: 8);
    // 原图是 2.5:1 横幅，用 BoxFit.contain 完整显示，不再裁掉左右文字
    return Container(
      height: 200,
      color: const Color(0xFF8AD0F2),
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          PageView.builder(
            controller: _swiperCtrl,
            itemCount: items.length,
            onPageChanged: (i) => setState(() => _swiperIndex = i),
            itemBuilder: (_, i) => GestureDetector(
              onTap: () => _open(items[i].actId, title: items[i].name),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                // 明确给 180 高、满宽，BoxFit.contain 完整显示 2.5:1 横幅不裁切
                child: SizedBox(
                  width: double.infinity,
                  height: 180,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      color: const Color(0xFF8AD0F2),
                      alignment: Alignment.center,
                      child: _netImage(items[i].images, fit: BoxFit.contain),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 8,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(items.length, (i) {
                final active = i == _swiperIndex;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: active ? 14 : 6,
                  height: 5,
                  decoration: BoxDecoration(
                    color: active ? Colors.white : Colors.white54,
                    borderRadius: BorderRadius.circular(3),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  // ---------- 分类 Tab ----------
  Widget _buildCategoryTabs() {
    final keys = _home.categories.keys.toList()..sort();
    if (keys.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: SizedBox(
        height: 32,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          itemCount: keys.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) {
            final active = i == _catIndex;
            return GestureDetector(
              onTap: () => setState(() => _catIndex = i),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active ? const Color(0xFFF0453A) : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  _home.categories[keys[i]] ?? '',
                  style: TextStyle(
                    color: active ? Colors.white : const Color(0xFF333333),
                    fontSize: 14,
                    fontWeight: active ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // ---------- 分类宫格 ----------
  Widget _buildGrid() {
    if (_home.groups.isEmpty) return const SizedBox.shrink();
    final items = _catIndex < _home.groups.length
        ? _home.groups[_catIndex]
        : _home.groups.first;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      padding: const EdgeInsets.fromLTRB(6, 16, 6, 10),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 5,
          mainAxisSpacing: 14,
          crossAxisSpacing: 2,
          childAspectRatio: .72,
        ),
        itemCount: items.length,
        itemBuilder: (_, i) => _gridItem(items[i]),
      ),
    );
  }

  Widget _gridItem(JutuikNavItem e) {
    return GestureDetector(
      onTap: () => _open(e.actId, title: e.name),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 48,
            height: 48,
            child: _netImage(e.images, fit: BoxFit.contain),
          ),
          const SizedBox(height: 5),
          Text(e.name,
              style: const TextStyle(fontSize: 12, color: Color(0xFF222222)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          Text(e.tips,
              style: const TextStyle(fontSize: 10, color: Color(0xFF999999)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  // ---------- 外卖大卡（前2张）----------
  Widget _buildBigCards() {
    final cards = _home.cards.where((e) => e.img.isNotEmpty).toList();
    if (cards.isEmpty) return const SizedBox.shrink();
    final big = cards.take(2).toList();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: big
            .map((e) => Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: GestureDetector(
                      onTap: () => _open(e.actId),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: AspectRatio(
                          aspectRatio: 1.25,
                          child: _netImage(e.img, fit: BoxFit.cover),
                        ),
                      ),
                    ),
                  ),
                ))
            .toList(),
      ),
    );
  }

  // ---------- 打车/酒店小卡（后3张）----------
  Widget _buildSmallCards() {
    final cards = _home.cards.where((e) => e.img.isNotEmpty).toList();
    if (cards.length <= 2) return const SizedBox.shrink();
    final small = cards.skip(2).take(3).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
      child: Row(
        children: small
            .map((e) => Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: GestureDetector(
                      onTap: () => _open(e.actId),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: AspectRatio(
                          aspectRatio: 1.15,
                          child: _netImage(e.img, fit: BoxFit.cover),
                        ),
                      ),
                    ),
                  ),
                ))
            .toList(),
      ),
    );
  }

  // ---------- 影院热映 ----------
  Widget _buildMovies() {
    if (_movies.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: Column(
        children: [
          Row(
            children: const [
              Text('影院热映',
                  style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF222222))),
              Spacer(),
              Text('更多 >',
                  style: TextStyle(fontSize: 13, color: Color(0xFF999999))),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 176,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _movies.length,
              itemBuilder: (_, i) {
                final m = _movies[i];
                return Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: SizedBox(
                    width: 96,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(
                            width: 96,
                            height: 120,
                            child: _netImage(m.pic, fit: BoxFit.cover),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(m.name,
                            style: const TextStyle(
                                fontSize: 12, color: Color(0xFF333333)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 5),
                        SizedBox(
                          width: 72,
                          height: 26,
                          child: TextButton(
                            onPressed: () => _open('76'),
                            style: TextButton.styleFrom(
                              backgroundColor: const Color(0xFFFFC107),
                              padding: EdgeInsets.zero,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(13)),
                            ),
                            child: const Text('购票',
                                style: TextStyle(
                                    color: Color(0xFF333333), fontSize: 12)),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ---------- 今日必抢 ----------
  Widget _buildCoupons() {
    if (_coupons.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: Column(
        children: [
          Row(
            children: [
              const Text('今日必抢',
                  style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF222222))),
              const SizedBox(width: 8),
              const Text('超值券包、外卖到家',
                  style: TextStyle(fontSize: 12, color: Color(0xFF999999))),
              const Spacer(),
              const Text('更多 >',
                  style: TextStyle(fontSize: 13, color: Color(0xFF999999))),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 150,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _coupons.length,
              itemBuilder: (_, i) {
                final c = _coupons[i];
                return Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: SizedBox(
                    width: 100,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: SizedBox(
                                width: 100,
                                height: 92,
                                child: _netImage(c.image, fit: BoxFit.cover),
                              ),
                            ),
                            if (c.discount.isNotEmpty)
                              Positioned(
                                left: 0,
                                top: 0,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 5, vertical: 2),
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFFF5A3A),
                                    borderRadius: BorderRadius.only(
                                        topLeft: Radius.circular(8),
                                        bottomRight: Radius.circular(8)),
                                  ),
                                  child: Text(c.discount,
                                      style: const TextStyle(
                                          color: Colors.white, fontSize: 11)),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(c.name,
                            style: const TextStyle(
                                fontSize: 11, color: Color(0xFF333333)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                        Row(
                          children: [
                            Text('¥${c.sellPrice}',
                                style: const TextStyle(
                                    fontSize: 14,
                                    color: Color(0xFFF0453A),
                                    fontWeight: FontWeight.bold)),
                            const SizedBox(width: 3),
                            Text('¥${c.originalPrice}',
                                style: const TextStyle(
                                    fontSize: 10,
                                    color: Color(0xFFBBBBBB),
                                    decoration: TextDecoration.lineThrough)),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ---------- 底部导航 ----------
  Widget _buildBottomBar() {
    // 去掉「我的」，只保留 首页/美团团购/酒店/电商购物 四项
    final bars = _home.bottomBar
        .where((b) => !b.title.contains('我的'))
        .toList();
    if (bars.isEmpty) return const SizedBox.shrink();
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: .06),
              blurRadius: 10,
              offset: const Offset(0, -2)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 58,
          child: Row(
            children: bars
                .map((b) => Expanded(
                      child: GestureDetector(
                        onTap: () => _onBottomTap(b),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 24,
                              height: 24,
                              child: _netImage(b.images, fit: BoxFit.contain),
                            ),
                            const SizedBox(height: 3),
                            Text(b.title,
                                style: const TextStyle(
                                    fontSize: 11, color: Color(0xFF666666))),
                          ],
                        ),
                      ),
                    ))
                .toList(),
          ),
        ),
      ),
    );
  }

  Widget _netImage(String url, {BoxFit fit = BoxFit.cover}) {
    if (url.isEmpty) {
      return Container(
          color: const Color(0xFFF0F0F0),
          child: const Icon(Icons.image, color: Colors.grey, size: 28));
    }
    // APP 端直连聚推客 CDN(实测 0.1s);Web 端 canvas 有校验,保留服务端代理
    final imageUrl = kIsWeb ? buildImgProxyUrl(url) : url;
    return Image.network(
      imageUrl,
      fit: fit,
      loadingBuilder: (_, child, progress) {
        if (progress == null) return child;
        return Container(
            color: const Color(0xFFF5F5F5),
            alignment: Alignment.center,
            child: const SizedBox(
                width: 20,
                height: 20,
                child: SheepLoading()));
      },
      errorBuilder: (_, __, ___) => Image.network(
        url,
        fit: fit,
        errorBuilder: (_, __, ___) => Container(
            color: const Color(0xFFF0F0F0),
            alignment: Alignment.center,
            child: const Icon(Icons.broken_image, color: Colors.grey, size: 24)),
      ),
    );
  }
}
