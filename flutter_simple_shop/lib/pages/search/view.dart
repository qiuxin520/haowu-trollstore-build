part of '../index.dart';

/// 搜索入口页(视觉参考 super_search.html「全网搜」)
/// 红色主题 + 顶部banner + 白色搜索框 + 热词胶囊 + 平台tab + 搜索发现 + 实时热搜。
/// 数据接口保持不变:热词走 MySearchKeyWordApi,榜单走 Suggest。
class SearchPage extends ConsumerStatefulWidget {
  final String initSearchKeyWord; // 初始化搜索关键字
  final String
      initPlatformKey; // 初始平台 tab(对应 kSuperPlatformTabs.key,如 jd/pdd;空=综合)

  const SearchPage(
      {super.key, this.initSearchKeyWord = '', this.initPlatformKey = ''});

  @override
  SearchPageState createState() => SearchPageState();
}

class SearchPageState extends ConsumerState<SearchPage> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  /// 热词列表(复用原 MySearchKeyWordApi)
  List<String> _hotKeys = const [];
  /// 当前平台 tab(0=综合,空过滤)
  int _activePlatform = 0;

  @override
  void initState() {
    super.initState();
    if (widget.initSearchKeyWord.isNotEmpty) {
      _controller.text = widget.initSearchKeyWord;
    }
    // 从平台频道(京东/拼多多)搜索入口进来时,默认选中对应平台 tab
    if (widget.initPlatformKey.isNotEmpty) {
      final idx = kSuperPlatformTabs
          .indexWhere((t) => t.key == widget.initPlatformKey);
      if (idx >= 0) _activePlatform = idx;
    }
    //从首页搜索框进来直接弹输入法:TextField 已 autofocus,
    //这里再 postFrame 兜底请求一次焦点(部分机型首帧 autofocus 不生效)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
    _loadHotKeys();
  }

  Future<void> _loadHotKeys() async {
    try {
      final result = await MySearchKeyWordApi()
          .request(const RequestParams(showDefaultLoading: false));
      if (mounted && result.isNotEmpty) {
        setState(() => _hotKeys = result.take(10).toList());
      }
    } catch (_) {}
  }

  ///粘贴/输入淘口令或淘系链接时自动识别的防抖计时器
  Timer? _detectDebounce;

  @override
  void dispose() {
    _detectDebounce?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  ///Web 端无法静默读剪贴板:用户把淘口令粘贴/输入到搜索框时自动识别弹商品卡片
  void _onInputChanged(String value) {
    _detectDebounce?.cancel();
    final text = value.trim();
    if (text.isEmpty || !ClipboardRecognizer.looksLikeTaobaoContent(text)) {
      return;
    }
    _detectDebounce = Timer(const Duration(milliseconds: 600), () {
      if (mounted) ClipboardRecognizer.detectFromText(context, text);
    });
  }

  void _doSearch(String keyword) async {
    final key = keyword.trim();
    if (key.isEmpty) return;
    _focusNode.unfocus();
    // 平台 tab 作为初始筛选带入结果页(对接仍是原 SearchRepository)
    final platformKey = kSuperPlatformTabs[_activePlatform].key;
    if (!mounted) return;
    await context.navToWidget(
        to: SearchListIndex(value: key, platform: platformKey));
    // 从结果页返回后清空搜索框,避免残留上次的搜索词
    if (mounted) _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    //红底页面:状态栏白色图标 + 顶部 SafeArea,避免被状态栏裁切/图标看不清
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: _ssRed,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: _ssRed,
        body: SafeArea(
          top: true,
          bottom: false,
          child: Stack(
            children: [
              SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SuperSearchHeader(
                      controller: _controller,
                      focusNode: _focusNode,
                      onSearch: _doSearch,
                      onInputChanged: _onInputChanged,
                      hotKeys: _hotKeys,
                      activePlatform: _activePlatform,
                      onPlatformChanged: (i) =>
                          setState(() => _activePlatform = i),
                      showBanner: true,
                      showBack: true,
                      showHotKeys: false,
                      autoFocus: true,
                      hint: '输入或者粘贴关键词 支持淘宝天猫京东拼多多',
                    ),
                    //内容区(橙红圆角底)
                    Container(
                      margin: const EdgeInsets.fromLTRB(10, 6, 10, 0),
                      padding: const EdgeInsets.only(top: 8),
                      decoration: BoxDecoration(
                        color: _ssOrange,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Column(
                        children: [
                          SearchKeyWorlds(),
                          SizedBox(height: 8),
                          Suggest(),
                        ],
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
  }
}
