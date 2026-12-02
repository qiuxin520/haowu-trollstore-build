part of '../index.dart';

///小编推荐 → 好单库CMS"发现"页(1:1还原参考站样式):
///[2026-11-15 恢复] 回滚为接入前的版本,仅保留 11-15 统一的 AppRefresh 下拉刷新。
///白底顶栏两个tab(精选单品/好货专场,选中红字+红短横线) + 浅粉背景
///+ 白卡片(圆形头像+昵称+发布时间 / 立即抢购渐变按钮 / 种草文案
//// 三列九宫格图 / 内嵌商品条:缩略图+标题+券后红价+划线原价+券标签)
///数据来自服务端 /api/hdk/find(好单库CMS discover/choicenessItemList)

///精选商品列表数据源(min_id 游标翻页,按 itemid 去重)
///冷启动先显示本地缓存(秒开),再后台拉新数据;后端也有3分钟缓存兜底。
class HdkFindResponse extends MyLoadingModel<HdkFindItem> {
  int itemType; //0=精选单品 1=好货专场
  int _minId = 1;
  bool _hasMore = true;
  final _seen = <String>{};
  bool _cacheLoaded = false;

  HdkFindResponse({this.itemType = 0});

  static const _cacheKey = 'hdk_find_cache_v1';

  ///读本地缓存即时填充,避免冷启动转小羊
  Future<void> loadCache() async {
    if (_cacheLoaded) return;
    _cacheLoaded = true;
    try {
      final sp = await SharedPreferences.getInstance();
      final raw = sp.getString('$_cacheKey-$itemType');
      if (raw == null || raw.isEmpty) return;
      final list = (await decodeJsonSmart(raw) as List)
          .map((e) => HdkFindItem.fromJson(e as Map<String, dynamic>))
          .where((e) => e.showText.isNotEmpty || e.images.isNotEmpty)
          .toList();
      if (list.isEmpty) return;
      for (final e in list) {
        _seen.add(e.uniqueKey);
      }
      addAll(list);
      notifyListeners();
    } catch (e) {
      Logger().e(e);
    }
  }

  Future<void> _saveCache(List<HdkFindItem> items) async {
    if (items.isEmpty) return;
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(
          '$_cacheKey-$itemType', jsonEncode(items.map((e) => e.toJson()).toList()));
    } catch (e) {
      Logger().e(e);
    }
  }

  @override
  Future<bool> loadData([bool isLoadMoreAction = false]) async {
    final isFirstPage = !isLoadMoreAction && _minId == 1;
    // 首页首次加载:先灌本地缓存(同步等待,列表立即有内容)
    if (isFirstPage) await loadCache();
    try {
      final page = await MyNewApiByHdkFind()
          .request(R(showDefaultLoading: false, data: {
        'item_type': '$itemType',
        'min_id': '$_minId',
      }));
      _minId = page.nextMinId;
      final fresh = page.items.where((e) => _seen.add(e.uniqueKey)).toList();
      if (isFirstPage && page.items.isNotEmpty) {
        // 首屏新数据:清空旧缓存项再写入,保证刷新后不混杂
        clear();
        _seen.clear();
        for (final e in page.items) {
          _seen.add(e.uniqueKey);
        }
        addAll(page.items.where((e) => e.showText.isNotEmpty || e.images.isNotEmpty));
        _saveCache(page.items);
      } else {
        addAll(fresh);
      }
      _hasMore = page.items.isNotEmpty;
      return true;
    } catch (e) {
      Logger().e(e);
      return false;
    }
  }

  ///切换tab(精选单品/好货专场):重置游标与列表
  Future<void> switchType(int type) async {
    if (itemType == type) return;
    itemType = type;
    _minId = 1;
    _hasMore = true;
    _seen.clear();
    clear();
    await loadData(false);
    notifyListeners();
  }

  @override
  Future<bool> refresh([bool notifyStateChanged = false]) async {
    _minId = 1;
    _hasMore = true;
    _seen.clear();
    return super.refresh(notifyStateChanged);
  }

  @override
  bool get hasMore => _hasMore;
}

class HdkFindIndex extends StatefulWidget {
  const HdkFindIndex({super.key});

  @override
  State<HdkFindIndex> createState() => _HdkFindIndexState();
}

class _HdkFindIndexState extends State<HdkFindIndex> {
  final _findResponse = HdkFindResponse(); //精选单品数据源
  final _subjectResponse = HdkSubjectResponse(); //好货专场数据源
  int _tab = 0; //0=精选单品 1=好货专场

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF121212) : const Color(0xFFFFF0F1),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            //顶栏:精选单品 / 好货专场(选中红字+红短横线)
            _FindTopTabs(
              active: _tab,
              onTap: (t) => setState(() => _tab = t),
            ),
            Expanded(
              child: _tab == 0
                  ? AppRefresh(
                      onRefresh: () => _findResponse.refresh(true),
                      child: MyLoadingMoreCustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          MyLoadingMoreSliverList(
                            MySliverListConfig<HdkFindItem>(
                              padding: const EdgeInsets.fromLTRB(12, 10, 12, 20),
                              itemBuilder: (context, item, index) =>
                                  _FindGoodsCard(item),
                              sourceList: _findResponse,
                              indicatorBuilder:
                                  CustomLoadingMoreWidgetWithSliver.new,
                            ),
                          ),
                        ],
                      ),
                    )
                  : AppRefresh(
                      onRefresh: () => _subjectResponse.refresh(true),
                      child: MyLoadingMoreCustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          MyLoadingMoreSliverList(
                            MySliverListConfig<HdkSubject>(
                              padding: const EdgeInsets.fromLTRB(12, 10, 12, 20),
                              itemBuilder: (context, item, index) =>
                                  _SubjectCard(item),
                              sourceList: _subjectResponse,
                              indicatorBuilder:
                                  CustomLoadingMoreWidgetWithSliver.new,
                            ),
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

  @override
  void dispose() {
    super.dispose();
    _findResponse.dispose();
    _subjectResponse.dispose();
  }
}

///好货专场列表数据源(好单库CMS subjectHot,min_id 游标翻页)
///冷启动先显示本地缓存(秒开),再后台拉新数据。
class HdkSubjectResponse extends MyLoadingModel<HdkSubject> {
  int _minId = 1;
  bool _hasMore = true;
  final _seen = <String>{};
  bool _cacheLoaded = false;

  static const _cacheKey = 'hdk_subject_cache_v1';

  Future<void> loadCache() async {
    if (_cacheLoaded) return;
    _cacheLoaded = true;
    try {
      final sp = await SharedPreferences.getInstance();
      final raw = sp.getString(_cacheKey);
      if (raw == null || raw.isEmpty) return;
      final list = (await decodeJsonSmart(raw) as List)
          .map((e) => HdkSubject.fromJson(e as Map<String, dynamic>))
          .where((e) => e.goods.isNotEmpty || e.showText.isNotEmpty)
          .toList();
      if (list.isEmpty) return;
      for (final e in list) {
        _seen.add(e.uniqueKey);
      }
      addAll(list);
      notifyListeners();
    } catch (e) {
      Logger().e(e);
    }
  }

  Future<void> _saveCache(List<HdkSubject> items) async {
    if (items.isEmpty) return;
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(_cacheKey, jsonEncode(items.map((e) => e.toJson()).toList()));
    } catch (e) {
      Logger().e(e);
    }
  }

  @override
  Future<bool> loadData([bool isLoadMoreAction = false]) async {
    final isFirstPage = !isLoadMoreAction && _minId == 1;
    if (isFirstPage) await loadCache();
    try {
      final page = await MyNewApiByHdkSubject()
          .request(R(showDefaultLoading: false, data: {
        'min_id': '$_minId',
      }));
      _minId = page.nextMinId;
      final fresh =
          page.subjects.where((e) => _seen.add(e.uniqueKey)).toList();
      if (isFirstPage && page.subjects.isNotEmpty) {
        clear();
        _seen.clear();
        for (final e in page.subjects) {
          _seen.add(e.uniqueKey);
        }
        addAll(page.subjects.where((e) => e.goods.isNotEmpty || e.showText.isNotEmpty));
        _saveCache(page.subjects);
      } else {
        addAll(fresh);
      }
      _hasMore = page.subjects.isNotEmpty;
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

  @override
  bool get hasMore => _hasMore;
}

///顶栏两个tab(选中红字+红圆角短横线,未选中黑字)
class _FindTopTabs extends StatelessWidget {
  final int active; //当前选中 0=精选单品 1=好货专场
  final ValueChanged<int> onTap;

  const _FindTopTabs({required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: context.cardColor,
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          for (final (type, name) in [(0, '精选单品'), (1, '好货专场')])
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap(type),
                child: Column(
                  children: [
                    const SizedBox(height: 6),
                    Text(name,
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: active == type
                                ? const Color(0xFFE22B33)
                                : (context.isDarkModel
                                    ? Colors.white70
                                    : const Color(0xFF333333)))),
                    const SizedBox(height: 6),
                    //选中项红色短横线
                    Container(
                      width: 28,
                      height: 3,
                      decoration: BoxDecoration(
                        color: active == type
                            ? const Color(0xFFE22B33)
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
    );
  }
}

///精选商品卡片(参考站样式)
class _FindGoodsCard extends ConsumerWidget {
  final HdkFindItem item;

  const _FindGoodsCard(this.item);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          //第一行:头像+昵称+发布时间 / 立即抢购按钮
          Row(
            children: [
              //发布者头像(橙色圆+"荐")
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: Color(0xFFFF9A3C),
                  shape: BoxShape.circle,
                ),
                child: const Text('荐',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('羊毛精选',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: context.isDarkModel
                                ? Colors.white
                                : const Color(0xFF222222))),
                    if (item.timeText.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(item.timeText,
                          style: const TextStyle(
                              fontSize: 12, color: Color(0xFF999999))),
                    ],
                  ],
                ),
              ),
              //立即抢购(红橙渐变胶囊)
              GestureDetector(
                onTap: () => hdkOpenUrl(context, ref, item.jumpUrl,
                  itemId: item.itemid, title: '商品详情'),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [
                      Color(0xFFFF6A3C),
                      Color(0xFFFC3650),
                    ]),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Text('立即抢购',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w500)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          //种草文案
          if (item.showText.isNotEmpty)
            SelectableText(
              item.showText,
              style: TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: context.isDarkModel
                      ? Colors.white70
                      : const Color(0xFF333333)),
            ),
          //九宫格图(3列)
          if (item.images.isNotEmpty) ...[
            const SizedBox(height: 10),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
                childAspectRatio: 1,
              ),
              itemCount: item.images.length.clamp(1, 9),
              itemBuilder: (context, index) => ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SimpleImage(
                  url: item.images[index],
                  radius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          //内嵌商品条:缩略图+标题+券后价+划线原价+券标签
          GestureDetector(
            onTap: () => hdkOpenUrl(context, ref, item.jumpUrl,
                  itemId: item.itemid, title: '商品详情'),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: context.isDarkModel
                    ? const Color(0xFF2E2E2E)
                    : const Color(0xFFF8F8F8),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  if (item.images.isNotEmpty)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: SizedBox(
                        width: 64,
                        height: 64,
                        child: SimpleImage(
                          url: item.images.first,
                          radius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        //商品标题(单行截断)
                        Text(item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: context.isDarkModel
                                    ? Colors.white
                                    : const Color(0xFF333333))),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Text('券后 ',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF999999))),
                            Text('¥${_fmtPrice(item.endPrice)}',
                                style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFFFC3650))),
                            if (item.price > item.endPrice) ...[
                              const SizedBox(width: 6),
                              Text('¥${_fmtPrice(item.price)}',
                                  style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFFBBBBBB),
                                      decoration:
                                          TextDecoration.lineThrough)),
                            ],
                            if (item.coupon > 0) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 5, vertical: 1),
                                decoration: BoxDecoration(
                                  color: context.isDarkModel
                                      ? const Color(0xFF4A2326)
                                      : const Color(0xFFFFE9E9),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                                child: Text('${_fmtPrice(item.coupon)}元券',
                                    style: TextStyle(
                                        fontSize: 10,
                                        color: context.isDarkModel
                                            ? const Color(0xFFFC6B7A)
                                            : const Color(0xFFFC3650))),
                              ),
                            ],
                            const Spacer(),
                            const Icon(Icons.chevron_right,
                                size: 18, color: Color(0xFFBBBBBB)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  ///价格格式化:去掉多余小数位
  String _fmtPrice(num v) {
    if (v == v.roundToDouble()) return v.toInt().toString();
    return v.toStringAsFixed(1);
  }
}

///打开商品链接:先服务端转链(hdk来源→好单库淘联转链;dtk来源→大淘客转链),失败回退原链接
///手机端内嵌 Webview;Web 预览端浏览器新标签页
///移动端优先唤起手机里的淘宝App(淘宝系链接替换 https→taobao:// scheme),
///失败回退外部浏览器打开(联盟H5页会引导唤起淘宝/京东App),再回退应用内WebView;
///Web 端浏览器新标签页
Future<void> hdkOpenUrl(
  BuildContext context,
  WidgetRef ref,
  String url, {
  String? itemId,
  String source = 'hdk', //数据来源:hdk=好单库(走好单库转链),dtk=大淘客(走大淘客转链)
  String title = '商品详情',
}) async {
  final u = url.trim();
  final iid = itemId?.trim() ?? '';
  var finalUrl = u;
  var itemUrl = ''; //淘宝客s.click短链(唤起淘宝App效果好)
  var tkl = ''; //淘口令
  if (u.isEmpty && iid.isEmpty) {
    SmartDialog.showToast('商品已失效');
    return;
  }
  //京东线报:好单库给的是它官方账号绑定的 u.jd.com / 3.cn 短链,佣金归好单库。
  //先用自己 jdPid 走服务端 convert 重转(itemid=短链,后端 get_jditems_link 绑自己PID),
  //拿到的新短链佣金归自己;转链失败才退回原短链,再唤起京东App/WebView。
  if (u.isNotEmpty && PlatformAppLauncher.isJdLink(u)) {
    var jdUrl = u;
    try {
      final relationId = ref.read(userRiverpod).user?.relationId ?? '';
      final converted = await MyNewApiByHdkConvert().request(
        R(showDefaultLoading: false, data: {
          'url': u,
          'itemid': u, //后端把它作为 material_id 传给 get_jditems_link
          if (relationId.isNotEmpty) 'relationId': relationId,
          'source': 'hdk',
        }),
      );
      final cUrl = converted.url.trim();
      if (cUrl.isNotEmpty && converted.via != 'original') jdUrl = cUrl;
    } catch (_) {
      //重转失败:沿用原短链,不影响打开
    }
    if (await PlatformAppLauncher.openJdShortLink(jdUrl)) {
      SmartDialog.showToast('已为你唤起京东App');
      return;
    }
    if (!context.mounted) return;
    context.push(
        '/webview?url=${Uri.encodeQueryComponent(jdUrl)}&title=${Uri.encodeQueryComponent(title)}');
    return;
  }
  try {
    final relationId = ref.read(userRiverpod).user?.relationId ?? '';
    final converted = await MyNewApiByHdkConvert().request(
      R(showDefaultLoading: false, data: {
        if (u.isNotEmpty) 'url': u,
        if (iid.isNotEmpty) 'itemid': iid,
        if (relationId.isNotEmpty) 'relationId': relationId,
        //按数据来源选择转链平台,服务端严格分发,互不回退
        'source': source,
      }),
    );
    if (converted.url.isNotEmpty) {
      finalUrl = converted.url;
    } else if (converted.itemUrl.isNotEmpty) {
      //转链只返回淘宝客推广短链(无券链接)时也要用它,
      //否则 Web 端会打开原始未绑定PID的链接 / 移动端误判为"暂无链接"
      finalUrl = converted.itemUrl;
    }
    itemUrl = converted.itemUrl;
    tkl = converted.tkl;
    //不再做"商品是否失效"检测:淘宝活动页/领券会场(pages.tmall.com/wow/a/act/...)
    //本来就无法转成商品推广链,后端返回 via=original + 原链接,但它是有效链接,
    //必须照常打开。converted.url 为空时 finalUrl 仍是原始 u,下面会正常打开。
  } catch (_) {
    //转链接口异常也不判定失效:线报自带原始链接时照常打开(finalUrl 初始就是 u),
    //只有既无原始链接也无转链结果时才在下方提示。
  }
  if (finalUrl.isEmpty && itemUrl.isEmpty) {
    //转链结果里只有淘口令:复制口令并唤起淘宝App(淘宝会自动识别剪贴板弹窗)
    if (tkl.isNotEmpty && !kIsWeb) {
      await Clipboard.setData(ClipboardData(text: tkl));
      if (await TaobaoLauncher.openHome()) {
        SmartDialog.showToast('淘口令已复制,已为你唤起淘宝App');
        return;
      }
    }
    SmartDialog.showToast('商品已失效');
    return;
  }
  if (kIsWeb) {
    await TaobaoLauncher.open(finalUrl);
    return;
  }
  //京东线报/商品:转链结果已是 u.jd.com 短链(后端修好后落地真实商品页),
  //优先唤起京东App;失败再退回应用内WebView打开真实商品页,绝不用淘宝方式打开。
  if (PlatformAppLauncher.isJdLink(finalUrl)) {
    if (await PlatformAppLauncher.openJdShortLink(finalUrl)) {
      SmartDialog.showToast('已为你唤起京东App');
      return;
    }
    if (!context.mounted) return;
    context.push(
        '/webview?url=${Uri.encodeQueryComponent(finalUrl)}&title=${Uri.encodeQueryComponent(title)}');
    return;
  }
  //移动端:转链返回的 url 是「券+商品二合一链接」(uland.taobao.com/coupon/edetail),
  //在淘宝App内打开会自动领券并直接进商品页;itemUrl 只是无券的 s.click 商品短链。
  //以前把 itemUrl 排在首位,用户进商品页后还得手动点「立即领取」,这里改成券链接优先。
  final isCouponLink = finalUrl.contains('uland.taobao.com/coupon/') ||
      finalUrl.contains('coupon/edetail') ||
      finalUrl.contains('/quan/detail');
  final candidates = <String>[
    if (finalUrl.isNotEmpty) finalUrl,
    if (itemUrl.isNotEmpty && itemUrl != finalUrl) itemUrl,
  ];
  //全站统一入口:每个候选都走 原生显式包名唤端(直接打开淘宝App)
  // → taobao:// scheme → https 外部打开,逐级回退,
  // 不会出现在应用内打开网页、点了没反应的情况。
  for (final link in candidates) {
    if (await TaobaoLauncher.open(link)) {
      SmartDialog.showToast(
          isCouponLink ? '已为你自动领券' : '已唤起淘宝App');
      return;
    }
  }
  //最后兜底:只有 SDK / 显式包名 / scheme / https 四级全失败(典型是未装淘宝)
  //才会落到应用内 WebView。明确提示,避免用户以为「本来就该在APP里打开」。
  if (!context.mounted) return;
  SmartDialog.showToast('未能唤起淘宝App,已在应用内打开');
  context.push(
      '/webview?url=${Uri.encodeQueryComponent(finalUrl)}&title=${Uri.encodeQueryComponent(title)}');
}

///好货专场卡片(参考站 channel=1 样式):
///logo圆头像+发布者名+发布时间 → 文案 → 3列商品图(图底部压红色价格标签)
class _SubjectCard extends StatelessWidget {
  final HdkSubject subject;

  const _SubjectCard(this.subject);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          //第一行:logo头像 + 发布者名 + 发布时间
          Row(
            children: [
              //发布者logo(圆形图,加载失败回退橙色圆+"荐")
              SizedBox(
                width: 40,
                height: 40,
                child: SimpleImage(
                  url: subject.avatar,
                  radius: BorderRadius.circular(20),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(subject.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: context.isDarkModel
                                ? Colors.white
                                : const Color(0xFF222222))),
                    if (subject.timeText.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(subject.timeText,
                          style: const TextStyle(
                              fontSize: 12, color: Color(0xFF999999))),
                    ],
                  ],
                ),
              ),
            ],
          ),
          //文案
          if (subject.showText.isNotEmpty) ...[
            const SizedBox(height: 10),
            SelectableText(
              subject.showText,
              style: TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: context.isDarkModel
                      ? Colors.white70
                      : const Color(0xFF333333)),
            ),
          ],
          //3列商品图,每张图底部压红色价格标签(参考站样式)
          if (subject.goods.isNotEmpty) ...[
            const SizedBox(height: 10),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
                childAspectRatio: 1,
              ),
              itemCount: subject.goods.length.clamp(1, 9),
              itemBuilder: (context, index) =>
                  _SubjectGoodsCell(subject.goods[index]),
            ),
          ],
        ],
      ),
    );
  }
}

///专场内单个商品格(图 + 底部红色价格标签,点击转链后打开券链)
class _SubjectGoodsCell extends ConsumerWidget {
  final HdkSubjectGoods goods;

  const _SubjectGoodsCell(this.goods);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GestureDetector(
      onTap: () => hdkOpenUrl(context, ref, goods.couponUrl,
          itemId: goods.itemid, title: '商品详情'),
      child: Stack(
        children: [
          //商品图(圆角)
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SimpleImage(
                url: goods.pic,
                radius: BorderRadius.circular(8),
              ),
            ),
          ),
          //底部红色价格标签(券后价)
          Positioned(
            left: 0,
            bottom: 0,
            right: 0,
            child: Container(
              height: 26,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [
                  Color(0xFFFF6A3C),
                  Color(0xFFFC3650),
                ]),
                //仅底部圆角,与图片底边贴合
                borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(8)),
              ),
              child: Text('¥${_fmtPrice2(goods.endPrice)}',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  ///价格格式化:去掉多余小数位
  String _fmtPrice2(num v) {
    if (v == v.roundToDouble()) return v.toInt().toString();
    return v.toStringAsFixed(1);
  }
}
