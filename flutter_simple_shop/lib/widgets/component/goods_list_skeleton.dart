library;

import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

/// 商品列表首屏骨架屏。
///
/// 替代原来「页面中央一个小转圈」的首屏加载态：用与真实商品卡片结构一致的
/// shimmer 占位块，让用户在数据到达前就能看到列表布局，视觉上不再有空窗期。
/// 接入点：[CustomLoadingMoreWidget] 的 _FullScreenBusying，
/// 因此所有 loading_more_list 页面（首页瀑布流、疯抢榜、9.9、大额券等）自动生效。
///
/// 深色模式：骨架块底色跟随主题，避免深色页面出现刺眼的浅灰方块。
class GoodsListSkeleton extends StatelessWidget {
  /// 骨架卡片数量（2 列布局下 6 张约铺满一屏，再多只是浪费绘制）
  final int count;

  const GoodsListSkeleton({super.key, this.count = 6});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = dark ? const Color(0xFF262626) : const Color(0xFFECECEC);
    final highlight = dark ? const Color(0xFF363636) : const Color(0xFFF8F8F8);

    return Shimmer.fromColors(
      baseColor: base,
      highlightColor: highlight,
      period: const Duration(milliseconds: 1200),
      child: SingleChildScrollView(
        // 外层是 SliverFillRemaining，骨架不需要自己接管滚动手势
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 顶部横幅/榜单头占位
            _block(height: 84, radius: 12),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth >= 600 ? 3 : 2;
                final spacing = 10.0;
                final width =
                    (constraints.maxWidth - spacing * (cols - 1)) / cols;
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing + 6,
                  children: List.generate(
                    count,
                    (_) => SizedBox(width: width, child: const _CardSkeleton()),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  /// 单块灰色占位（Shimmer 会给所有子块统一上高光动画）
  static Widget _block({
    required double height,
    double? width,
    double radius = 6,
  }) =>
      Container(
        height: height,
        width: width,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(radius),
        ),
      );
}

/// 单张商品卡骨架：方形主图 + 两行标题 + 价格行 + 标签行
class _CardSkeleton extends StatelessWidget {
  const _CardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 1,
          // AspectRatio 已给出确定高度，这里只负责铺满并画圆角
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
        const SizedBox(height: 8),
        GoodsListSkeleton._block(height: 13),
        const SizedBox(height: 5),
        GoodsListSkeleton._block(height: 13, radius: 4),
        const SizedBox(height: 8),
        Row(
          children: [
            GoodsListSkeleton._block(height: 16, width: 46, radius: 4),
            const SizedBox(width: 6),
            GoodsListSkeleton._block(height: 12, width: 32, radius: 4),
          ],
        ),
        const SizedBox(height: 7),
        GoodsListSkeleton._block(height: 18, radius: 4),
      ],
    );
  }
}
