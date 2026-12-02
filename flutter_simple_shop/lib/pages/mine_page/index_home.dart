part of '../index.dart';

///「我的」聚合页:顶部用户卡片 + 常用工具宫格(参考省钱玩家样式)
class MineIndexHome extends StatelessWidget {
  const MineIndexHome({super.key});

  static const String _avatarUrl =
      'https://520596.xyz/files/icons/cow_logo.png';

  @override
  Widget build(BuildContext context) {
    final entries = _buildTools(context);
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // 顶部用户卡片
          SliverToBoxAdapter(child: _buildHeader(context)),
          // 常用工具宫格
          SliverToBoxAdapter(
            child: Container(
              margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              decoration: BoxDecoration(
                color: context.isDarkModel
                    ? const Color(0xFF1E1E1E)
                    : Colors.white,
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '常用工具',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: context.isDarkModel
                              ? Colors.white
                              : const Color(0xFF1F2424),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: context.isDarkModel
                              ? const Color(0xFF123A40)
                              : const Color(0xFFDDF5F7),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'TOOLS',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: context.isDarkModel
                                ? const Color(0xFF6BC5D0)
                                : const Color(0xFF5BAFBA),
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Divider(
                      height: 1,
                      color: context.isDarkModel
                          ? const Color(0xFF333333)
                          : const Color(0xFFEEEEEE)),
                  const SizedBox(height: 14),
                  GridView.count(
                    crossAxisCount: 4,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 18,
                    crossAxisSpacing: 6,
                    children: [
                      for (final e in entries) _ToolCell(entry: e),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 顶部用户卡片:头像 + 昵称 + 标语(深色下用暗青渐变,保持品牌色系)
  Widget _buildHeader(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: context.isDarkModel
              ? const [Color(0xFF16343A), Color(0xFF0F2226)]
              : const [Color(0xFFEAF9FA), Color(0xFFF7FDFD)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          ClipOval(
            child: Image.network(
              _avatarUrl,
              width: 58,
              height: 58,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                width: 58,
                height: 58,
                color: context.isDarkModel
                    ? const Color(0xFF123A40)
                    : const Color(0xFFDDF5F7),
                child: Icon(Icons.shopping_bag,
                    size: 30,
                    color: context.isDarkModel
                        ? const Color(0xFF6BC5D0)
                        : const Color(0xFF5BAFBA)),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '好物安利',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: context.isDarkModel
                        ? Colors.white
                        : const Color(0xFF1F2424),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '分享好物,一起省钱',
                  style: TextStyle(
                      fontSize: 12,
                      color: context.isDarkModel
                          ? const Color(0xFF9EAAAA)
                          : const Color(0xFF8A9696)),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: Colors.grey.shade400),
        ],
      ),
    );
  }

  List<_ToolEntry> _buildTools(BuildContext context) {
    return [
      _ToolEntry(
        label: '我的收藏',
        iconWidget: SvgPicture.asset('assets/svg/tool_favorite.svg',
            width: 26, height: 26),
        onTap: () => context.push(pagerUtil.myLikes.routername),
      ),
      _ToolEntry(
        label: '浏览足迹',
        iconWidget: SvgPicture.asset('assets/svg/tool_footprint.svg',
            width: 26, height: 26),
        onTap: () => context.push(pagerUtil.footprint.routername),
      ),
      _ToolEntry(
        label: '清理缓存',
        iconWidget: SvgPicture.asset('assets/svg/tool_clear_cache.svg',
            width: 26, height: 26),
        onTap: () => _clearAppCache(context),
      ),
      _ToolEntry(
        label: 'QQ群',
        iconWidget: SvgPicture.asset('assets/svg/tool_qq_group.svg',
            width: 26, height: 26),
        onTap: () => _openQQGroup(context),
      ),
    ];
  }

  ///打开QQ群:链接后台可配(/api/app-logo 的 qqGroupUrl),用 external 方式打开。
  ///iOS 直接浏览器打开官方加群页(点一次即响应),不尝试 mqq deeplink:
  ///Info.plist 未把 mqq/mqqapi 加入 LSApplicationQueriesSchemes,canLaunchUrl 必 false,
  ///会导致点击无反应、要连点好几下。Android 无此限制,仍优先 deeplink 拉起QQ。
  static const _defaultQQUrl = 'https://qm.qq.com/q/cj1FFfJFtK';

  Future<void> _openQQGroup(BuildContext context) async {
    String url = _defaultQQUrl;
    try {
      final cfg = await MyNewApiByAppLogo.loadConfig();
      if (cfg.qqGroupUrl.trim().isNotEmpty) url = cfg.qqGroupUrl.trim();
    } catch (_) {}
    //iOS 没配 mqq scheme 白名单,deeplink 必失败且要点好多下,直接浏览器打开
    final isIOS = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    //其它平台尝试从链接里解析群号,能解析则优先用加群deeplink直接拉起QQ
    var opened = false;
    final groupCode = isIOS ? '' : _parseQQGroupCode(url);
    if (groupCode.isNotEmpty) {
      final deeplinks = [
        'mqqapi://card/show_pslcard?src_type=internal&version=1&uin=$groupCode&card_type=group&source=external',
        'mqq://card/show_pslcard?src_type=internal&version=1&uin=$groupCode&card_type=group',
      ];
      for (final link in deeplinks) {
        try {
          final uri = Uri.parse(link);
          if (await canLaunchUrl(uri)) {
            opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
            if (opened) break;
          }
        } catch (_) {}
      }
    }
    if (!opened) {
      final web = Uri.tryParse(url) ?? Uri.parse(_defaultQQUrl);
      if (!await launchUrl(web, mode: LaunchMode.externalApplication)) {
        if (context.mounted) {
          context.push(
              '/webview?title=${Uri.encodeComponent('QQ群')}&url=${Uri.encodeComponent(url)}');
        }
      }
    }
  }

  ///从QQ群链接解析群号:支持纯数字、?k=群号、groupCode字段、jq.qq.com短链
  String _parseQQGroupCode(String url) {
    //纯数字群号
    if (RegExp(r'^\d{6,12}$').hasMatch(url.trim())) return url.trim();
    //常见query参数
    final uri = Uri.tryParse(url);
    if (uri != null) {
      for (final k in ['k', 'groupCode', 'group_code', 'uin', 'gc']) {
        final v = uri.queryParameters[k];
        if (v != null && RegExp(r'^\d{6,12}$').hasMatch(v)) return v;
      }
    }
    //路径里的数字(如 /1027579008)
    final m = RegExp(r'/(\d{6,12})(?:[^0-9]|$)').firstMatch(url);
    if (m != null) return m.group(1)!;
    return '';
  }

  ///清除APP缓存:先展示当前图片缓存大小,确认后清内存+磁盘缓存
  Future<void> _clearAppCache(BuildContext context) async {
    var size = 0;
    try {
      size = await getCachedSizeBytes();
    } catch (_) {}
    final sizeText = size > 0
        ? '当前图片缓存约 ${(size / 1024 / 1024).toStringAsFixed(1)} MB'
        : '当前缓存占用很小';
    showConfirmDialog(context, '将清除APP的图片等缓存数据（不影响收藏、账号和数据）。\n$sizeText,确定清除吗?', () async {
      try {
        clearMemoryImageCache();
      } catch (_) {}
      try {
        await clearDiskCachedImages();
      } catch (_) {}
      SmartDialog.showToast('缓存已清除');
    });
  }

}

/// 单个工具入口:淡青圆底图标 + 标题
class _ToolEntry {
  final String label;
  final IconData? icon;
  final Widget? iconWidget;
  final VoidCallback onTap;

  const _ToolEntry({
    required this.label,
    this.icon,
    this.iconWidget,
    required this.onTap,
  });
}

class _ToolCell extends StatelessWidget {
  final _ToolEntry entry;

  const _ToolCell({required this.entry});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: entry.onTap,
      borderRadius: BorderRadius.circular(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: entry.iconWidget ??
                  Icon(entry.icon ?? Icons.apps,
                      size: 26,
                      color: context.isDarkModel
                          ? const Color(0xFFB8C2C2)
                          : const Color(0xFF2E3B3B)),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            entry.label,
            maxLines: 1,
            style: TextStyle(
                fontSize: 12,
                color: context.isDarkModel
                    ? const Color(0xFFB8C2C2)
                    : const Color(0xFF3A4444)),
          ),
        ],
      ),
    );
  }
}
