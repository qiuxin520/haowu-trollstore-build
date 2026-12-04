part of '../../../index.dart';

///参考网站 wap 版「限时秒杀」配色(取自 app.4ef11b80.css 的 .home-row.two)
const Color _kSeckillTitle = Color(0xFF333333); // 标题 .name
const Color _kSeckillSlogan = Color(0xFFFF7301); // 商品卖点 .g-row li .time
const Color _kSeckillClock = Color(0xFFFF6101); // 倒计时 .tag div
const Color _kSeckillPrice = Color(0xFFFF2B22); // 价格 .my

/// 首页所有商品价格统一字号（用户要求：金额字体与其它模块一样大小）。
/// 秒杀 / 全网热销榜 / 大家都在领 三处共用，不再按 compact 或商品分别设值，
/// 避免同一行里出现「¥74.4 大、¥42 小」的视觉差。
const double _kHomePriceFontSize = 19;
const double _kHomePriceSymbolFontSize = 12;

///首页模块本地缓存工具(与「小编推荐」同一套 SharedPreferences 方案):
///冷启动先把上次数据灌进界面(秒开),再后台拉网络新数据覆盖。
///缓存读写失败一律静默降级,不影响主流程。
class _HomeCache<T> {
  final String key;
  final T Function(dynamic json) decode;
  final Object Function(T data) encode;

  const _HomeCache({
    required this.key,
    required this.decode,
    required this.encode,
  });

  Future<T?> read() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final raw = sp.getString(key);
      if (raw == null || raw.isEmpty) return null;
      return decode(await decodeJsonSmart(raw));
    } catch (e) {
      Logger().e(e);
      return null;
    }
  }

  Future<void> write(T data) async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(key, jsonEncode(encode(data)));
    } catch (e) {
      Logger().e(e);
    }
  }
}

///首页模块缓存键(带版本号,将来结构变更直接升级 key 避免解析旧数据崩溃)
const _kHotSaleCacheKey = 'home_hot_sale_cache_v1';
const _kFlashSaleCacheKey = 'home_flash_sale_cache_v1';
const _kChoiceGoodsCacheKey = 'home_choice_goods_cache_v1';
const _kChaoshiGoodsCacheKey = 'home_chaoshi_goods_cache_v1';

///首页模块加载失败不再弹任何 toast(用户要求静默)。
///有缓存时静默展示缓存,无缓存时页面自身已有错误态/骨架占位,不再用浮层打扰用户。
void showHomeModuleLoadErrorToast(String module, {bool usingCache = false}) {
  // 静默:不做任何提示。保留函数签名避免改动所有调用点。
}

///通用「缓存优先+后台刷新」数据流:先发缓存(有则秒开),再发网络结果。
///[cache] 缓存读写器;[fetch] 网络请求;[isEmpty] 判断数据是否为空;
///[module] 模块名,失败时弹节流 toast 告知用户(缓存兜底时提示在看缓存)。
///网络失败时若已有缓存则吞掉异常(继续展示缓存),无缓存才抛给 UI 显示错误态。
Stream<T> _cacheFirstStream<T>({
  required String module,
  required _HomeCache<T> cache,
  required Future<T> Function() fetch,
  required bool Function(T data) isEmpty,
}) async* {
  final cached = await cache.read();
  if (cached != null && !isEmpty(cached)) yield cached;
  try {
    final fresh = await fetch();
    if (isEmpty(fresh)) {
      //接口偶发返回空(整点切换/限流)时不清屏:优先回退到已有缓存,
      //避免"刚开始有商品,过段时间自己变空白"。只有无缓存才 yield 空让 UI 显示空态。
      if (cached != null && !isEmpty(cached)) yield cached;
      else yield fresh;
    } else {
      await cache.write(fresh);
      yield fresh;
    }
  } catch (e) {
    showHomeModuleLoadErrorToast(module,
        usingCache: cached != null && !isEmpty(cached));
    if (cached == null || isEmpty(cached)) rethrow;
    //已有缓存:静默保留旧数据,等下次刷新
  }
}

///首页线报公告条(对接底栏"优惠线报"同源数据:好单库v3实时线报):
///左侧红色"线报"标签+轮换真实线报文案,点击跳转底栏优惠线报页
///常驻缓存(不用 autoDispose):滚出视口不销毁,滚回来不重拉、不闪小羊;
///数据靠下拉刷新(_homeRefreshTick)和回前台刷新更新。
final _xianbaoBarItemsProvider =
    FutureProvider<List<HdkXianbaoItem>>((ref) async {
  ref.watch(_homeRefreshTick);
  //线报接口偶发限流,失败自动重试,最终仍失败则回退内置文案
  for (var attempt = 0; attempt < 3; attempt++) {
    try {
      final data = await MyNewApiByHdkXianbao()
          .request(const R(showDefaultLoading: false, data: {'min_id': '1'}));
      //用 headline 而不是 showText:前者已剥离 @@HDK_ITEM:xxx@@ 内部转链标记与链接,
      //否则把多行压成一行时会把服务端标记一起显示到首页滚动条上
      final items = data
          .where((e) => e.headline.isNotEmpty)
          .take(20)
          .toList();
      if (items.isNotEmpty) return items;
      break;
    } catch (_) {
      if (attempt < 2) {
        await Future.delayed(Duration(milliseconds: 400 * (attempt + 1)));
      }
    }
  }
  //线报拉取失败或为空时返回空列表,展示层回退到内置文案
  return const <HdkXianbaoItem>[];
});

class XianbaoBar extends StatefulWidget {
  static const fallbackMessages = <String>[
    '限时秒杀整点开启,好货低至1折,先到先得~',
    '9块9包邮专区每日更新,白菜价好物天天淘~',
    '领券再下单,隐藏优惠券最高省300元~',
    '热销榜实时更新,百万淘友都在抢的爆款~',
    '下单复制淘口令,打开淘宝APP即可领券购买~',
  ];

  const XianbaoBar({super.key});

  @override
  State<XianbaoBar> createState() => _XianbaoBarState();
}

class _XianbaoBarState extends State<XianbaoBar> {
  Timer? _timer;
  int _index = 0;
  List<String> _messages = XianbaoBar.fallbackMessages;

  @override
  void initState() {
    super.initState();
    //监听首页刷新通知(详情页返回/切tab回来时重建本模块并重新拉线报)
    kHomeRefreshNotifier.addListener(_onHomeRefresh);
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (mounted && _messages.isNotEmpty) {
        setState(() => _index = (_index + 1) % _messages.length);
      }
    });
  }

  void _onHomeRefresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    kHomeRefreshNotifier.removeListener(_onHomeRefresh);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        context.navToWidget(to: const XianbaoIndex());
      },
      child: Container(
        height: 38,
        margin: const EdgeInsets.symmetric(horizontal: 12),
        padding: const EdgeInsets.only(left: 4, right: 12),
        decoration: BoxDecoration(
            color: context.cardColor, borderRadius: BorderRadius.circular(19)),
        child: Row(
          children: [
            //线报图标:后台样式图,失败时回退红底白字标签
            Image.network(
              'https://cmsstaticv2.ffquan.cn/img/icon1.323c6360.png',
              width: 40,
              height: 24,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                    color: const Color.fromRGBO(252, 54, 74, 1.0),
                    borderRadius: BorderRadius.circular(15)),
                child: const Text('线报',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Consumer(builder: (context, ref, _) {
                //watch 刷新计数器:详情页返回/切tab回来时强制重建并重新拉取线报
                ref.watch(_homeRefreshTick);
                final items = ref.watch(_xianbaoBarItemsProvider).valueOrNull ??
                    const <HdkXianbaoItem>[];
                final messages = items.isEmpty
                    ? XianbaoBar.fallbackMessages
                    : items.map((e) => e.headline).toList();
                if (!listEquals(messages, _messages)) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) {
                      setState(() {
                        _messages = messages;
                        _index = 0;
                      });
                    }
                  });
                }
                final text =
                    _messages.isEmpty ? '' : _messages[_index % _messages.length];
                return AnimatedSwitcher(
                  duration: const Duration(milliseconds: 400),
                  transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                          position: Tween<Offset>(
                                  begin: const Offset(0, 0.5), end: Offset.zero)
                              .animate(animation),
                          child: child)),
                  child: Text(
                    text,
                    key: ValueKey(text),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.bodySmall,
                  ),
                );
              }),
            ),
            const Icon(Icons.chevron_right, size: 16, color: Colors.grey),
          ],
        ),
      ),
    );
  }
}

///秒杀数据刷新刻度:每5分钟发射一次。
///【2026-12-03 根因修复】这里绝不能用 autoDispose:常驻的 _flashSaleProvider
///在 body 里 watch 本 tick,autoDispose 的 tick 每次被订阅就 yield 新值(tick++),
///触发主 provider 重建,重建又重新订阅 tick -> 无限重建循环,主 stream 每次在
///yield/await 处被取消,数据永远发不到 UI,首页秒杀骨架屏死转(实证 238ms 重建 10 次)。
///改为常驻后:首次订阅 yield 0 触发一次重建,之后值不变不再重建,5 分钟一次正常刷新。
final _flashSaleTick = StreamProvider<int>((ref) async* {
  var tick = 0;
  while (true) {
    yield tick++;
    await Future.delayed(const Duration(minutes: 5));
  }
});

///限时秒杀(咚咚抢):场次倒计时+横向大图商品卡,数据来自大淘客整点抢购
///接口偶发限流/超时,失败自动重试一次
///常驻缓存(不用 autoDispose):滚出视口不销毁,滚回来不重拉、不闪小羊;
///数据靠 5 分钟刻度(_flashSaleTick)刷新。
final _flashSaleProvider =
    StreamProvider<MyDdqData>((ref) async* {
  //只按5分钟刻度刷新数据,不再随首页重建/详情页返回实时重拉
  ref.watch(_flashSaleTick);
  //不带场次:返回"当前场"数据;带场次:精准拉指定场(参考站 flashsale 同款参数)
  Future<MyDdqData> pull({String? roundTime}) =>
      MyNewApiByDdqGoods().request(RequestParams(
        showDefaultLoading: false,
        data: <String, dynamic>{
          'pageId': '1',
          'pageSize': '10',
          if (roundTime != null) 'roundTime': roundTime,
        },
      ));
  //上一整点场次时间,如 "2026-12-03 19:00"
  String lastRoundTime() {
    final now = DateTime.now();
    final last =
        DateTime(now.year, now.month, now.day, now.hour - 1);
    String two(int v) => v.toString().padLeft(2, '0');
    return '${last.year}-${two(last.month)}-${two(last.day)} '
        '${two(last.hour)}:00:00';
  }

  yield* _cacheFirstStream<MyDdqData>(
    module: '限时秒杀',
    cache: _HomeCache<MyDdqData>(
      key: _kFlashSaleCacheKey,
      decode: (raw) => MyDdqData.fromJson(raw as Map<String, dynamic>),
      encode: (data) => data.toJson(),
    ),
    fetch: () async {
      //上游(大淘客整点抢)偶发挂起时,后端转发连接不断被续命,dio receiveTimeout
      //不生效,fetch 会永久挂起 -> 首页骨架屏死转(2026-12-03 20:24/20:37 实证)。
      //与「大家都在领」同款 12s timeout 兜底:每次请求最多 12 秒,整条链路
      //最多约 40 秒必出结果(数据/上一场/缓存/占位),不再死转。
      //1)当前场空数据递增重试,跨过整点切换窗口;
      //2)仍空带 roundTime 回退拉上一场(参考站同款参数);
      //3)最终交给 _cacheFirstStream 缓存兜底。
      Future<MyDdqData> pullT({String? roundTime}) =>
          pull(roundTime: roundTime).timeout(const Duration(seconds: 12));
      for (var attempt = 0; attempt < 2; attempt++) {
        MyDdqData d;
        try {
          d = await pullT();
        } catch (e) {
          await Future.delayed(const Duration(milliseconds: 800));
          continue;
        }
        if (d.goodsList.isNotEmpty) return d;
        await Future.delayed(const Duration(milliseconds: 1200));
      }
      try {
        final prev = await pullT(roundTime: lastRoundTime());
        if (prev.goodsList.isNotEmpty) return prev;
      } catch (_) {}
      return pullT();
    },
    isEmpty: (data) => data.goodsList.isEmpty,
  );
});

class FlashSaleSection extends ConsumerStatefulWidget {
  final bool compact;

  const FlashSaleSection({super.key, this.compact = false});

  @override
  ConsumerState<FlashSaleSection> createState() => _FlashSaleSectionState();
}

class _FlashSaleSectionState extends ConsumerState<FlashSaleSection> {
  Timer? _timer;

  ///倒计时锚点:数据首次加载/场次切换的时刻。
  ///线上 /flashsale 用 van-count-down,time = 下一场(status=2) - 当前场(status=1) 的固定时长,
  ///页面加载即从该时长往下倒(刷新重置)。这里用锚点等价模拟:
  ///剩余 = 固定时长 - (now - 锚点)。
  DateTime? _countdownAnchor;
  Duration _countdownBase = Duration.zero; // 本场总时长(锚点时刻的基准)

  @override
  void initState() {
    super.initState();
    //监听首页刷新通知(详情页返回/切tab回来时重建本模块并重新拉秒杀数据)
    kHomeRefreshNotifier.addListener(_onHomeRefresh);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  void _onHomeRefresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    kHomeRefreshNotifier.removeListener(_onHomeRefresh);
    _timer?.cancel();
    super.dispose();
  }

  ///线上 /flashsale 秒杀倒计时总时长:
  ///  nowRound = roundsList 里 status==1(疯抢中) 的场次时间
  ///  nextRound = roundsList 里 status==2(即将开始) 里最早的一场
  ///  ddqTime = nextRound - nowRound (本场总时长,如 00:00 -> 08:00 = 8小时)
  DateTime? _roundTime(MyDdqData data, int status) {
    DateTime? parse(String s) => DateTime.tryParse(s.replaceAll(' ', 'T'));
    DateTime? hit;
    for (final r in data.roundsList) {
      if (r.status != status) continue;
      final t = parse(r.ddqTime);
      if (t == null) continue;
      if (hit == null || t.isBefore(hit)) hit = t;
    }
    return hit;
  }

  ///本场倒计时总时长(下一场 - 当前场),与网站一致。
  ///取不到时用 data.ddqTime 兜底,再取不到用 12 分钟(网站 van-count-down 默认值)。
  Duration _roundDuration(MyDdqData data) {
    final cur = _roundTime(data, 1);
    final next = _roundTime(data, 2);
    if (cur != null && next != null && next.isAfter(cur)) {
      return next.difference(cur);
    }
    final fallback = DateTime.tryParse(data.ddqTime.replaceAll(' ', 'T'));
    if (fallback != null && fallback.isAfter(cur ?? fallback)) {
      return fallback.difference(cur ?? fallback);
    }
    return const Duration(minutes: 12);
  }

  String _formatRemaining() {
    var left = _countdownBase;
    if (_countdownAnchor != null) {
      final elapsed = DateTime.now().difference(_countdownAnchor!);
      left = _countdownBase - elapsed;
      if (left.isNegative) left = Duration.zero;
    } else {
      //数据未就绪(整点切换空窗口/首帧加载)时,按本机时间倒计时到下一个整点,
      //不再显示 00:00:00 让用户误以为秒杀结束了;数据到达后由锚点接管。
      final now = DateTime.now();
      left = DateTime(now.year, now.month, now.day, now.hour + 1)
          .difference(now);
    }
    final h = left.inHours.clamp(0, 99).toString().padLeft(2, '0');
    final m = (left.inMinutes % 60).toString().padLeft(2, '0');
    final s = (left.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  ///场次标签:与参考站 wap 一致,直接取本机当前小时(05:28 -> "5点场")
  ///每秒刷新的计时器会让跨整点时自动切换到新场次,不再固定显示接口的"0点场"
  String _roundLabel() => '${DateTime.now().hour}点场';

  @override
  Widget build(BuildContext context) {
    //秒杀数据按5分钟刻度刷新(_flashSaleProvider),本处不再随首页重建重绘
    final compact = widget.compact;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        //标题行(1:1 参考网站 wap):深灰粗标题 + 橙色闪电场次胶囊 + 橙红倒计时
        Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 12),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              context.navToWidget(to: const DdqIndexHome());
            },
            child: Row(
              children: [
                Text('限时秒杀',
                    style: TextStyle(
                        fontSize: compact ? 18 : 22,
                        fontWeight: FontWeight.w700,
                        color: context.isDarkModel
                            ? Colors.white
                            : _kSeckillTitle,
                        letterSpacing: -0.5)),
                const SizedBox(width: 4),
                //网站同款胶囊:橙色「N点场」+ 闪电缺口 + 浅米黄「HH:mm:ss」
                SizedBox(
                  width: compact ? 108 : 140,
                  height: compact ? 21 : 27,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Image.asset('assets/seckill_tag_bg.png',
                            fit: BoxFit.fill),
                      ),
                      Positioned(
                        left: 0,
                        width: compact ? 44 : 58,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: Text(
                            _roundLabel(),
                            style: TextStyle(
                                fontSize: compact ? 10 : 12,
                                color: Colors.white,
                                fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                      Positioned(
                        right: compact ? 4 : 6,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: Text(
                            _formatRemaining(),
                            style: TextStyle(
                                fontSize: compact ? 10 : 13,
                                color: _kSeckillClock,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ]),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                if (!compact)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('更多',
                          style: context.textTheme.bodySmall
                              ?.copyWith(color: Colors.grey)),
                      const Icon(Icons.chevron_right,
                          size: 16, color: Colors.grey)
                    ],
                  )
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        ref.watch(_flashSaleProvider).when(
              //定时刷新期间保留缓存数据,不闪回空白
              skipLoadingOnRefresh: true,
              data: (data) {
                //与网站一致:倒计时 = 本场总时长 - 自锚点起已过的时间。
                //锚点只在首次加载或场次总时长变化时重置(网站刷新页面即重置),
                //本处数据 5 分钟刷新一次但总时长不变时不重置,保证数字持续递减。
                final total = _roundDuration(data);
                if (_countdownAnchor == null || total != _countdownBase) {
                  _countdownBase = total;
                  _countdownAnchor = DateTime.now();
                }
                if (data.goodsList.isEmpty) {
                  return _HomeModulePlaceholder(
                      height: compact ? 170 : 200,
                      icon: Icons.inventory_2_outlined,
                      message: '暂无限时秒杀商品',
                      onRetry: () => ref.invalidate(_flashSaleProvider));
                }
                if (compact) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: SizedBox(
                      //与「全网热销榜」compact 分支同高(170),保证 1:1 主图不被挤压
                      height: 170,
                      child: Row(
                        children: [
                          Expanded(
                              child: _FlashSaleGoodsItem(data.goodsList.first,
                                  compact: true)),
                          const SizedBox(width: 6),
                          if (data.goodsList.length > 1)
                            Expanded(
                                child: _FlashSaleGoodsItem(data.goodsList[1],
                                    compact: true)),
                        ],
                      ),
                    ),
                  );
                }
                return SizedBox(
                  height: 200,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: data.goodsList.length.clamp(0, 10),
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (context, index) =>
                        _FlashSaleGoodsItem(data.goodsList[index]),
                  ),
                );
              },
              //首屏等待接口时用骨架占位,不再是纯空白(用户反馈"秒杀是空的")
              loading: () =>
                  _HomeSkeleton(height: compact ? 170 : 200, count: 2),
              error: (e, s) => _HomeModulePlaceholder(
                  height: compact ? 170 : 200,
                  icon: Icons.cloud_off,
                  message: '限时秒杀加载失败,点击重试',
                  onRetry: () => ref.invalidate(_flashSaleProvider)),
            ),
      ],
    );
  }

}

///首页模块首屏骨架:模拟商品卡(方形主图+胶囊+价格行),闪烁占位。
///避免首屏等接口时整块纯空白,让用户明确看到"正在加载"。
class _HomeSkeleton extends StatelessWidget {
  final double height;
  final int count;

  const _HomeSkeleton({super.key, required this.height, this.count = 2});

  Widget _one(BuildContext context) {
    final w = count >= 3 ? 90.0 : 120.0;
    return SizedBox(
      width: w,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(height: w, width: w,
                child: ColoredBox(color: context.isDarkModel ? const Color(0xFF333333) : const Color(0xFFEEEEEE))),
          ),
          const SizedBox(height: 6),
          Container(height: 22, decoration: BoxDecoration(
              color: context.isDarkModel ? const Color(0xFF333333) : const Color(0xFFEEEEEE),
              borderRadius: BorderRadius.circular(11))),
          const SizedBox(height: 4),
          Container(height: 16, width: w * 0.5, decoration: BoxDecoration(
              color: context.isDarkModel ? const Color(0xFF333333) : const Color(0xFFEEEEEE),
              borderRadius: BorderRadius.circular(4))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: context.isDarkModel ? const Color(0xFF2A2A2A) : const Color(0xFFF2F2F2),
      highlightColor: context.isDarkModel ? const Color(0xFF3A3A3A) : const Color(0xFFE4E4E4),
      child: SizedBox(
        height: height,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          itemCount: count,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (context, _) => _one(context),
        ),
      ),
    );
  }
}
///首页模块占位(加载失败/空数据):图标+文案+点击重试
class _HomeModulePlaceholder extends StatelessWidget {
  final double height;
  final IconData icon;
  final String message;
  final VoidCallback onRetry;

  const _HomeModulePlaceholder({
    required this.height,
    required this.icon,
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onRetry,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 30, color: Colors.grey[400]),
            const SizedBox(height: 6),
            Text(message,
                style: TextStyle(fontSize: 12, color: Colors.grey[500])),
          ],
        ),
      ),
    );
  }
}

class _FlashSaleGoodsItem extends StatelessWidget {
  final Product product;
  final bool compact;

  const _FlashSaleGoodsItem(this.product, {this.compact = false});

  ///卡片中部胶囊标签:从标题提取卖点短语(取第一个非空分段,最长8字)
  String get _tag {
    final t = product.dtitle
        .replaceAll(RegExp(r'[^\u4e00-\u9fa5A-Za-z0-9]+'), ' ')
        .trim();
    if (t.isEmpty) return '超值好物';
    final seg = t.split(RegExp(r'\s+')).first;
    return seg.length > 8 ? seg.substring(0, 8) : seg;
  }

  ///网站那行橙色大字卖点 = 接口 specialText[0]。
  ///后端代理把 JsonElement 序列化成了 {content: "..."} 对象,这里两种格式都兼容;
  ///没有 specialText 时回退到商品名短句。
  String get _slogan {
    for (final e in product.specialText) {
      final s = e is String
          ? e.trim()
          : (e is Map ? (e['content']?.toString().trim() ?? '') : '');
      if (s.isNotEmpty) return s;
    }
    return _tag;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        NavigatorUtil.gotoGoodsDetailPage(context, product.id.toString(),
            newViewPage: true, product: product);
      },
      child: SizedBox(
        width: compact ? double.infinity : 132,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            //与「全网热销榜」同款:1:1 正方形主图铺满卡片宽度,
            //去掉原来的卡片白底和 4px 内边距,不再出现「小一圈、带白边」的观感。
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                context.navToWidget(to: const DdqIndexHome());
              },
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: SimpleImage(
                    url: MImageUtils.magesProcessor(product.mainPic),
                    radius: BorderRadius.circular(8),
                    // 秒杀横排卡：非紧凑 132px，紧凑两列各约 180px
                    displayWidth: compact ? 180 : 132,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            //网站同款:白底全圆角胶囊 + 淡橙投影 + 橙色大字卖点(specialText[0])
            //固定高度22、下间距4,与「全网热销榜」卡片完全一致,保证两侧胶囊/价格对齐
            Container(
              height: 22,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                  color: context.isDarkModel
                      ? const Color(0xFF2A2A2A)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(11),
                  boxShadow: [
                    BoxShadow(
                        color: _kSeckillSlogan.withValues(alpha: 0.14),
                        blurRadius: 4,
                        offset: const Offset(0, 2)),
                  ]),
              child: Text(_slogan,
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: compact ? 12 : 13,
                      fontWeight: FontWeight.w600,
                      color: _kSeckillSlogan)),
            ),
            const SizedBox(height: 4),
            //网站同款:红色 #ff2b22 价格,居中;字号与首页其它模块统一
            Text.rich(
              TextSpan(children: [
                TextSpan(
                    text: '¥',
                    style: const TextStyle(
                        fontSize: _kHomePriceSymbolFontSize,
                        color: _kSeckillPrice,
                        fontWeight: FontWeight.w700)),
                TextSpan(
                    text: product.actualPrice.toString(),
                    style: const TextStyle(
                        fontSize: _kHomePriceFontSize,
                        color: _kSeckillPrice,
                        fontWeight: FontWeight.w700)),
              ]),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

///全网热销榜:与参考站 wap 同源同参 get-ranking-list(rankType=1 = 2小时实时榜)
///参考站 initBrandProduct(): getRankingList({rankType:1,pageId:1,pageSize:2})
///前端每 5 分钟自动重拉,后端 /top 缓存 30 秒;定时拉一次即可保持数据新鲜、减少请求
///常驻缓存(不用 autoDispose):滚出视口不销毁,滚回来不重拉、不闪小羊;
///数据靠 5 分钟定时器 + 下拉刷新更新。
final _hotSaleProvider = StreamProvider<List<Product>>((ref) async* {
  ref.watch(_homeRefreshTick);
  Future<List<Product>> fetch() => MyNewApiByTopGoods().request(const RequestParams(
      showDefaultLoading: false,
      data: {'rankType': '1', 'pageId': '1', 'pageSize': '2'}));
  yield* _cacheFirstStream<List<Product>>(
    module: '全网热销榜',
    cache: _HomeCache<List<Product>>(
      key: _kHotSaleCacheKey,
      decode: (raw) => (raw as List)
          .map((e) => Product.fromJson(e as Map<String, dynamic>))
          .toList(),
      encode: (data) => data.map((e) => e.toJson()).toList(),
    ),
    fetch: () async {
      try {
        return await fetch();
      } catch (_) {
        await Future.delayed(const Duration(milliseconds: 500));
        return await fetch();
      }
    },
    isEmpty: (data) => data.isEmpty,
  );
});

class HotSaleSection extends ConsumerStatefulWidget {
  final bool compact;

  const HotSaleSection({super.key, this.compact = false});

  @override
  ConsumerState<HotSaleSection> createState() => _HotSaleSectionState();
}

class _HotSaleSectionState extends ConsumerState<HotSaleSection> {
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    //每 5 分钟重新拉取 2 小时实时榜(和秒杀/大家都在领节奏一致,减少后台请求)
    _refreshTimer = Timer.periodic(const Duration(minutes: 5), (_) {
      if (mounted) ref.invalidate(_hotSaleProvider);
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final compact = widget.compact;
    //外层包 ValueListenableBuilder:详情页返回/切tab回来时强制重建本模块,
    //重建时 ref.watch 重新订阅 provider(autoDispose 场景下会重新拉取数据)
    return ValueListenableBuilder<int>(
      valueListenable: kHomeRefreshNotifier,
      builder: (context, _, __) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        //标题行(1:1 参考站 wap):深灰粗标题 + 浅粉「实时好货」标签(柱状图小图标)
        Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 12),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              context.navToWidget(to: const HotRankPage());
            },
            child: Row(
              children: [
                Text('全网热销榜',
                    style: TextStyle(
                        fontSize: compact ? 18 : 22,
                        fontWeight: FontWeight.w700,
                        color: context.isDarkModel
                            ? Colors.white
                            : _kSeckillTitle,
                        letterSpacing: -0.5)),
                const SizedBox(width: 3),
                SizedBox(
                  //与「限时秒杀」场次胶囊同高,保证两个板块标题行完全对齐
                  width: compact ? 66 : 84,
                  height: compact ? 21 : 27,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Image.asset('assets/rank_realtime_tag_bg.png',
                            fit: BoxFit.fill),
                      ),
                      Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Image.asset('assets/rank_realtime_icon.png',
                                width: compact ? 10 : 12,
                                height: compact ? 10 : 12),
                            const SizedBox(width: 2),
                            Text('实时好货',
                                style: TextStyle(
                                    fontSize: compact ? 10 : 12,
                                    color: const Color(0xFFFE2B4B),
                                    fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                if (!compact)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('更多',
                          style: context.textTheme.bodySmall
                              ?.copyWith(color: Colors.grey)),
                      const Icon(Icons.chevron_right,
                          size: 16, color: Colors.grey)
                    ],
                  )
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        //横向商品
        ref.watch(_hotSaleProvider).when(
              //定时刷新期间保留旧数据,不闪回加载态
              skipLoadingOnRefresh: true,
              data: (list) {
                if (list.isEmpty) {
                  return _HomeModulePlaceholder(
                      height: 170,
                      icon: Icons.inventory_2_outlined,
                      message: '热销榜暂无数据,点击重试',
                      onRetry: () => ref.invalidate(_hotSaleProvider));
                }
                return compact
                    ? Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: SizedBox(
                          height: 170,
                          child: Row(
                            children: [
                              Expanded(
                                child: _HotSaleGoodsItem(list.first,
                                    rank: 1, displayWidth: 180),
                              ),
                              const SizedBox(width: 6),
                              if (list.length > 1)
                                Expanded(
                                  child: _HotSaleGoodsItem(list[1],
                                    rank: 2, displayWidth: 180),
                                ),
                            ],
                          ),
                        ),
                      )
                    : SizedBox(
                        height: 170,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          itemCount: list.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 10),
                          itemBuilder: (context, index) => SizedBox(
                              width: 120,
                              child: _HotSaleGoodsItem(list[index],
                                  rank: index + 1)),
                        ),
                      );
              },
              //首屏骨架占位,不再纯空白
              loading: () => const _HomeSkeleton(height: 170, count: 2),
              error: (e, s) => _HomeModulePlaceholder(
                  height: 170,
                  icon: Icons.cloud_off,
                  message: '热销榜加载失败,点击重试',
                  onRetry: () => ref.invalidate(_hotSaleProvider)),
            ),
        ],
      ),
    );
  }
}

///全网热销榜商品卡(1:1 参考站 wap .home-row .g-row li):
///主图 + 排名角标 PNG → 「2小时抢100+」渐变胶囊 → 居中大号红色价格
class _HotSaleGoodsItem extends StatelessWidget {
  final Product product;
  final int rank;

  /// 主图显示宽度（逻辑像素）：普通横排 120，紧凑两列约 180。
  final double displayWidth;

  const _HotSaleGoodsItem(this.product,
      {required this.rank, this.displayWidth = 120});

  ///参考站 Vue filter salesNum(fa7d 的 h 函数):100 -> "100+"
  String _salesNum(num n) {
    final v = n.toInt();
    if (v <= 0) return '0';
    if (v <= 100) return v <= 30 ? '10+' : (v <= 70 ? '50+' : '100+');
    if (v <= 1000) {
      final e = (v ~/ 200) * 200;
      if (e == 0) return '200+';
      if (e == 1000) return '1000+';
      return '$e+';
    }
    if (v <= 10000) {
      final e = (v ~/ 500) * 500;
      if (e == 0) return '500+';
      if (e == 10000) return '1万+';
      return '$e+';
    }
    return '${(v / 10000).toStringAsFixed(1)}万+';
  }

  @override
  Widget build(BuildContext context) {
    final isSecond = rank == 2;
    return GestureDetector(
      onTap: () => NavigatorUtil.gotoGoodsDetailPage(
          context, product.id.toString(), newViewPage: true, product: product),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          //主图 + 左上角排名角标(第1名橙黄 / 第2名灰蓝,均取自网站 CSS base64)
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Stack(
              children: [
                AspectRatio(
                  aspectRatio: 1,
                  child: SimpleImage(
                    url: MImageUtils.magesProcessor(product.mainPic),
                    radius: BorderRadius.circular(8),
                    // 热销榜横排卡按卡片宽度解码主图
                    displayWidth: displayWidth,
                  ),
                ),
                Positioned(
                  left: 0,
                  top: 0,
                  child: SizedBox(
                    width: 22,
                    height: 24,
                    child: Stack(
                      children: [
                        Image.asset(
                          isSecond
                              ? 'assets/rank_num_2.png'
                              : 'assets/rank_num_1.png',
                          fit: BoxFit.fill,
                        ),
                        Center(
                          child: Text('$rank',
                              style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          //「2小时抢100+」全圆角渐变胶囊
          Container(
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerRight,
                end: Alignment.centerLeft,
                colors: isSecond
                    ? const [Color(0xFF95AEBF), Color(0xFFBECBD2)]
                    : const [Color(0xFFFF7300), Color(0xFFFFB717)],
              ),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Text(
              '2小时抢${_salesNum(product.twoHoursSales)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 11,
                  color: Colors.white,
                  fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 4),
          //居中红色价格(.my #ff2b22 w700);字号与秒杀/大家都在领统一
          Text.rich(
              TextSpan(children: [
                const TextSpan(
                    text: '¥',
                    style: TextStyle(
                        fontSize: _kHomePriceSymbolFontSize,
                        color: _kSeckillPrice,
                        fontWeight: FontWeight.w700)),
                TextSpan(
                    text: product.actualPrice.toString(),
                    style: const TextStyle(
                        fontSize: _kHomePriceFontSize,
                        color: _kSeckillPrice,
                        fontWeight: FontWeight.w700)),
              ]),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}

///大家都在领(营销精选,限时秒杀下方):标题+今日实时领券数+领券滚动条+每屏3张商品卡+领券进度
///数据源与参考站 wap(xszaa.yhzu.cn/index.php?r=index/wap)完全一致:
///cmsopenapi /api/goods/search?choice=1&brand=1&activityGroup=1,3,4,6,11&version=v1.0.0
///后端 /ffquan-search 代理自动注入 site_id/token 并续期,所以数字/商品与网站同源
///常驻缓存(不用 autoDispose):滚出视口不销毁,滚回来不重拉、不闪小羊;
///数据靠 5 分钟定时器 + 下拉刷新更新。
final _choiceGoodsProvider =
    StreamProvider<List<Product>>((ref) async* {
  ref.watch(_homeRefreshTick);
  Future<List<Product>> fetch() => MyNewApiBySimpleGoodsList(
          '/tkapi/api/v1/dtk/apis/ffquan-search')
      .request(const RequestParams(
          showDefaultLoading: false,
          data: {
        'choice': '1',
        'brand': '1',
        'activityGroup': '1,3,4,6,11',
        'version': 'v1.0.0',
      }));
  yield* _cacheFirstStream<List<Product>>(
    module: '大家都在领',
    cache: _HomeCache<List<Product>>(
      key: _kChoiceGoodsCacheKey,
      decode: (raw) => (raw as List)
          .map((e) => Product.fromJson(e as Map<String, dynamic>))
          .toList(),
      encode: (data) => data.map((e) => e.toJson()).toList(),
    ),
    fetch: () async {
      try {
        //上游偶发卡顿时后端要重试多次,前端加超时兜底,避免永久转小羊
        return await fetch().timeout(const Duration(seconds: 12));
      } catch (_) {
        //偶发限流自动重试一次(同样带超时)
        await Future.delayed(const Duration(milliseconds: 600));
        return await fetch().timeout(const Duration(seconds: 12));
      }
    },
    isEmpty: (data) => data.isEmpty,
  );
});

class ChoiceGoodsSection extends ConsumerStatefulWidget {
  const ChoiceGoodsSection({super.key});

  @override
  ConsumerState<ChoiceGoodsSection> createState() => _ChoiceGoodsSectionState();
}

class _ChoiceGoodsSectionState extends ConsumerState<ChoiceGoodsSection> {
  Timer? _timer;
  Timer? _refreshTimer;
  int _msgIndex = 0;
  int _page = 0;
  int _total = 0; //今日实时领券总数(参考站 wap 同款算法,见 _totalQuan)
  List<Product> _goods = const [];

  @override
  void initState() {
    super.initState();
    //监听首页刷新通知(详情页返回/切tab回来时重建本模块并重新拉数据)
    kHomeRefreshNotifier.addListener(_onHomeRefresh);
    //领券消息滚动
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (mounted && _goods.isNotEmpty) {
        setState(() => _msgIndex = (_msgIndex + 1) % _goods.length);
      }
    });
    //数据定时刷新:每 5 分钟重新拉取(和秒杀/热销榜节奏一致,减少后台请求)
    _refreshTimer = Timer.periodic(const Duration(minutes: 5), (_) {
      if (mounted) ref.invalidate(_choiceGoodsProvider);
    });
  }

  void _onHomeRefresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    kHomeRefreshNotifier.removeListener(_onHomeRefresh);
    _timer?.cancel();
    _refreshTimer?.cancel();
    super.dispose();
  }

  ///今日实时领券数(千分位格式化)
  String get _receiveTotalText => _comma(_total);

  ///参考站 wap「今日实时领券」原样算法(app.4c53abe3.js 的 module-coupon totalQuan):
  ///取商品列表前 10 个,每个商品 sum = 券总量 + 已领量;
  ///已领 >= sum/2 时记「已领」,否则记 (已领 + sum/2).floor(),最后累加。
  ///网站 filterFormat 即千分位,所以同参数同算法下两边数字完全一致。
  int _totalQuan(List<Product> goods) {
    var total = 0;
    for (final g in goods.take(10)) {
      final sum = g.couponTotalNum + g.couponReceiveNum;
      final received = g.couponReceiveNum;
      final half = sum / 2;
      total += (received >= half ? received : (received + half).floor()).toInt();
    }
    return total;
  }

  String _comma(int n) {
    final s = n.toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final remain = s.length - i;
      b.write(s[i]);
      if (remain > 1 && remain % 3 == 1) b.write(',');
    }
    return b.toString();
  }

  ///滚动条文案:模拟"1xx****xxxx 刚刚领取了优惠券【商品】"
  String _tickerMsg(Product p, int i) {
    final t =
        p.dtitle.length > 12 ? p.dtitle.substring(0, 12) : p.dtitle;
    return '1${20 + i % 70}*****${1000 + (i * 137) % 9000} 刚刚领取了优惠券【$t】';
  }

  @override
  Widget build(BuildContext context) {
    //watch 刷新计数器:详情页返回/切tab回来时强制重建本模块并重新拉取数据
    ref.watch(_homeRefreshTick);
    return ref.watch(_choiceGoodsProvider).when(
          //定时刷新期间保留旧数据展示,不闪回加载态
          skipLoadingOnRefresh: true,
          data: (goods) {
            if (goods.isEmpty) return const SizedBox.shrink();
            _total = _totalQuan(goods);
            _goods = goods.take(12).toList();
            final pages = (_goods.length / 3).ceil();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                //标题行:大家都在领 + 今日实时领券数
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text('大家都在领',
                          style: TextStyle(
                              fontSize: 17, fontWeight: FontWeight.bold)),
                      const Spacer(),
                      Text(_receiveTotalText,
                          style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Color.fromRGBO(252, 54, 74, 1.0))),
                      Text(' 今日实时领券',
                          style: TextStyle(
                              fontSize: 11, color: Colors.grey[600])),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                //领券滚动条
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [
                        Color(0xFFFFF7E6),
                        Color(0xFFFFEFD9),
                      ]),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        //举杯牛贴纸(用户提供的图片,替换原😋emoji)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.asset('assets/images/niu_niu.png',
                              height: 24, width: 24, fit: BoxFit.cover),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 400),
                            transitionBuilder: (child, animation) =>
                                FadeTransition(
                                    opacity: animation,
                                    child: SlideTransition(
                                        position: Tween<Offset>(
                                                begin: const Offset(0, 0.5),
                                                end: Offset.zero)
                                            .animate(animation),
                                        child: child)),
                            child: Text(
                              _tickerMsg(_goods[_msgIndex % _goods.length],
                                  _msgIndex),
                              key: ValueKey(_msgIndex),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 12, color: Color(0xFF995A1D)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                //商品卡:每屏3张,横向翻页
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: SizedBox(
                    height: 232,
                    child: PageView.builder(
                      itemCount: pages,
                      onPageChanged: (i) => setState(() => _page = i),
                      itemBuilder: (context, i) {
                        final start = i * 3;
                        final slice = _goods
                            .skip(start)
                            .take(3)
                            .toList();
                        return Row(
                          children: [
                            for (var j = 0; j < slice.length; j++)
                              Expanded(
                                child: _ChoiceGoodsCard(slice[j],
                                    marginRight: j < slice.length - 1),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                //翻页圆点
                Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(pages, (i) {
                      final cur = i == _page;
                      return Container(
                        width: cur ? 12 : 5,
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          color: cur
                              ? const Color.fromRGBO(252, 54, 74, 1.0)
                              : Colors.grey[300],
                          borderRadius: BorderRadius.circular(3),
                        ),
                      );
                    }),
                  ),
                ),
              ],
            );
          },
          //首屏骨架占位,不再纯空白
          loading: () => const _HomeSkeleton(height: 280, count: 3),
          error: (e, s) => _HomeModulePlaceholder(
              height: 280,
              icon: Icons.local_offer_outlined,
              message: '大家都在领加载失败,点击重试',
              onRetry: () => ref.invalidate(_choiceGoodsProvider)),
        );
  }
}

///大家都在领商品卡:图+券角标+券后价+已领进度条+火热领券中
class _ChoiceGoodsCard extends StatelessWidget {
  final Product product;
  final bool marginRight;

  const _ChoiceGoodsCard(this.product, {this.marginRight = false});

  ///已领张数文案:1万+ 显示 x万+
  String get _receiveText {
    final n = product.couponReceiveNum;
    if (n >= 10000) return '${(n / 10000).toStringAsFixed(0)}万+';
    return '$n';
  }

  double get _progress {
    final total = product.couponTotalNum;
    if (total <= 0) return 0.3;
    final v = product.couponReceiveNum / total;
    return v.clamp(0.35, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        NavigatorUtil.gotoGoodsDetailPage(context, product.id.toString(),
            newViewPage: true, product: product);
      },
      child: Container(
        margin: EdgeInsets.only(right: marginRight ? 8 : 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            //商品图 + 券角标
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    height: 118,
                    width: double.infinity,
                    child: SimpleImage(
                      url: MImageUtils.magesProcessor(product.mainPic),
                      radius: BorderRadius.circular(8),
                      // 三列商品卡约 112px 宽，按显示尺寸解码
                      displayWidth: 112,
                    ),
                  ),
                ),
                if (product.couponPrice > 0)
                  Positioned(
                    left: 6,
                    bottom: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color.fromRGBO(252, 54, 74, 1.0),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                          '${product.couponPrice.toStringAsFixed(0)}元券',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            //券后价
            Text.rich(
              TextSpan(children: [
                const TextSpan(
                    text: '¥',
                    style: TextStyle(
                        fontSize: _kHomePriceSymbolFontSize,
                        color: Color.fromRGBO(252, 54, 74, 1.0),
                        fontWeight: FontWeight.bold)),
                TextSpan(
                    text: product.actualPrice.toString(),
                    style: const TextStyle(
                        fontSize: _kHomePriceFontSize,
                        color: Color.fromRGBO(252, 54, 74, 1.0),
                        fontWeight: FontWeight.bold)),
              ]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 6),
            //已领进度条
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                height: 16,
                width: double.infinity,
                child: Stack(
                  children: [
                    Container(
                        color: const Color(0xFFFFE1E5),
                        width: double.infinity),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: _progress,
                        child: Container(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(colors: [
                              Color(0xFFFE2B4B),
                              Color(0xFFFF515F),
                            ]),
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: LayoutBuilder(
                        builder: (_, cons) => Stack(
                          children: [
                            //浅底部分:红字(与白字同起点,重叠在红条内时被白字层盖住)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: Text('已领$_receiveText张券',
                                    style: const TextStyle(
                                        color: Color(0xFFE02942),
                                        fontSize: 10,
                                        fontWeight: FontWeight.w500)),
                              ),
                            ),
                            //红条部分:白字,从左侧起(按进度裁剪)
                            ClipRect(
                              clipper: _LeftFractionClipper(_progress),
                              child: SizedBox(
                                width: cons.maxWidth,
                                height: cons.maxHeight,
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Padding(
                                    padding: const EdgeInsets.only(left: 6),
                                    child: Text('已领$_receiveText张券',
                                        style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w500)),
                                  ),
                                ),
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
            const SizedBox(height: 4),
            Text('火热领券中',
                style: TextStyle(
                    fontSize: 10, color: Colors.grey[500])),
          ],
        ),
      ),
    );
  }
}

///按左侧百分比裁剪(用于红条内文字与底色文字分层)
class _LeftFractionClipper extends CustomClipper<Rect> {
  final double fraction;

  const _LeftFractionClipper(this.fraction);

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * fraction.clamp(0.0, 1.0), size.height);

  @override
  bool shouldReclip(covariant _LeftFractionClipper oldClipper) =>
      oldClipper.fraction != fraction;
}


///天猫超市优惠攻略板块:banner + 天猫超市商品横向流
///数据源:大淘客商品列表接口 tchaoshi=1(1-天猫超市商品),按月销排序,
///商品每次进首页/下拉刷新都重新拉取,自动跟随大淘客官方数据更新
///常驻缓存(不用 autoDispose):滚出视口不销毁,滚回来不重拉、不闪小羊;
///数据靠下拉刷新(_homeRefreshTick)更新。
final _chaoshiGoodsProvider =
    StreamProvider<List<Product>>((ref) async* {
  ref.watch(_homeRefreshTick);
  yield* _cacheFirstStream<List<Product>>(
    module: '天猫超市优惠攻略',
    cache: _HomeCache<List<Product>>(
      key: _kChaoshiGoodsCacheKey,
      decode: (raw) => (raw as List)
          .map((e) => Product.fromJson(e as Map<String, dynamic>))
          .toList(),
      encode: (data) => data.map((e) => e.toJson()).toList(),
    ),
    fetch: () => MyNewApiBySimpleGoodsList('/tkapi/api/v1/dtk/apis/goods')
        .request(const RequestParams(showDefaultLoading: false, data: {
      'tchaoshi': '1',
      'sort': '2',
      'pageId': '1',
      'pageSize': '30',
    })),
    isEmpty: (data) => data.isEmpty,
  );
});

class ChaoshiSection extends ConsumerWidget {
  const ChaoshiSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(_homeRefreshTick);
    return ref.watch(_chaoshiGoodsProvider).when(
          //刷新期间保留旧数据展示,不闪回加载态
          skipLoadingOnRefresh: true,
          data: (goods) {
            if (goods.isEmpty) return const SizedBox.shrink();
            final list = goods.take(20).toList();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                //标题行:纯文字「天猫超市优惠攻略」(替代原 banner 图片,样式与其它板块标题一致)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text('天猫超市优惠攻略',
                      style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: context.isDarkModel
                              ? Colors.white
                              : const Color(0xFF333333))),
                ),
                const SizedBox(height: 8),
                //天猫超市商品横向流(爆款好货按月销排序)
                SizedBox(
                  height: 186,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.zero,
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, i) => _ChaoshiGoodsCard(list[i]),
                  ),
                ),
              ],
            );
          },
          loading: () => const SizedBox.shrink(),
          //失败给明确的错误占位+点击重试,不再静默吞掉
          error: (e, s) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: _HomeModulePlaceholder(
                    height: 150,
                    icon: Icons.cloud_off,
                    message: '天猫超市加载失败,点击重试',
                    onRetry: () => ref.invalidate(_chaoshiGoodsProvider)),
              ),
        );
  }
}

///天猫超市商品卡(横向流内的小卡)
class _ChaoshiGoodsCard extends StatelessWidget {
  final Product product;

  const _ChaoshiGoodsCard(this.product);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => NavigatorUtil.gotoGoodsDetailPage(
          context, product.id.toString(),
          newViewPage: true, product: product),
      child: Container(
        width: 108,
        decoration: BoxDecoration(
          color: context.isDarkModel ? const Color(0xFF2A2A2A) : Colors.white,
          borderRadius: BorderRadius.circular(10),
        ),
        padding: const EdgeInsets.all(6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            //商品图 + 右上角天猫超市标
            Stack(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: ExtendedImage.network(
                  product.mainPic,
                  width: 96,
                  height: 96,
                  // 猫超横排小卡：按 96px 显示宽解码，别让 800px 原图常驻
                  cacheWidth: cacheWidthFor(96),
                  fit: BoxFit.cover,
                  cache: true,
                ),
              ),
              Positioned(
                right: 0,
                top: 0,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: const BoxDecoration(
                    color: Color(0xFFE02020),
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(0),
                      topRight: Radius.circular(8),
                      bottomLeft: Radius.circular(8),
                    ),
                  ),
                  child: const Text('猫超',
                      style: TextStyle(
                          fontSize: 9,
                          color: Colors.white,
                          fontWeight: FontWeight.w600)),
                ),
              ),
            ]),
            const SizedBox(height: 4),
            //两行标题
            Expanded(
              child: Text(product.dtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 11,
                      height: 1.2,
                      color: context.isDarkModel
                          ? Colors.white
                          : const Color(0xFF333333))),
            ),
            const SizedBox(height: 2),
            //券后价(红色) + 券标签
            Row(children: [
              Expanded(
                child: Text.rich(TextSpan(children: [
                  const TextSpan(
                      text: '¥',
                      style: TextStyle(
                          fontSize: 11,
                          color: Color(0xFFE02020),
                          fontWeight: FontWeight.w700)),
                  TextSpan(
                      text: product.actualPrice.toString(),
                      style: const TextStyle(
                          fontSize: 14,
                          color: Color(0xFFE02020),
                          fontWeight: FontWeight.w700)),
                ])),
              ),
              if (product.couponPrice > 0)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(
                    border: Border.all(color: const Color(0xFFE02020)),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text('券${product.couponPrice.toInt()}元',
                      style: const TextStyle(
                          fontSize: 9, color: Color(0xFFE02020))),
                ),
            ]),
          ],
        ),
      ),
    );
  }
}
