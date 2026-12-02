part of '../index.dart';

/// AI 导购助手聊天页
///
/// 购物意图:后台搜大淘客商品,返回商品卡片(点击进 APP 内详情页);
/// 其他问题:DeepSeek 闲聊回复。历史消息本地保存,最多保留最近 20 条。
class AiGuidePage extends StatefulWidget {
  const AiGuidePage({super.key});

  @override
  State<AiGuidePage> createState() => _AiGuidePageState();
}

class _AiGuidePageState extends State<AiGuidePage> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final List<_ChatItem> _messages = [];
  bool _sending = false;

  ///「试试这样问我」快捷提问:每 8 秒轮换一组,避免长期不变。
  Timer? _quickAskTimer;
  int _quickAskOffset = 0;

  /// 累计已省金额(领券自动累加,来自全局 SavedMoneyStore)
  double get _savedAmount => SavedMoneyStore.amount;

  static const _welcome = _ChatItem(
    role: 'assistant',
    text: '你好呀,我是小淘🛍️\n想买什么、找优惠、比价格,直接告诉我就行~',
  );

  ///本地会话缓存 key(仅用于进入页面时清掉旧记录)
  static const _kHistoryKey = 'ai_guide_chat_history_v1';

  @override
  void initState() {
    super.initState();
    //每次进入 AI 页面都是全新对话:不读历史,并清掉磁盘上的旧记录
    _clearHistory();
    _messages.add(_welcome);
    _loadSavedAmount();
    //每 8 秒换一组快捷提问,页面不可见/销毁时暂停,省电也避免无谓重建。
    _quickAskTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (!mounted) return;
      setState(() => _quickAskOffset++);
    });
  }

  /// 读取累计省钱金额(全局账本),返回页面时刷新显示
  Future<void> _loadSavedAmount() async {
    await SavedMoneyStore.load();
    if (mounted) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    //从商品详情页领券返回后,刷新累计金额
    _loadSavedAmount();
  }

  ///清掉历史会话记录:AI 对话不跨启动保留,每次打开都是新对话
  Future<void> _clearHistory() async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.remove(_kHistoryKey);
    } catch (_) {}
  }

  @override
  void dispose() {
    _quickAskTimer?.cancel();
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    _controller.clear();
    // 发送后自动收起软键盘,把屏幕让给 AI 回复
    FocusManager.instance.primaryFocus?.unfocus();
    SystemChannels.textInput.invokeMethod<void>('TextInput.hide');

    setState(() {
      _messages.add(_ChatItem(role: 'user', text: text));
      _sending = true;
    });
    _scrollToBottom();

    // 最近 6 条作为上下文(不含刚加的用户消息,后台会自己拼)
    final history = _messages.sublist(0, _messages.length - 1);
    final recent =
        history.length > 6 ? history.sublist(history.length - 6) : history;
    final reqHistory = recent
        .map((m) => AiGuideHistory(role: m.role, content: m.text))
        .toList();

    final reply = await AiGuideApi.chat(text, reqHistory);

    if (!mounted) return;
    setState(() {
      _messages.add(_ChatItem(
        role: 'assistant',
        text: reply.reply,
        products: reply.products,
        keyword: reply.keyword.isNotEmpty ? reply.keyword : text,
        compareCards: reply.compareCards,
        guideCards: reply.guideCards,
        infoCard: reply.infoCard,
      ));
      _sending = false;
    });
    _scrollToBottom();
  }

  /// 以图搜同款:支持从相册选图(压缩后上传换公网 URL)或粘贴图片链接。
  /// 点击结果用商品标题去「用户自己的联盟」搜同款,保证佣金归属。
  Future<void> _doImageSearch() async {
    final source = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 14, bottom: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.image_search, color: Color(0xFFFF3B30), size: 18),
                  SizedBox(width: 6),
                  Text('以图搜同款',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined,
                  color: Color(0xFFFF3B30)),
              title: const Text('从相册选择图片'),
              subtitle: const Text('选一张商品图,自动帮你找同款',
                  style: TextStyle(fontSize: 11, color: Color(0xFF999999))),
              onTap: () => Navigator.of(ctx).pop('gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.link, color: Color(0xFFFF3B30)),
              title: const Text('粘贴图片链接'),
              subtitle: const Text('网上复制的图片地址',
                  style: TextStyle(fontSize: 11, color: Color(0xFF999999))),
              onTap: () => Navigator.of(ctx).pop('url'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || source == null) return;
    if (source == 'gallery') {
      await _searchByGallery();
    } else {
      await _searchByImageUrl();
    }
  }

  /// 相册选图 → 压缩成 base64 → 上传换公网 URL → 海纳图搜
  Future<void> _searchByGallery() async {
    final base64 = await MImageUtils.pickGalleryImageBase64(context);
    if (!mounted || base64 == null) return;
    if (base64.isEmpty) {
      toast('图片读取失败,换一张试试');
      return;
    }
    _addImageSearchQuery();
    final url = await AiImageUploadApi.uploadBase64(base64);
    if (!mounted) return;
    if (url.isEmpty) {
      _finishImageSearch(
          '图片上传失败了,检查下网络,或改用「粘贴图片链接」', const <HainaImageProduct>[]);
      return;
    }
    final products = await HainaImageSearchApi.search(url);
    if (!mounted) return;
    _finishImageSearch(
      products.isNotEmpty
          ? '按这张图找到 ${products.length} 款同款,点一下帮你找我的优惠👇'
          : '这张图没搜到同款,换个清晰点的商品图试试~',
      products,
    );
  }

  /// 粘贴图片链接 → 海纳图搜
  Future<void> _searchByImageUrl() async {
    final ctrl = TextEditingController();
    final link = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.link, color: Color(0xFFFF3B30), size: 20),
            SizedBox(width: 8),
            Text('粘贴图片链接', style: TextStyle(fontSize: 16)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('粘贴商品图片链接,帮你找同款好物',
                style: TextStyle(fontSize: 12, color: Color(0xFF999999))),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: false,
              decoration: const InputDecoration(
                hintText: 'https://...商品图片.jpg',
                border: OutlineInputBorder(),
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('取消')),
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
              child:
                  const Text('搜索', style: TextStyle(color: Color(0xFFFF3B30)))),
        ],
      ),
    );
    ctrl.dispose();
    if (!mounted || link == null || link.isEmpty) return;
    _addImageSearchQuery();
    final products = await HainaImageSearchApi.search(link);
    if (!mounted) return;
    _finishImageSearch(
      products.isNotEmpty
          ? '按这张图找到 ${products.length} 款同款,点一下帮你找我的优惠👇'
          : '这张图没搜到同款,换个清晰点的商品图试试~',
      products,
    );
  }

  /// 图搜开始:插入用户气泡并收起键盘,避免键盘挡住结果
  void _addImageSearchQuery() {
    setState(() {
      _messages.add(const _ChatItem(role: 'user', text: '以图搜同款📷'));
      _sending = true;
    });
    _scrollToBottom();
    FocusManager.instance.primaryFocus?.unfocus();
    SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
  }

  /// 图搜结束:插入 AI 结果气泡
  void _finishImageSearch(String text, List<HainaImageProduct> products) {
    setState(() {
      _messages.add(_ChatItem(
        role: 'assistant',
        text: text,
        imageProducts: products,
      ));
      _sending = false;
    });
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  /// 跳转搜索页(带关键词)查看全部商品
  void _goSearch(String keyword) {
    final key = keyword.trim();
    if (key.isEmpty) return;
    context.navToWidget(to: SearchListIndex(value: key));
  }

  /// 非淘宝平台优先唤起对应App，唤起失败一律用浏览器打开真实商品页，
  /// 只有连浏览器都打不开才回退应用内详情。
  Future<void> _openDetail(AiProductCard card) async {
    if (PlatformAppLauncher.shouldTakeOver(card.platform)) {
      final ok = await PlatformAppLauncher.open(
        card.platform,
        card.goodsId,
        realLink: card.link,
        convertKey: card.convertKey,
        linkResolver: convertCrossPlatformLink,
      );
      if (ok) return;
      if (!mounted) return;
      if (!PlatformAppLauncher.shouldRenderInAppOnFail(card.platform)) {
        toast('跳转${productPlatformLabel(card.platform)}失败，已打开应用内详情');
      }
    }

    //大淘客来源有数字id，直接走详情接口：能拿到完整轮播图、详情图、带自己PID的
    //privilegeLink。此前一律用卡片数据渲染，导致图片空白且购买按钮无链接。
    if (card.canUseDtkDetail) {
      context.push(
        pagerUtil.goodsDetail.routername,
        extra: card.dtkId.toString(),
      );
      return;
    }

    //好单库淘宝卡片没有 dtkId，只能本地渲染；但必须先用加密 itemid 走服务端
    //转链，把带自己PID的推广链接传给详情页，否则点“立即领券”只会提示加载中。
    CouponLinkResult? couponLink;
    if (card.platform.trim().toLowerCase() == 'taobao' &&
        card.goodsId.isNotEmpty) {
      final promo = await convertCrossPlatformLink(
        card.link,
        convertKey: card.goodsId,
      );
      if (!mounted) return;
      if (promo.isNotEmpty) {
        couponLink = CouponLinkResult(
          couponClickUrl: promo,
          itemUrl: promo,
          shortUrl: promo,
          itemId: card.goodsId,
          actualPrice: card.price,
          originalPrice: card.originalPrice,
          couponInfo: card.couponPrice > 0 ? '${card.couponPrice}' : '',
        );
      }
    }

    context.push(
      pagerUtil.goodsDetail.routername,
      extra: DetailExtra(product: card.toProduct(), couponLink: couponLink),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.isDarkModel
          ? const Color(0xFF121212)
          : const Color(0xFFFAF9FE),
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: context.isDarkModel
            ? const Color(0xFF1E1E1E)
            : const Color(0xFFFFF5F6),
        iconTheme: const IconThemeData(color: Color(0xFF333333)),
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Text(
                  '好物安利',
                  style: TextStyle(
                      color: Color(0xFF1A1A1A),
                      fontSize: 18,
                      fontWeight: FontWeight.w800),
                ),
                const SizedBox(width: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF0F2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'Ai⁺',
                    style: TextStyle(
                        color: Color(0xFFFF2E42),
                        fontSize: 12,
                        fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const Text(
              '内容由AI生成',
              style: TextStyle(color: Color(0xFFAAAAAA), fontSize: 10),
            ),
          ],
        ),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            tooltip: '清空对话',
            icon: const Icon(Icons.delete_outline, color: Color(0xFF888888)),
            onPressed: () {
              setState(() {
                _messages
                  ..clear()
                  ..add(_welcome);
              });
            },
          ),
        ],
      ),
      body: Column(
        children: [
          _buildHeroHeader(),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
              itemCount: _messages.length + (_sending ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == _messages.length) {
                  return const _ThinkingBubble();
                }
                return _MessageBubble(
                  item: _messages[index],
                  onProductTap: _openDetail,
                  onViewMore: _goSearch,
                  quickAskOffset: _quickAskOffset,
                  // 仅会话只有欢迎语时展示快捷提问,一问即隐藏
                  showQuickAsk: index == 0 && _messages.length == 1,
                  onQuickAsk: (q) {
                    _controller.text = q;
                    _send();
                  },
                );
              },
            ),
          ),
          _buildInputBar(),
        ],
      ),
    );
  }

  /// 顶部欢迎区(仿粉象图2):白底 + 超大黑字"Hi~ 你好!/我是你的省钱管家"
  /// + 粉边白底气泡框"已帮你省了 ¥X"(金额本地累加) + 右侧半身女生形象。
  Widget _buildHeroHeader() {
    //粉象参考图 1079x460 ≈ 2.35:1,内容按屏幕宽度等比缩放,
    //文字/气泡/女生大小比例与参考图一致(原固定 168px 在宽屏上显得整体偏小)。
    return LayoutBuilder(builder: (context, constraints) {
      final w = constraints.maxWidth;
      final heroHeight = (w / 2.35).clamp(168.0, 260.0).toDouble();
      final scale = heroHeight / 168.0;
      final titleSize = 26.0 * scale;
      final amountSize = 22.0 * scale;
      return Container(
        width: double.infinity,
        height: heroHeight,
        decoration: const BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [Colors.white, Color(0xFFFFF7F9)])),
        child: Stack(
          children: [
            //右侧半身女生:贴右、从顶部延伸到下沿。80帧序列帧循环播放,
            //和粉象生活一样是动态的(眨眼/微笑等微动作),透明背景逐帧切换。
            //参考图里女生约占整图宽度 1/4、占满整张图高度。
            Positioned(
              right: -6 * scale,
              top: 0,
              bottom: 0,
              child: _AnimatedSavingsGirl(height: heroHeight),
            ),
            //左侧文案
            Padding(
              padding:
                  EdgeInsets.fromLTRB(16 * scale, 16 * scale, 0, 16 * scale),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        'Hi~ 你好！',
                        style: TextStyle(
                            color: Color(0xFF1A1A1A),
                            fontSize: titleSize,
                            fontWeight: FontWeight.w900),
                      ),
                      SizedBox(width: 6 * scale),
                      Text(
                        '✦',
                        style: TextStyle(
                            color: Color(0xFFFF4E6A), fontSize: 20 * scale),
                      ),
                    ],
                  ),
                  Text(
                    '我是你的省钱管家',
                    style: TextStyle(
                        color: Color(0xFF1A1A1A),
                        fontSize: 24 * scale,
                        fontWeight: FontWeight.w900),
                  ),
                  SizedBox(height: 12 * scale),
                  //气泡框:白底粉边圆角矩形 + 右侧小尖角
                  CustomPaint(
                    painter: _BubblePainter(color: const Color(0xFFFFC2D0)),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                          14 * scale, 9 * scale, 22 * scale, 9 * scale),
                      child: RichText(
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: '已帮你省了 ',
                              style: TextStyle(
                                  color: Color(0xFF333333),
                                  fontSize: 16 * scale),
                            ),
                            TextSpan(
                              text: '¥${_savedAmount.toStringAsFixed(2)}',
                              style: TextStyle(
                                  color: Color(0xFFFF2E42),
                                  fontSize: amountSize,
                                  fontWeight: FontWeight.w900),
                            ),
                            TextSpan(
                              text: ' ›',
                              style: TextStyle(
                                  color: Color(0xFFFF2E42),
                                  fontSize: 18 * scale),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildInputBar() {
    return Container(
      padding: EdgeInsets.only(
        left: 12,
        right: 12,
        top: 8,
        bottom: MediaQuery.of(context).padding.bottom + 8,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            height: 44,
            child: IconButton(
              onPressed: _doImageSearch,
              icon: const Icon(Icons.image_search,
                  color: Color(0xFFFF3B30), size: 24),
              tooltip: '以图搜同款',
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: TextField(
              controller: _controller,
              textInputAction: TextInputAction.send,
              maxLines: 1,
              onSubmitted: (_) => _send(),
              decoration: InputDecoration(
                hintText: '发我想买的，我帮你省钱...',
                hintStyle: const TextStyle(color: Color(0xFFBBBBBB)),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide:
                      const BorderSide(color: Color(0xFFFFC7D2), width: 1.2),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide:
                      const BorderSide(color: Color(0xFFFFC7D2), width: 1.2),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide:
                      const BorderSide(color: Color(0xFFFF9DB3), width: 1.5),
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _sending
              ? const SizedBox(
                  width: 44,
                  height: 44,
                  child: SheepLoading(),
                )
              : SizedBox(
                  width: 44,
                  height: 44,
                  child: FloatingActionButton(
                    heroTag: null,
                    mini: true,
                    backgroundColor: const Color(0xFFFF3B30),
                    onPressed: _send,
                    child: const Icon(Icons.arrow_upward,
                        color: Colors.white, size: 22),
                  ),
                ),
        ],
      ),
    );
  }
}

class _ChatItem {
  final String role;
  final String text;
  final List<AiProductCard> products;

  /// 本条商品回复对应的搜索关键词,用于"查看更多"跳转搜索页
  final String keyword;

  /// 海纳跨平台比价卡片(type=compare)
  final List<HainaPriceCard> compareCards;

  /// 海纳选购攻略文章卡(type=guide)
  final List<HainaArticleCard> guideCards;

  /// 海纳商品百科卡(type=info)
  final HainaInfoCard? infoCard;

  /// 海纳以图搜同款结果
  final List<HainaImageProduct> imageProducts;
  const _ChatItem({
    required this.role,
    required this.text,
    this.products = const [],
    this.keyword = '',
    this.compareCards = const [],
    this.guideCards = const [],
    this.infoCard,
    this.imageProducts = const [],
  });
}

class _ThinkingBubble extends StatelessWidget {
  const _ThinkingBubble();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          const _Avatar(isUser: false),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: const Color(0xFFE8E3F5), width: 1),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
                bottomLeft: Radius.circular(5),
                bottomRight: Radius.circular(16),
              ),
            ),
            child: const SizedBox(
              width: 42,
              height: 14,
              child: LinearProgressIndicator(
                  minHeight: 2, color: Color(0xFF6A4FE0)),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final _ChatItem item;
  final void Function(AiProductCard) onProductTap;
  final void Function(String keyword) onViewMore;

  /// 是否在气泡下方展示快捷提问引导(仅欢迎语时)
  final bool showQuickAsk;
  final void Function(String question)? onQuickAsk;

  /// 由页面定时器每 8 秒 +1,驱动快捷提问轮换
  final int quickAskOffset;

  /// 「试试这样问我」问题池:贴合购物搜索/比价/送礼等真实能力。
  static const quickAskPool = <String>[
    '有什么好用的保温杯',
    '降噪耳机怎么选',
    'iPhone 16 多少钱',
    '戴森吹风机参数怎么样',
    '200元以内的蓝牙耳机',
    '家用扫地机器人推荐',
    '便宜好用的蓝牙音箱',
    '空气炸锅哪个牌子好',
    '通勤双肩包怎么挑',
    '防晒霜怎么选不踩雷',
    '机械键盘入门推荐',
    '露营帐篷怎么选',
    '5000元左右的手机',
    '电动牙刷值得买吗',
  ];

  const _MessageBubble({
    required this.item,
    required this.onProductTap,
    required this.onViewMore,
    this.quickAskOffset = 0,
    this.showQuickAsk = false,
    this.onQuickAsk,
  });

  /// 性价比加权综合分排序（参考 GitHub 加权推荐算法思路）：
  /// 价格 45% + 月销量 30% + 折扣力度 25%，每个维度在本批次内 min-max 归一化到 0~1。
  /// 无评分字段，第三维用「券额/原价」的折扣力度替代，导购场景更贴合。
  /// 价格越低、销量越高、折扣越大得分越高；某维度全体相同(极差0)记满分避免误伤。
  List<AiProductCard> _rankByValue(List<AiProductCard> cards) {
    if (cards.length < 2) return cards;
    double priceMin = double.infinity, priceMax = 0;
    int salesMin = 1 << 30, salesMax = 0;
    for (final c in cards) {
      if (c.price > 0) {
        if (c.price < priceMin) priceMin = c.price;
        if (c.price > priceMax) priceMax = c.price;
      }
      if (c.monthSales < salesMin) salesMin = c.monthSales;
      if (c.monthSales > salesMax) salesMax = c.monthSales;
    }
    final priceSpan = priceMax - priceMin;
    final salesSpan = (salesMax - salesMin).toDouble();

    double norm(double v, double min, double span, bool lowerBetter) {
      if (span <= 0) return 1.0;
      double t = (v - min) / span;
      if (t < 0) t = 0;
      if (t > 1) t = 1;
      return lowerBetter ? 1.0 - t : t;
    }

    double score(AiProductCard c) {
      final priceScore =
          c.price > 0 ? norm(c.price, priceMin, priceSpan, true) : 0.0;
      final salesScore =
          norm(c.monthSales.toDouble(), salesMin.toDouble(), salesSpan, false);
      double discount = 0;
      if (c.originalPrice > 0) {
        discount = c.couponPrice / c.originalPrice;
        if (discount < 0) discount = 0;
        if (discount > 1) discount = 1;
      }
      return priceScore * 0.45 + salesScore * 0.30 + discount * 0.25;
    }

    // 淘宝/天猫商品排在最前,其它平台(京东/拼多多/唯品会)随后;
    // 同一平台内仍按性价比综合分降序。
    int platformRank(AiProductCard c) =>
        (c.platform == 'taobao' || c.source == 'dtk') ? 0 : 1;
    return List<AiProductCard>.from(cards)
      ..sort((a, b) {
        final byPlatform = platformRank(a).compareTo(platformRank(b));
        if (byPlatform != 0) return byPlatform;
        return score(b).compareTo(score(a));
      });
  }

  /// 按性价比综合分取前15条,超出部分用引导卡片跳搜索页看全部
  List<Widget> _buildProducts(BuildContext context) {
    final sorted = _rankByValue(item.products);
    final shown = sorted.length > 15 ? sorted.sublist(0, 15) : sorted;
    final widgets = <Widget>[
      for (final p in shown)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _ProductCard(card: p, onTap: () => onProductTap(p)),
        ),
    ];
    if (sorted.length > 15) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _ViewMoreCard(
            total: sorted.length,
            onTap: () => onViewMore(item.keyword),
          ),
        ),
      );
    }
    return widgets;
  }

  /// 快捷提问引导:贴合后端真实能力(购物搜索/比价/送礼),点一下即发送。
  /// 每 8 秒从问题池轮换一组(5 条),淡入淡出切换,长期停留也不会一成不变。
  Widget _buildQuickAsk() {
    const take = 5;
    final pool = _MessageBubble.quickAskPool;
    final start = quickAskOffset % pool.length;
    final questions = <String>[
      for (var i = 0; i < take; i++) pool[(start + i) % pool.length],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.auto_awesome, size: 12, color: Color(0xFF8E75EA)),
            SizedBox(width: 4),
            Text(
              '试试这样问我',
              style: TextStyle(fontSize: 11, color: Color(0xFF9C93B8)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 450),
          transitionBuilder: (child, anim) => FadeTransition(
            opacity: anim,
            child: child,
          ),
          child: Wrap(
            // key 随轮换变化,触发 AnimatedSwitcher 切换动画
            key: ValueKey<int>(quickAskOffset),
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final q in questions)
                Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    onTap: () => onQuickAsk?.call(q),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                            color: const Color(0xFFFFC7D2), width: 1),
                      ),
                      child: Text(
                        q,
                        style: const TextStyle(
                            fontSize: 12, color: Color(0xFFE0526C)),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// 海纳跨平台比价卡片列表:图片 + 标题 + 到手价 + 平台 + 历史价标签 + 购买建议 + 多平台报价
  List<Widget> _buildCompareCards(BuildContext context) {
    final theme = Theme.of(context);
    return item.compareCards.map((card) {
      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFF0E9F7), width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius:
                      const BorderRadius.horizontal(left: Radius.circular(12)),
                  child: card.image.isNotEmpty
                      ? Image.network(
                          // 海纳商品图走自有后端代理,绕过跨域/防盗链
                          buildImgProxyUrl(card.image),
                          width: 88,
                          height: 88,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                              width: 88,
                              height: 88,
                              color: Colors.grey.shade100))
                      : Container(
                          width: 88, height: 88, color: Colors.grey.shade100),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (card.mall.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFECEE),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(card.mall,
                                style: const TextStyle(
                                    fontSize: 10, color: Color(0xFFE23C3C))),
                          ),
                        const SizedBox(height: 4),
                        Text(card.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF333333),
                                fontWeight: FontWeight.w500)),
                        const SizedBox(height: 4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            const Text('¥',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFFFF2B22),
                                    fontWeight: FontWeight.bold)),
                            Text(
                              card.price > 0
                                  ? card.price.toStringAsFixed(2)
                                  : '--',
                              style: const TextStyle(
                                  fontSize: 18,
                                  color: Color(0xFFFF2B22),
                                  fontWeight: FontWeight.w800),
                            ),
                            if (card.originalPrice > card.price) ...[
                              const SizedBox(width: 6),
                              Text('¥${card.originalPrice.toStringAsFixed(0)}',
                                  style: const TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey,
                                      decoration: TextDecoration.lineThrough)),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            // 历史价标签(常卖价/历史最低/30天最低)
            if (card.priceTags.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
                child: Wrap(
                  spacing: 6,
                  children: card.priceTags.map((t) {
                    return Text(
                      '${t.title} ${t.price}',
                      style: const TextStyle(
                          fontSize: 10, color: Color(0xFF8A7FA8)),
                    );
                  }).toList(),
                ),
              ),
            // 购买建议(基于历史价判断)
            if (card.buyAdvice.isNotEmpty)
              Container(
                margin: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF6E8),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(card.buyAdvice,
                    style: const TextStyle(
                        fontSize: 11, color: Color(0xFFC4701B))),
              ),
            // 优惠说明(真人验证的购买步骤)
            if (card.content.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
                child: Text(card.content,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 11, color: Color(0xFF666666), height: 1.4)),
              ),
            // 多平台报价对比
            if (card.platforms.length > 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('同款各平台报价',
                        style: TextStyle(
                            fontSize: 10,
                            color: Color(0xFF999999),
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    ...card.platforms.map((p) => Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Row(
                            children: [
                              SizedBox(
                                  width: 62,
                                  child: Text(p.mall,
                                      style: const TextStyle(
                                          fontSize: 10,
                                          color: Color(0xFF555555)),
                                      overflow: TextOverflow.ellipsis)),
                              Text('¥${p.price.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFFE23C3C),
                                      fontWeight: FontWeight.w600)),
                            ],
                          ),
                        )),
                  ],
                ),
              ),
            // 查看好价详情
            if (card.detailUrl.isNotEmpty || card.directLink.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                child: GestureDetector(
                  onTap: () => _openCompareLink(card),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [
                        Color(0xFFFF7A59),
                        Color(0xFFFF3D5A),
                      ]),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Center(
                      child: Text('找我的优惠',
                          style: TextStyle(
                              fontSize: 11,
                              color: Colors.white,
                              fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    }).toList();
  }

  Future<void> _openCompareLink(HainaPriceCard card) async {
    final url = card.directLink.isNotEmpty ? card.directLink : card.detailUrl;
    // 佣金保障核心:只有「绑定了用户自己 PID」的推广链接才直接打开。
    // 海纳返回的 union-click.jd.com/jdc 是海纳自己的联盟加密链接,转不成用户的,
    // 绝不能打开(佣金归海纳)。原始商品链接(item.jd.com/淘宝/拼多多)才有机会转。
    final isOriginalProduct = url.contains('item.jd.com') ||
        url.contains('yangkeduo.com') ||
        url.contains('pinduoduo.com') ||
        url.contains('taobao.com') ||
        url.contains('tmall.com');
    if (isOriginalProduct) {
      final result = await convertCrossPlatformLinkResult(url);
      final boundToMe = result.pid.isNotEmpty &&
          result.via != 'original' &&
          result.url.isNotEmpty;
      if (boundToMe) {
        // 转链成功,链接里嵌的是用户自己的 PID -> 佣金是用户的
        try {
          final uri = Uri.parse(result.url);
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          }
        } catch (_) {}
        return;
      }
    }
    // 转不成用户的PID(或本就是海纳联盟链接) -> 用商品标题跳用户自己的联盟搜索页,
    // 搜索页走大淘客+好单库,商品全部是用户库内的,点击走用户转链 -> 佣金100%归用户。
    final kw = card.title.isNotEmpty ? card.title : item.keyword;
    if (kw.isNotEmpty) onViewMore(kw);
  }

  /// 选购攻略文章卡(海纳内容检索 Pro):标题 + 来源 + 摘要,点击看全文
  List<Widget> _buildGuideCards(BuildContext context) {
    return item.guideCards.map((card) {
      return Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFF0E9F7), width: 1),
        ),
        child: GestureDetector(
          onTap: () => _openArticle(card.articleLink),
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.article_outlined,
                        size: 13, color: Color(0xFF6A4FE0)),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(card.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF333333),
                              fontWeight: FontWeight.w600,
                              height: 1.35)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(card.context,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 11, color: Color(0xFF666666), height: 1.45)),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      if (card.source.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF5F1FC),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(card.source,
                              style: const TextStyle(
                                  fontSize: 10, color: Color(0xFF6A4FE0))),
                        ),
                      const Spacer(),
                      const Text('看全文 ›',
                          style: TextStyle(
                              fontSize: 10, color: Color(0xFF999999))),
                      const SizedBox(width: 8),
                      // 佣金入口:用清洗后的商品关键词跳用户自己的联盟搜索页,
                      // 走大淘客+好单库,商品全在用户库内 -> 佣金 100% 归用户。
                      GestureDetector(
                        onTap: () {
                          final kw = item.keyword.isNotEmpty
                              ? item.keyword
                              : card.title;
                          if (kw.isNotEmpty) onViewMore(kw);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(colors: [
                              Color(0xFFFF7A59),
                              Color(0xFFFF3D5A),
                            ]),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text('找同款 · 我的优惠',
                              style: TextStyle(
                                  fontSize: 10,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }).toList();
  }

  Future<void> _openArticle(String url) async {
    if (url.isEmpty) return;
    try {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (_) {}
  }

  /// 商品百科卡(海纳商品信息):简介 + 规格参数 + 用户口碑
  Widget _buildInfoCard(BuildContext context) {
    final info = item.infoCard;
    if (info == null) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFF0E9F7), width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (info.entityName.isNotEmpty)
              Text(info.entityName,
                  style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF333333),
                      fontWeight: FontWeight.w700)),
            if (info.brand.isNotEmpty || info.domain.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  [info.brand, info.domain]
                      .where((s) => s.isNotEmpty)
                      .join(' · '),
                  style:
                      const TextStyle(fontSize: 10, color: Color(0xFF999999)),
                ),
              ),
            if (info.description.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(info.description,
                  maxLines: 5,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 11, color: Color(0xFF555555), height: 1.5)),
            ],
            if (info.parameters.isNotEmpty) ...[
              const SizedBox(height: 10),
              const _CardSectionTitle('规格参数'),
              const SizedBox(height: 5),
              ...info.parameters.map((p) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 72,
                          child: Text(p.key,
                              style: const TextStyle(
                                  fontSize: 10, color: Color(0xFF999999))),
                        ),
                        Expanded(
                          child: Text(p.value,
                              style: const TextStyle(
                                  fontSize: 10, color: Color(0xFF444444))),
                        ),
                      ],
                    ),
                  )),
            ],
            if (info.comments.isNotEmpty) ...[
              const SizedBox(height: 10),
              const _CardSectionTitle('用户口碑'),
              const SizedBox(height: 5),
              ...info.comments.map((c) {
                final isGood = c.attributeName.contains('优') ||
                    c.attributeName.contains('赞');
                final color =
                    isGood ? const Color(0xFF2E9E5B) : const Color(0xFFE26A3C);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                              isGood
                                  ? Icons.thumb_up_alt_outlined
                                  : Icons.thumb_down_alt_outlined,
                              size: 12,
                              color: color),
                          const SizedBox(width: 4),
                          Text('${c.attributeName}：${c.attributeValue}',
                              style: TextStyle(
                                  fontSize: 10,
                                  color: color,
                                  fontWeight: FontWeight.w600)),
                        ],
                      ),
                      if (c.quotes.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 3, left: 16),
                          child: Text('“${c.quotes.first}”',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 10,
                                  color: Color(0xFF888888),
                                  fontStyle: FontStyle.italic)),
                        ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isUser = item.role == 'user';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (!isUser) const _Avatar(isUser: false),
          if (!isUser) const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment:
                  isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: BoxDecoration(
                    color: isUser ? const Color(0xFF6A4FE0) : Colors.white,
                    border: isUser
                        ? null
                        : Border.all(color: const Color(0xFFE8E3F5), width: 1),
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(16),
                      topRight: const Radius.circular(16),
                      bottomLeft: Radius.circular(isUser ? 16 : 5),
                      bottomRight: Radius.circular(isUser ? 5 : 16),
                    ),
                  ),
                  child: Text(
                    item.text,
                    style: TextStyle(
                      color: isUser ? Colors.white : const Color(0xFF333333),
                      fontSize: 14,
                      height: 1.45,
                    ),
                  ),
                ),
                if (showQuickAsk && onQuickAsk != null) ...[
                  const SizedBox(height: 12),
                  _buildQuickAsk(),
                ],
                if (item.products.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  ..._buildProducts(context),
                ],
                if (item.compareCards.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: 280,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: _buildCompareCards(context),
                    ),
                  ),
                ],
                if (item.guideCards.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: 300,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: _buildGuideCards(context),
                    ),
                  ),
                ],
                if (item.infoCard != null) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: 300,
                    child: _buildInfoCard(context),
                  ),
                ],
                if (item.imageProducts.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: 300,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: item.imageProducts
                          .map((p) => _buildImageProductCard(p))
                          .toList(),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (isUser) const SizedBox(width: 8),
          if (isUser) const _Avatar(isUser: true),
        ],
      ),
    );
  }

  /// 图搜结果卡:点击用商品标题跳搜索页(搜索页走用户自己的联盟,佣金归属用户)
  Widget _buildImageProductCard(HainaImageProduct p) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFF0E9F7), width: 1),
      ),
      child: GestureDetector(
        onTap: () {
          final kw = p.title.isNotEmpty ? p.title : item.keyword;
          if (kw.isNotEmpty) onViewMore(kw);
        },
        behavior: HitTestBehavior.opaque,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius:
                  const BorderRadius.horizontal(left: Radius.circular(10)),
              child: p.image.isNotEmpty
                  ? Image.network(
                      buildImgProxyUrl(p.image),
                      width: 70,
                      height: 70,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                          width: 70, height: 70, color: Colors.grey.shade100),
                    )
                  : Container(
                      width: 70, height: 70, color: Colors.grey.shade100),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(9, 8, 9, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF333333),
                            fontWeight: FontWeight.w500)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (p.brand.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFECEE),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(p.brand,
                                style: const TextStyle(
                                    fontSize: 9, color: Color(0xFFE23C3C))),
                          ),
                        const Spacer(),
                        const Text('找我的优惠 ›',
                            style: TextStyle(
                                fontSize: 10, color: Color(0xFFFF3B30))),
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

/// 百科卡内部小标题
class _CardSectionTitle extends StatelessWidget {
  final String text;
  const _CardSectionTitle(this.text);
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 3,
          height: 12,
          decoration: BoxDecoration(
            color: const Color(0xFF6A4FE0),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Text(text,
            style: const TextStyle(
                fontSize: 11,
                color: Color(0xFF333333),
                fontWeight: FontWeight.w700)),
      ],
    );
  }
}

/// 省钱管家动态形象:粉象生活同款 80 帧序列帧(30fps)循环播放。
/// 透明 WebP 逐帧切换,gaplessPlayback 避免帧间白闪;第一帧显示后即开始预缓存。
class _AnimatedSavingsGirl extends StatefulWidget {
  final double height;
  const _AnimatedSavingsGirl({required this.height});

  @override
  State<_AnimatedSavingsGirl> createState() => _AnimatedSavingsGirlState();
}

class _AnimatedSavingsGirlState extends State<_AnimatedSavingsGirl>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    // 粉象生活同款形象:戴眼镜/贝雷帽、双手抱计算器的省钱管家。
    // 静态透明图 + 轻微上下浮动,保持"动态"观感但动作内容对齐参考图。
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final offset = (1 - _ctrl.value) * 5.0; // 0~5px 轻微浮动
        return Transform.translate(
          offset: Offset(0, offset),
          child: Image.asset(
            'assets/icons/ai_savings_girl_calc.png',
            height: widget.height,
            fit: BoxFit.contain,
            alignment: Alignment.bottomRight,
          ),
        );
      },
    );
  }
}

/// 气泡框:圆角矩形 + 右侧指向头像的小尖角
class _BubblePainter extends CustomPainter {
  final Color color;
  const _BubblePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final rrect = RRect.fromLTRBR(0.6, 0.6, size.width - 12, size.height - 0.6,
        const Radius.circular(16));
    canvas.drawRRect(rrect, paint);
    // 右侧小尖角
    final path = Path()
      ..moveTo(size.width - 12, size.height * 0.32)
      ..lineTo(size.width - 1, size.height * 0.46)
      ..lineTo(size.width - 12, size.height * 0.6);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _BubblePainter old) => old.color != color;
}

class _Avatar extends StatelessWidget {
  final bool isUser;
  const _Avatar({required this.isUser});

  @override
  Widget build(BuildContext context) {
    if (isUser) {
      return CircleAvatar(
        radius: 16,
        backgroundColor: Colors.grey.shade300,
        child: const Icon(Icons.person, size: 18, color: Colors.grey),
      );
    }
    // AI 头像:复用悬浮球同款纯圆形动态头像(去弧线版)
    return SizedBox(
      width: 34,
      height: 34,
      child: Image.asset(
        'assets/icons/ai_float_avatar.gif',
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) =>
            const AiBotIcon(size: 24, main: Color(0xFF6A4FE0)),
      ),
    );
  }
}

/// 商品超过15条时的引导卡片:点击跳到搜索页查看全部
class _ViewMoreCard extends StatelessWidget {
  final int total;
  final VoidCallback onTap;
  const _ViewMoreCard({required this.total, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE8E3F5), width: 1),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '查看全部 $total 款相关好物',
              style: const TextStyle(fontSize: 13, color: Color(0xFF6A4FE0)),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, size: 16, color: Color(0xFF6A4FE0)),
          ],
        ),
      ),
    );
  }
}

class _ProductCard extends StatefulWidget {
  final AiProductCard card;
  final VoidCallback onTap;
  const _ProductCard({required this.card, required this.onTap});

  @override
  State<_ProductCard> createState() => _ProductCardState();
}

/// 历史价结论标签(异步加载后填入,查不到则不显示,遵循"只说查得到的")
class _PriceVerdict {
  final String text;
  final Color color;
  final Color bg;
  const _PriceVerdict(this.text, this.color, this.bg);
}

class _ProductCardState extends State<_ProductCard> {
  /// 内存缓存:同一商品只查一次历史价,避免滚动重建时重复请求
  static final Map<String, _PriceVerdict?> _verdictCache = {};

  _PriceVerdict? _verdict;

  @override
  void initState() {
    super.initState();
    _loadVerdict();
  }

  @override
  void didUpdateWidget(covariant _ProductCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.card.dtkId != widget.card.dtkId ||
        oldWidget.card.goodsId != widget.card.goodsId) {
      _verdict = null;
      _loadVerdict();
    }
  }

  String get _cacheKey => widget.card.dtkId > 0
      ? 'dtk_${widget.card.dtkId}'
      : 'gid_${widget.card.goodsId}';

  /// 依据当前券后价与历史最低/最高价给出结论:
  /// 近期低位 / 价格偏高 / 接近低位;历史点不足(<2)则不显示。
  _PriceVerdict? _judge(PriceHistory h, double currentPrice) {
    if (!h.hasData) return null; // 历史点不足,不臆测
    final min = h.minPrice;
    final max = h.maxPrice;
    if (min <= 0) return null;
    final cur = currentPrice > 0 ? currentPrice : h.currentPrice;
    if (cur <= 0) return null;
    if (h.isLowest || cur <= min * 1.02) {
      return const _PriceVerdict('近期低价', Color(0xFFE65100), Color(0xFFFFF0E0));
    }
    if (cur >= max * 0.95 && max > min * 1.1) {
      return const _PriceVerdict('价格偏高', Color(0xFFC62828), Color(0xFFFFEBEE));
    }
    if (cur <= min * 1.1) {
      return const _PriceVerdict('接近低位', Color(0xFF2E7D32), Color(0xFFE8F5E9));
    }
    return null; // 处于中间区间,不给模糊结论
  }

  Future<void> _loadVerdict() async {
    final card = widget.card;
    if (card.dtkId <= 0 && card.goodsId.isEmpty) {
      return;
    }
    final key = _cacheKey;
    if (_verdictCache.containsKey(key)) {
      if (mounted) {
        setState(() {
          _verdict = _verdictCache[key];
        });
      }
      return;
    }
    final h = await PriceHistoryApi.query(
      card.goodsId,
      dtkId: card.dtkId,
      platform: card.platform,
    );
    final v = _judge(h, card.price);
    _verdictCache[key] = v;
    if (mounted) {
      setState(() {
        _verdict = v;
      });
    }
  }

  /// 基于商品真实数据生成一句种草文案(本地规则,不调 AI/不编造)。
  /// 优先突出折扣力度→大额券→销量→低价，拼成自然口吻的推荐理由。
  String _grassCopy(AiProductCard c) {
    final sale = c.monthSales;
    final saleText = sale >= 10000
        ? '${(sale / 10000).toStringAsFixed(1)}万+人已买'
        : sale >= 1000
            ? '${(sale / 1000).toStringAsFixed(1)}千人收藏'
            : sale > 0
                ? '$sale 人种草'
                : '';

    final discount =
        c.originalPrice > 0 && c.price > 0 ? c.price / c.originalPrice : 1.0;
    String lead;
    if (discount > 0 && discount <= 0.5) {
      lead = '${(discount * 10).toStringAsFixed(1)}折好价，闭眼入';
    } else if (c.couponPrice >= 20) {
      lead = '领券立减¥${c.couponPrice.toStringAsFixed(0)}，到手更划算';
    } else if (c.couponPrice > 0) {
      lead = '可领¥${c.couponPrice.toStringAsFixed(0)}券，先领再买';
    } else if (c.price > 0 && c.price < 100) {
      lead = '不到百元，性价比之选';
    } else {
      lead = '口碑好物，点开看看';
    }

    if (saleText.isNotEmpty) return '$lead · $saleText';
    return lead;
  }

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    return GestureDetector(
      onTap: widget.onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE8E3F5), width: 1),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 64,
              height: 64,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: card.image.isEmpty
                          ? Container(
                              color: Colors.grey.shade200,
                              child: const Icon(Icons.image_not_supported),
                            )
                          : ExtendedImage.network(
                              card.image,
                              fit: BoxFit.cover,
                              cache: true,
                            ),
                    ),
                  ),
                  if (card.platform.isNotEmpty)
                    Positioned(
                      left: 0,
                      top: 0,
                      child: ProductPlatformBadge(card.platform),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    card.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, height: 1.3),
                  ),
                  const SizedBox(height: 4),
                  //种草文案(基于真实价格/销量数据生成)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Icon(Icons.auto_awesome,
                          size: 12, color: Color(0xFF8E75EA)),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          _grassCopy(card),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF8E75EA),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        '¥${card.price.toStringAsFixed(2)}',
                        style: const TextStyle(
                          color: Colors.red,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (card.couponPrice > 0) ...[
                        const SizedBox(width: 6),
                        Text(
                          '券¥${card.couponPrice.toStringAsFixed(0)}',
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 11,
                          ),
                        ),
                      ],
                      const Spacer(),
                      if (_verdict != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: _verdict!.bg,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            _verdict!.text,
                            style: TextStyle(
                              fontSize: 10,
                              color: _verdict!.color,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, size: 18, color: Colors.grey),
          ],
        ),
      ),
    );
  }
}
