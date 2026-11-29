import 'package:dd_js_util/dd_js_util.dart';
import 'package:flutter/material.dart';

import '../pages/index.dart' as pages;

/// 平台频道页头部(还原参考站 hdkcmsc88 inside-page/home 的原生版):
/// 白底 + 返回箭头 + 平台logo(图+字) + 灰色下拉箭头 + 灰色圆角搜索框
/// 点击搜索框 -> 现有 SearchPage(会直接弹输入法)。
class PlatformChannelHeader extends StatelessWidget {
  final String logoAsset;

  /// 下拉箭头点击(切换平台);不传则无动作
  final VoidCallback? onDropdown;

  /// 搜索页初始平台 tab key('jd'/'pdd'),空=综合
  final String platformKey;

  const PlatformChannelHeader({
    super.key,
    required this.logoAsset,
    this.onDropdown,
    this.platformKey = '',
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      color: dark ? const Color(0xFF1D1D1D) : Colors.white,
      padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top),
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            // 返回箭头
            SizedBox(
              width: 42,
              height: 48,
              child: Center(
                child: IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: Icon(Icons.arrow_back_ios_new,
                      size: 20,
                      color: dark ? Colors.white70 : const Color(0xFF222222)),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ),
            // 平台logo(参考站原图:红底图标+平台名)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onDropdown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(logoAsset,
                      height: 22,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const SizedBox(width: 60)),
                  const SizedBox(width: 2),
                  Icon(Icons.arrow_drop_down,
                      size: 16,
                      color: dark ? Colors.white54 : Colors.grey.shade500),
                ],
              ),
            ),
            const SizedBox(width: 10),
            // 搜索框
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => context.navToWidget(
                    to: pages.SearchPage(initPlatformKey: platformKey)),
                child: Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: dark ? const Color(0xFF2C2C2C) : const Color(0xFFF2F2F4),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.search,
                          size: 18,
                          color: dark ? Colors.white54 : Colors.grey.shade500),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '输入关键词或粘贴商品标题',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: dark ? Colors.white54 : Colors.grey.shade500,
                            height: 1.0,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}
