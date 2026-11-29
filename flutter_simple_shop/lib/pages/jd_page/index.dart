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

/// 京东频道(参考站 hdkcmsc88 inside-page/home/index?pt=2 的APP原生版):
/// 数据源 dd_server /api/hdk/jd-category + /api/hdk/jd-items
/// (抓包逆向自 cmspro duohaodan/index/category?type=2 + duohaodan/jd/getChoiceness),
/// 不走任何网页。顶部分类tab + 功能图标行 + 商品列表,与参考站一致。
/// 商品点击走 /api/hdk/convert 传 url=item.jd.com/{skuid}.html + itemid=纯skuid,
/// 服务端 get_jditems_link 转成绑定自己京东PID的短链再唤起京东App。
class JdPage extends StatefulWidget {
  const JdPage({super.key});

  @override
  State<JdPage> createState() => _JdPageState();
}

class _JdPageState extends State<JdPage> {
  ///京东品牌红
  static const _theme = Color(0xFFE1251B);

  List<JdCategory> _categories = [];
  ///分类 tab 的 value 是京东联盟类目 ID,但上游 getChoiceness 的 elite_id 是活动 ID,
  ///两者不是一回事(直接拿来请求会空数据/串类目)。这里改成按类目关键词走京东搜索。
  String _selectedId = '10';
  String _selectedKeyword = '精选';
  bool _loadingCates = true;

  ///类目 ID -> 搜索关键词(关键词经实测均能稳定返回京东商品)
  static const _categoryKeywords = <String, String>{
    '10': '家居',
    '11': '零食',
    '8': '儿童',
    '1': '连衣裙',
    '2': '男装',
    '6': '运动鞋',
    '16': '文具',
    '3': '文胸',
    '5': '手表',
    '12': '数码',
    '13': '家电',
    '7': '箱包',
    '9': '母婴',
    '15': '车载',
    '4': '美妆',
    '17': '宠物',
    '14': '百货',
  };

  String _keywordFor(String id, [String? name]) =>
      _categoryKeywords[id] ?? (name != null && name.isNotEmpty ? name : '家居');

  ///参考站京东功能图标行(本地打包,避免依赖外部CDN)
  ///第3项是搜索关键词(原 elite_id 是活动 ID,会串类目/空数据)
  static const _funcIcons = [
    ('assets/images/channel/nav-jd-1.png', '9.9包邮', '包邮'),
    ('assets/images/channel/nav-jd-2.png', '京东自营', '京东自营'),
    ('assets/images/channel/nav-jd-3.png', '京东配送', '京东配送'),
    ('assets/images/channel/nav-jd-4.png', '京东秒杀', '秒杀'),
    ('assets/images/channel/nav-jd-5.png', '京喜好物', '京喜'),
  ];

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    try {
      final list = await MyJdCategoryApi()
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

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? const Color(0xFF121212) : const Color(0xFFF5F6F9),
      body: Column(
        children: [
          // 顶部导航(参考站原生头部:返回+京东logo+搜索框)
          const PlatformChannelHeader(
              logoAsset: 'assets/images/channel/logo_jd_head.png',
              platformKey: 'jd'),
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
                        _tab('精选', '10', '精选', dark),
                        // 分类接口里 value=10(居家)与上面的「精选」同数据源,排除避免重复高亮
                        for (final c in _categories)
                          if (c.id != '10')
                            _tab(c.name, c.id, _keywordFor(c.id, c.name), dark),
                      ],
                    ),
                  ),
          ),
          // 功能图标行(参考站5宫格)
          Container(
            color: dark ? const Color(0xFF1D1D1D) : Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                for (final f in _funcIcons) _funcItem(f.$1, f.$2, f.$3, dark),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _JdListView(
              key: ValueKey('jd-$_selectedKeyword'),
              keyword: _selectedKeyword,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tab(String name, String id, String keyword, bool dark) {
    final active = id == _selectedId;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() {
        _selectedId = id;
        _selectedKeyword = keyword;
      }),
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

  ///功能图标:点击后按对应关键词切换商品列表,视觉与参考站一致
  Widget _funcItem(String asset, String label, String keyword, bool dark) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        //功能图标=关键词筛选(原 elite_id 是活动 ID,会串类目/空数据)
        setState(() {
          _selectedId = '';
          _selectedKeyword = keyword;
        });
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
}

///京东商品列表(类目关键词 + 京东搜索,page分页)
class _JdListView extends StatefulWidget {
  final String keyword;

  const _JdListView({super.key, required this.keyword});

  @override
  State<_JdListView> createState() => _JdListViewState();
}

class _JdListViewState extends State<_JdListView> {
  late final _repository = _JdRepository(widget.keyword);

  @override
  Widget build(BuildContext context) {
    return AppRefresh(
      onRefresh: () async {
        await _repository.refresh(true);
      },
      child: LoadingMoreCustomScrollView(
        slivers: [
          LoadingMoreSliverList(SliverListConfig<JdItem>(
              itemBuilder: (ctx, item, index) => JdItemCard(item),
              sourceList: _repository,
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 16),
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

class _JdRepository extends LoadingMoreBase<JdItem> {
  final String keyword;
  int _page = 1;
  bool _hasMore = true;

  _JdRepository(this.keyword);

  @override
  Future<bool> refresh([bool notifyStateChanged = false]) {
    _page = 1;
    _hasMore = true;
    return super.refresh(notifyStateChanged);
  }

  static JdItem _toJdItem(AiProductCard c) => JdItem(
        skuId: c.goodsId,
        title: c.title,
        shortTitle: c.title,
        pic: c.image,
        price: (c.originalPrice > 0 ? c.originalPrice : c.price)
            .toStringAsFixed(2),
        endPrice: c.price.toStringAsFixed(2),
        sale: c.monthSales,
        shopName: c.shopName,
        couponUrl: '',
        couponMoney: c.couponPrice,
        quota: 0,
      );

  @override
  Future<bool> loadData([bool isLoadMoreAction = false]) async {
    if (_page == 1) clear();
    try {
      final isPackage = keyword == '包邮';
      final result = await AggregateSearchPageApi.search(
        keyword,
        page: _page,
        pageSize: 20,
        platforms: const {'jd'},
        // 9.9包邮入口必须限制到手价,否则标题里带"9.9元"的高价手机也会命中
        maxPrice: isPackage ? 9.9 : null,
      );
      final list = result.list
          .where((c) => c.goodsId.isNotEmpty)
          .where((c) => !isPackage || c.price <= 9.9)
          .map(_toJdItem)
          .toList();
      if (list.isNotEmpty) {
        addAll(list);
        _page++;
        _hasMore = result.hasMore;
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

///京东商品卡:参考站样式(左图 + 右侧红色京豆标/标题/抢购价/已售+店铺)
class JdItemCard extends StatelessWidget {
  final JdItem item;

  const JdItemCard(this.item);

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
    if (item.skuId.isEmpty) return;
    //url里的域名让服务端识别为京东;itemid传纯加密skuId作get_jditems_link的material_id,
    //转出绑定自己京东PID的短链,再唤起京东App(佣金归自己)
    await PlatformAppLauncher.open(
      'jd',
      item.skuId,
      realLink: item.jdLink,
      convertKey: item.skuId,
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
                width: 100,
                height: 100,
                fit: BoxFit.cover,
                cache: true,
                loadStateChanged: (state) {
                  if (state.extendedImageLoadState == LoadState.failed) {
                    return Container(
                        width: 100,
                        height: 100,
                        color: const Color(0xFFF0F0F0),
                        alignment: Alignment.center,
                        child: const Icon(Icons.image,
                            size: 30, color: Colors.grey));
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: 100,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 3, vertical: 1),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE1251B),
                            borderRadius: BorderRadius.circular(2),
                          ),
                          child: const Text('京',
                              style: TextStyle(
                                  color: Colors.white, fontSize: 10)),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            item.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 13,
                                height: 1.3,
                                color: dark
                                    ? Colors.white
                                    : const Color(0xFF222222)),
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Text.rich(TextSpan(children: [
                      const TextSpan(
                          text: '抢购价 ',
                          style: TextStyle(
                              color: Color(0xFFE1251B), fontSize: 11)),
                      TextSpan(
                        text: '¥${_fmtPrice(item.endPrice)}',
                        style: const TextStyle(
                            color: Color(0xFFE1251B),
                            fontSize: 19,
                            fontWeight: FontWeight.bold),
                      ),
                    ])),
                    const SizedBox(height: 3),
                    Text(
                      [
                        if (_salesText.isNotEmpty) _salesText,
                        if (item.shopName.isNotEmpty) '店铺: ${item.shopName}',
                      ].join('  |  '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: Colors.grey.shade500, fontSize: 11),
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
