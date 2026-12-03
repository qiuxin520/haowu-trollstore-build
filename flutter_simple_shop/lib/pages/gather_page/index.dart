import '../../widgets/sheep_loading_widget.dart';
import 'package:dd_js_util/model/models.dart';
import 'package:extended_image/extended_image.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:loading_more_list_fast/loading_more_list_fast.dart';
import 'package:loading_more_list_library_fast/loading_more_list_library_fast.dart';

import '../../api/new/part.dart';
import '../../widgets/app_refresh.dart';
import '../../widgets/loading/custom_loading_more_widget.dart';
import '../index.dart' as pages;
import '../../widgets/immersive_status_bar.dart';

/// 福利清单·选品合集(参考站 gather_new 页的APP原生版,不走网站):
/// 数据源 dd_server /api/hdk/activity-category + /api/hdk/activity-items
/// (好单库 v2 开放平台,apikey 服务端注入,后台可改)。
/// 商品点击直接走 /api/hdk/convert(source=hdk)转链(自家PID+淘口令)唤起淘宝。
/// [cate] 初始分类id(如430=直播精选,来自福利清单banner)。
class GatherPage extends ConsumerStatefulWidget {
  final String title;
  final String cate;

  const GatherPage({super.key, this.title = '福利清单', this.cate = '430'});

  @override
  ConsumerState<GatherPage> createState() => _GatherPageState();
}

class _GatherPageState extends ConsumerState<GatherPage> {
  /// 主题绿(与福利清单banner素材同色系)
  static const _theme = Color(0xFF3E9E5B);

  List<GatherCategory> _categories = [];
  late String _selectedId = widget.cate;
  bool _loadingCates = true;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    try {
      final list = await MyGatherCategoryApi()
          .request(RequestParams(showDefaultLoading: false, showErrorMsg: false));
      if (!mounted) return;
      setState(() {
        _categories = list;
        //兜底:初始分类不在列表里时选第一个
        if (!list.any((c) => c.id == _selectedId) && list.isNotEmpty) {
          _selectedId = list.first.id;
        }
        _loadingCates = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingCates = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ImmersiveStatusBar(
      color: _theme,
      darkIcons: false,
      transparent: true,
      child: Scaffold(
      backgroundColor: dark ? const Color(0xFF121212) : const Color(0xFFF5F6F9),
      body: Column(
        children: [
          // 绿色渐变头(状态栏+导航)
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [_theme, Color(0xFF2F8A4C)],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
            ),
            child: Column(
              children: [
                SizedBox(height: MediaQuery.of(context).padding.top),
                SizedBox(
                  height: 44,
                  child: Stack(children: [
                    const Positioned(
                        left: 2,
                        top: 0,
                        bottom: 0,
                        child: BackButton(color: Colors.white)),
                    Center(
                      child: Text(widget.title,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.bold)),
                    ),
                    const Positioned(
                        right: 14,
                        top: 0,
                        bottom: 0,
                        child: Center(
                            child: Text('清单在手 不再剁手',
                                style: TextStyle(
                                    color: Colors.white70, fontSize: 12))),
                    ),
                  ]),
                ),
                const SizedBox(height: 6),
              ],
            ),
          ),
          // 分类tab(横向滚动)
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
                        for (final c in _categories)
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () =>
                                setState(() => _selectedId = c.id),
                            child: Container(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 13),
                              alignment: Alignment.center,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    c.name,
                                    style: TextStyle(
                                      fontSize: 15,
                                      color: c.id == _selectedId
                                          ? _theme
                                          : dark
                                              ? const Color(0xFFCCCCCC)
                                              : const Color(0xFF333333),
                                      fontWeight: c.id == _selectedId
                                          ? FontWeight.bold
                                          : FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Container(
                                    width: 20,
                                    height: 3,
                                    decoration: BoxDecoration(
                                      color: c.id == _selectedId
                                          ? _theme
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
          // 商品列表(横排大卡,分页游标min_id)
          Expanded(
            child: _GatherListView(
              key: ValueKey('gather-$_selectedId'),
              catId: _selectedId,
            ),
          ),
        ],
      ),
    ));
  }
}

/// 单个分类的商品列表
class _GatherListView extends StatefulWidget {
  final String catId;

  const _GatherListView({super.key, required this.catId});

  @override
  State<_GatherListView> createState() => _GatherListViewState();
}

class _GatherListViewState extends State<_GatherListView> {
  late final _repository = _GatherRepository(widget.catId);

  @override
  Widget build(BuildContext context) {
    return AppRefresh(
      onRefresh: () async {
        await _repository.refresh(true);
      },
      child: LoadingMoreCustomScrollView(
        slivers: [
          LoadingMoreSliverList(SliverListConfig<GatherItem>(
              itemBuilder: (ctx, item, index) => GatherItemCard(item),
              sourceList: _repository,
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 16),
              indicatorBuilder: (context, status) {
                return CustomLoadingMoreWidgetWithSliver(
                  context,
                  status,
                  retry: () {
                    _repository.refresh(true);
                  },
                );
              })),
        ],
      ),
    );
  }
}

/// 分页仓库:好单库 activity_items 用响应里的 min_id 作为下一页游标
class _GatherRepository extends LoadingMoreBase<GatherItem> {
  final String catId;

  _GatherRepository(this.catId);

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
      final result = await MyGatherItemsApi()
          .request(RequestParams(showDefaultLoading: false, data: {
        'cat_id': catId,
        'min_id': '$_minId',
      }));
      final list = result.list;
      if (list.isNotEmpty) {
        addAll(list);
        //游标推进:服务端返回下一页min_id,原样跟着走
        _minId = result.nextMinId > 0 ? result.nextMinId : _minId + 1;
        _hasMore = list.length >= 10 && result.nextMinId > 0;
        return true;
      }
      _hasMore = false;
      return true;
    } catch (e) {
      _hasMore = false;
      return isLoadMoreAction;
    }
  }

  @override
  bool get hasMore => _hasMore;
}

/// 商品横排大卡(图+标题+优惠信息+到手价+去抢购),点击直接转链跳淘宝
class GatherItemCard extends ConsumerWidget {
  final GatherItem item;

  const GatherItemCard(this.item);

  String _fmtPrice(String v) {
    final s = v.trim();
    return s.endsWith('.00') ? s.substring(0, s.length - 3) : s;
  }

  String get _salesText {
    final v = item.sale;
    if (v >= 10000) return '已售${(v / 10000).toStringAsFixed(1)}万';
    if (v > 0) return '已售${v.round()}';
    return '';
  }

  void _open(BuildContext context, WidgetRef ref) {
    //跳过详情页:好单库加密itemid走 /api/hdk/convert(source=hdk)转自家PID
    final url = item.couponUrl.isNotEmpty
        ? item.couponUrl
        : (item.activityUrl.isNotEmpty ? item.activityUrl : '');
    pages.hdkOpenUrl(context, ref, url,
        itemId: item.itemId, source: 'hdk', title: item.shortTitle);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: () => _open(context, ref),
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
            //商品图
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
            //信息区
            Expanded(
              child: SizedBox(
                height: 104,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.shortTitle.isNotEmpty ? item.shortTitle : item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 14,
                          height: 1.25,
                          color: dark ? Colors.white : const Color(0xFF222222)),
                    ),
                    const SizedBox(height: 5),
                    //优惠信息(如:详情领20元优惠券)
                    if (item.gameplay.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0x14F443AC),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(item.gameplay,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Color(0xFFF443AC), fontSize: 11)),
                      ),
                    const Spacer(),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        //到手价
                        Expanded(
                          child: Text.rich(
                            TextSpan(children: [
                              const TextSpan(
                                  text: '到手价 ',
                                  style: TextStyle(
                                      color: Color(0xFFE5333F), fontSize: 11)),
                              TextSpan(
                                  text: '¥${_fmtPrice(item.endPrice)}',
                                  style: const TextStyle(
                                      color: Color(0xFFE5333F),
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold)),
                              if (item.price.isNotEmpty && _fmtPrice(item.price) != _fmtPrice(item.endPrice))
                                TextSpan(
                                    text: '  ¥${_fmtPrice(item.price)}',
                                    style: TextStyle(
                                        color: Colors.grey.shade400,
                                        fontSize: 11,
                                        decoration: TextDecoration.lineThrough,
                                        decorationColor: Colors.grey.shade400)),
                              if (_salesText.isNotEmpty)
                                TextSpan(
                                    text: '  $_salesText',
                                    style: TextStyle(
                                        color: Colors.grey.shade500,
                                        fontSize: 11)),
                            ]),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        //去抢购按钮
                        GestureDetector(
                          onTap: () => _open(context, ref),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 7),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(colors: [
                                Color(0xFFFF6A4D),
                                Color(0xFFE5333F),
                              ]),
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: const Text('去抢购',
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
