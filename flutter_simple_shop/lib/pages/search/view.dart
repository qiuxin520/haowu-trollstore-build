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
  /// 搜索联想词(输入时实时拉取,空/未聚焦时不显示)
  List<String> _suggestions = const [];
  Timer? _suggestDebounce;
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
    _suggestDebounce?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  ///Web 端无法静默读剪贴板:用户把淘口令粘贴/输入到搜索框时自动识别弹商品卡片
  ///同时按输入词拉取联想词(防抖),淘口令/链接不拉联想。
  void _onInputChanged(String value) {
    _detectDebounce?.cancel();
    _suggestDebounce?.cancel();
    final text = value.trim();
    //淘口令/链接:只做识别,不拉联想
    if (ClipboardRecognizer.looksLikeTaobaoContent(text)) {
      if (mounted && _suggestions.isNotEmpty) setState(() => _suggestions = const []);
      if (text.isEmpty) return;
      _detectDebounce = Timer(const Duration(milliseconds: 600), () {
        if (mounted) ClipboardRecognizer.detectFromText(context, text);
      });
      return;
    }
    //普通关键词:防抖拉联想词
    if (text.isEmpty) {
      if (mounted && _suggestions.isNotEmpty) setState(() => _suggestions = const []);
      return;
    }
    _suggestDebounce = Timer(const Duration(milliseconds: 350), () async {
      try {
        final list = await MySearchSuggestionApi().request(R(
          showDefaultLoading: false,
          showErrorMsg: false,
          data: {'keyword': text},
        ));
        if (mounted && _controller.text.trim() == text) {
          setState(() => _suggestions = list.take(10).toList());
        }
      } catch (_) {
        //联想失败:静默,不影响搜索
      }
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
                      showBanner: false,
                      showBack: true,
                      showHotKeys: false,
                      autoFocus: true,
                      hint: '输入或者粘贴关键词 支持淘宝天猫京东拼多多',
                    ),
                    //联想词下拉(有输入+联想词时显示,覆盖在内容区上方)
                    if (_suggestions.isNotEmpty)
                      Container(
                        margin: const EdgeInsets.fromLTRB(12, 2, 12, 0),
                        decoration: BoxDecoration(
                          color: context.isDarkModel
                              ? const Color(0xFF242631)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: _suggestions
                              .map((w) => InkWell(
                                    onTap: () {
                                      _controller.text = w;
                                      _doSearch(w);
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 14, vertical: 11),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.search,
                                              size: 15,
                                              color: Color(0xFFAAAAAA)),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(w,
                                                style: const TextStyle(
                                                    fontSize: 14,
                                                    color: Color(0xFF333333))),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ))
                              .toList(),
                        ),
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
