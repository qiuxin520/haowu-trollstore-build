import '../../widgets/sheep_loading_widget.dart';
import 'package:dd_js_util/model/models.dart';
import 'package:extended_image/extended_image.dart';
import 'package:flutter/material.dart';
import 'package:loading_more_list_fast/loading_more_list_fast.dart';
import 'package:loading_more_list_library_fast/loading_more_list_library_fast.dart';

import '../../api/new/part.dart';
import '../../service/platform_app_launcher.dart';
import '../../widgets/app_refresh.dart';
import '../../widgets/loading/custom_loading_more_widget.dart';
import '../../widgets/platform_channel_header.dart';

/// 拼多多频道(参考站 hdkcmsc88 宫格「拼多多」入口 inside-page/home/index?pt=1 的APP原生版):
/// 数据源 dd_server /api/hdk/pdd-category + /api/hdk/pdd-items
/// (好单库 CMS duohaodan 接口,免apikey,服务端注入站点cid),不走任何网页。
/// 商品点击先走 /api/hdk/convert 转成带自己 pddPid 的推广短链,再唤起拼多多App,
/// 未装App时用浏览器打开 p.pinduoduo.com 短链(会自动唤起 App)。
class PddPage extends StatefulWidget {
  ///活动入口(如首页banner「拼多多低价爆款」)跳转进来的初始筛选。
  ///传 'tag:16' 等则进入后直接展示对应活动商品,配合独立页面栈实现"点击跳转"体验。
  final String? initialTag;
  ///独立活动页标题(顶部header显示),空=平台频道默认头部
  final String? activityTitle;

  const PddPage({super.key, this.initialTag, this.activityTitle});

  @override
  State<PddPage> createState() => _PddPageState();
}

class _PddPageState extends State<PddPage> {
  /// 拼多多品牌红
  static const _theme = Color(0xFFE02E24);

  List<PddCategory> _categories = [];
  List<PddBanner> _banners = [];
  String _selectedId = '0';
  bool get _isActivityPage => widget.activityTitle != null && widget.activityTitle!.isNotEmpty;
  bool _loadingCates = true;
  int _bannerIndex = 0;
  double _bannerDownX = 0;
  bool _bannerMouseDragged = false;
  final PageController _bannerController = PageController();

  @override
  void dispose() {
    _bannerController.dispose();
    super.dispose();
  }

  ///参考站拼多多功能图标行(本地打包,避免依赖外部CDN)
  ///第3项是后端 getChoiceness 的 activity_tags 值(抓包参考站真实参数)
  static const _funcIcons = [
    ('assets/images/channel/nav-pdd-1.png', '多多秒杀', '4'),
    ('assets/images/channel/nav-pdd-2.png', '百亿补贴', '7'),
    ('assets/images/channel/nav-pdd-3.png', '千万补贴', '10851'),
    ('assets/images/channel/nav-pdd-4.png', '精选爆品', '10564'),
    ('assets/images/channel/nav-pdd-5.png', '品牌好货', '24'),
  ];

  @override
  void initState() {
    super.initState();
    if (widget.initialTag != null && widget.initialTag!.isNotEmpty) {
      _selectedId = widget.initialTag!;
    }
    _loadCategories();
    _loadBanners();
  }

  Future<void> _loadCategories() async {
    try {
      final list = await MyPddCategoryApi()
          .request(RequestParams(showDefaultLoading: false, showErrorMsg: false));
      if (!mounted) return;
      setState(() {
        _categories = list;
        _loadingCates = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingCates = false);
    }
  }

  Future<void> _loadBanners() async {
    try {
      final list = await MyPddBannersApi().request(
          RequestParams(showDefaultLoading: false, showErrorMsg: false));
      if (mounted && list.isNotEmpty) setState(() => _banners = list);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? const Color(0xFF121212) : const Color(0xFFF5F6F9),
      body: Column(
        children: [
          // 顶部导航(活动入口进来显示独立标题,否则平台频道默认头部)
          if (_isActivityPage)
            _activityHeader()
          else
            const PlatformChannelHeader(
                logoAsset: 'assets/images/channel/logo_pdd_head.png',
                platformKey: 'pdd'),
          // 分类tab(精选 + 官方分类,横向滚动)
          Container(
            color: dark ? const Color(0xFF121212) : Colors.white,
            height: 44,
            child: _loadingCates
                ? const Center(
                    child: SizedBox(
                        width: 18,
                        height: 18,
                        child: SheepLoading()))
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Row(
                      children: [
                        _tab('精选', '0', dark),
                        for (final c in _categories) _tab(c.name, c.id, dark),
                      ],
                    ),
                  ),
          ),
          Expanded(
            child: ListView(
              children: [
                //活动独立页不显示频道轮的banner/功能图标,直接展示活动商品
                if (!_isActivityPage) ...[
                  // 万人团banner轮播(参考站 type=1 banners)
                  if (_banners.isNotEmpty) _bannerCarousel(dark),
                  // 功能图标行(参考站5宫格)
                  Container(
                    color: dark ? const Color(0xFF1D1D1D) : Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        for (final f in _funcIcons)
                          _funcItem(f.$1, f.$2, f.$3, dark),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                // 商品列表(活动页撑满整屏高度)
                SizedBox(
                  height: _isActivityPage
                      ? MediaQuery.of(context).size.height -
                          MediaQuery.of(context).padding.top -
                          48 -
                          44
                      : MediaQuery.of(context).size.height * 0.62,
                  child: _PddListView(
                    key: ValueKey('pdd-$_selectedId'),
                    catId: _selectedId,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  ///活动独立页头部:返回 + 活动标题(居中)
  Widget _activityHeader() {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      color: dark ? const Color(0xFF1D1D1D) : Colors.white,
      padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top),
      child: SizedBox(
        width: double.infinity,
        height: 48,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              left: 6,
              child: IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: Icon(Icons.arrow_back_ios_new,
                    size: 20, color: dark ? Colors.white70 : const Color(0xFF222222)),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            Text(widget.activityTitle ?? '活动',
                style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: dark ? Colors.white : const Color(0xFF222222))),
          ],
        ),
      ),
    );
  }

  ///万人团banner:参考站横幅轮播图,点击进入对应的活动独立页(佣金绑自己PID)
  Widget _bannerCarousel(bool dark) {
    final count = _banners.length;
    return Column(
      children: [
        //PageView会吞掉内部tap手势,用外层Listener监听指针抬起(未滑动才算点击)
        Listener(
          onPointerDown: (e) {
            _bannerDownX = e.position.dx;
            _bannerMouseDragged = false;
          },
          onPointerMove: (e) {
            // Web端鼠标拖拽翻页(触摸由PageView原生处理,这里只处理鼠标)
            if (e.kind.name == 'mouse' &&
                e.buttons != 0 &&
                !_bannerMouseDragged) {
              final dx = e.position.dx - _bannerDownX;
              if (dx.abs() > 40) {
                _bannerMouseDragged = true;
                final next = (_bannerIndex + (dx < 0 ? 1 : -1) + count) % count;
                _bannerController.animateToPage(next,
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.ease);
              }
            }
          },
          onPointerUp: (e) {
            if (!_bannerMouseDragged &&
                (e.position.dx - _bannerDownX).abs() < 10) {
              final b = _banners[_bannerIndex % count];
              // eliteId=xxx 或纯数字link(如16)都作为activity_tags筛选
              final m = RegExp(r'eliteId=(\d+)').firstMatch(b.link);
              final tag = m?.group(1) ??
                  (RegExp(r'^\d+$').hasMatch(b.link.trim())
                      ? b.link.trim()
                      : '');
              if (tag.isNotEmpty) {
                //与参考站一致:点击banner进入独立活动页(原URL跳网页,这里跳APP原生页,佣金绑自己PID)
                Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => PddPage(
                    activityTitle: b.title.isNotEmpty ? b.title : '拼多多活动',
                    initialTag: 'tag:$tag',
                  ),
                ));
              }
            }
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: double.infinity,
              height: 180,
              child: PageView.builder(
                controller: _bannerController,
                itemCount: count,
                onPageChanged: (i) => setState(() => _bannerIndex = i),
                itemBuilder: (ctx, i) => Image.asset(
                  _banners[i].localAsset,
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: 180,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < count; i++)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _bannerController.animateToPage(
                  i,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.ease,
                ),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 3),
                  width: (i == _bannerIndex % count ? 14 : 6) + 6,
                  height: 18,
                  child: Container(
                    decoration: BoxDecoration(
                      color: i == _bannerIndex % count
                          ? _theme
                          : Colors.grey.shade400,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
      ],
    );
  }

  ///功能图标:点击后按分类名匹配切换(简化),视觉与参考站一致
  Widget _funcItem(String asset, String label, String tag, bool dark) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        //功能图标=活动筛选,走 getChoiceness(activity_tags),前缀 tag: 区分于分类tab
        setState(() => _selectedId = 'tag:$tag');
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(asset, width: 46, height: 46, fit: BoxFit.contain),
          const SizedBox(height: 6),
          Text(label,
              style: TextStyle(
                  fontSize: 12,
                  color: dark ? const Color(0xFFCCCCCC) : const Color(0xFF333333))),
        ],
      ),
    );
  }

  Widget _tab(String name, String id, bool dark) {
    final active = id == _selectedId;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _selectedId = id),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13),
        alignment: Alignment.center,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(name,
                style: TextStyle(
                  fontSize: 15,
                  color: active
                      ? _theme
                      : dark
                          ? const Color(0xFFCCCCCC)
                          : const Color(0xFF333333),
                  fontWeight: active ? FontWeight.bold : FontWeight.w500,
                )),
            const SizedBox(height: 3),
            Container(
              width: 20,
              height: 3,
              decoration: BoxDecoration(
                color: active ? _theme : Colors.transparent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 单个分类的商品列表(min_id游标分页)
class _PddListView extends StatefulWidget {
  final String catId;

  const _PddListView({super.key, required this.catId});

  @override
  State<_PddListView> createState() => _PddListViewState();
}

class _PddListViewState extends State<_PddListView> {
  late final _repository = _PddRepository(widget.catId);

  @override
  Widget build(BuildContext context) {
    return AppRefresh(
      onRefresh: () async {
        await _repository.refresh(true);
      },
      child: LoadingMoreCustomScrollView(
        slivers: [
          LoadingMoreSliverList(SliverListConfig<PddItem>(
              itemBuilder: (ctx, item, index) => PddItemCard(item),
              sourceList: _repository,
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 16),
              indicatorBuilder: (context, status) =>
                  CustomLoadingMoreWidgetWithSliver(context, status,
                      retry: () {
                _repository.refresh(true);
              }))),
        ],
      ),
    );
  }
}

class _PddRepository extends LoadingMoreBase<PddItem> {
  final String catId;

  _PddRepository(this.catId);

  int _minId = 1;
  bool _hasMore = true;

  @override
  Future<bool> refresh([bool notifyStateChanged = false]) {
    _minId = 1;
    _hasMore = true;
    return super.refresh(notifyStateChanged);
  }

  @override
  Future<bool> loadData([bool isLoadMoreAction = false]) async {
    if (_minId == 1) clear();
    try {
      final isActivity = catId.startsWith('tag:');
      final params = isActivity
          ? {
              'activity_tags': catId.substring(4),
              'page': '$_minId', //活动模式用page分页(_minId复用为页码)
            }
          : {'cat_id': catId, 'min_id': '$_minId'};
      final result = await MyPddItemsApi()
          .request(RequestParams(showDefaultLoading: false, data: params));
      if (result.list.isNotEmpty) {
        addAll(result.list);
        _minId = isActivity
            ? _minId + 1
            : (result.nextMinId > 0 ? result.nextMinId : _minId + 1);
        //活动模式每页20条;分类模式每页10条左右,游标相同/无更多时停止
        _hasMore = isActivity
            ? result.list.length >= 20
            : (result.list.length >= 10 && result.nextMinId > 0);
        return true;
      }
      _hasMore = false;
      return true;
    } catch (_) {
      _hasMore = false;
      return isLoadMoreAction;
    }
  }

  @override
  bool get hasMore => _hasMore;
}

/// 拼多多商品卡:参考站横排样式(左图 + 右侧标题/抢购价/已售)
class PddItemCard extends StatelessWidget {
  final PddItem item;

  const PddItemCard(this.item);

  String _fmtPrice(String v) {
    final s = v.trim();
    return s.endsWith('.00') ? s.substring(0, s.length - 3) : s;
  }

  String get _salesText {
    final v = item.sale;
    if (v >= 10000) return '已售${(v / 10000).toStringAsFixed(1)}万件';
    if (v > 0) return '已售${v.round()}件';
    return '';
  }

  Future<void> _open() async {
    if (item.goodsId.isEmpty && item.goodsSign.isEmpty) return;
    //先服务端转链拿带自己PID的 p.pinduoduo.com 短链,再唤起App,
    //未装App时浏览器打开短链仍会引导唤起(佣金绑定自己PID)
    await PlatformAppLauncher.open(
      'pdd',
      item.goodsId,
      realLink: item.realLink,
      convertKey: item.goodsSign,
      linkResolver: convertCrossPlatformLink,
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: _open,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF1D1D1D) : Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: ExtendedImage.network(
                item.pic,
                width: 104,
                height: 104,
                fit: BoxFit.cover,
                cache: true,
                loadStateChanged: (state) {
                  if (state.extendedImageLoadState == LoadState.failed) {
                    return Container(
                        width: 104,
                        height: 104,
                        color: const Color(0xFFF0F0F0),
                        alignment: Alignment.center,
                        child:
                            const Icon(Icons.image, size: 30, color: Colors.grey));
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: 104,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    //拼多多小标 + 标题
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE02E24),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: const Text('拼',
                              style: TextStyle(
                                  color: Colors.white, fontSize: 11)),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            item.shortTitle.isNotEmpty
                                ? item.shortTitle
                                : item.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 14,
                                height: 1.25,
                                color: dark
                                    ? Colors.white
                                    : const Color(0xFF222222)),
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Text.rich(TextSpan(children: [
                            const TextSpan(
                                text: '抢购价 ',
                                style: TextStyle(
                                    color: Color(0xFFE02E24), fontSize: 11)),
                            TextSpan(
                              text: '¥${_fmtPrice(item.endPrice)}',
                              style: const TextStyle(
                                  color: Color(0xFFE02E24),
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold),
                            ),
                            if (_salesText.isNotEmpty)
                              TextSpan(
                                  text: '  $_salesText',
                                  style: TextStyle(
                                      color: Colors.grey.shade500,
                                      fontSize: 11)),
                          ])),
                        ),
                        GestureDetector(
                          onTap: _open,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 7),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(colors: [
                                Color(0xFFFF6A4D),
                                Color(0xFFE02E24),
                              ]),
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: const Text('去拼团',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold)),
                          ),
                        ),
                      ],
                    ),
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
