import 'package:dd_js_util/dd_js_util.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:loading_more_list_library_fast/model/status.dart';

import '../../index.dart';
import '../component/goods_list_skeleton.dart';

///自定义加载中状态
class CustomLoadingMoreWidgetWithSliver extends StatelessWidget {
  final BuildContext context;
  final IndicatorStatusModel indicatorStatus;
  final VoidCallback? retry;
  final Widget? emptyChild;

  ///空态保留"暂时没有数据呢~"样式(用于收藏页等"空是正常状态"的页面);
  ///默认 false:空态展示可点的"重新加载"按钮,不再是无效的死按钮
  final bool legacyEmpty;

  const CustomLoadingMoreWidgetWithSliver(
    this.context,
    this.indicatorStatus, {
    super.key,
    this.retry,
    this.emptyChild,
    this.legacyEmpty = false,
  });

  @override
  Widget build(BuildContext context) {
    return CustomLoadingMoreWidget(
      context,
      indicatorStatus,
      isSliver: true,
      retry: retry,
      emptyChild: emptyChild,
      legacyEmpty: legacyEmpty,
    );
  }
}

///自定义Loadingmore 加载状态展示
class CustomLoadingMoreWidget extends StatelessWidget {
  final BuildContext context;
  final IndicatorStatusModel indicatorStatus;
  final bool isSliver;
  final VoidCallback? retry;
  final Widget? emptyChild;

  ///空态保留"暂时没有数据呢~"样式(用于收藏页等"空是正常状态"的页面);
  ///默认 false:空态展示可点的"重新加载"按钮,不再是无效的死按钮
  final bool legacyEmpty;

  const CustomLoadingMoreWidget(
    this.context,
    this.indicatorStatus, {
    super.key,
    this.isSliver = false,
    this.retry,
    this.emptyChild,
    this.legacyEmpty = false,
  });

  static CustomLoadingMoreWidget defaultWidget(
    BuildContext ctx,
    IndicatorStatusModel status,
  ) =>
      CustomLoadingMoreWidget(ctx, status);

  @override
  Widget build(BuildContext context) {
    return switch (indicatorStatus) {
      IndicatorStatusModelWithNone() => _Nothing(),
      IndicatorStatusModelWithEmpty() => isSliver
          ? SliverFillRemaining(
              child: _Empty(child: emptyChild, retry: retry, legacy: legacyEmpty))
          : _Empty(child: emptyChild, retry: retry, legacy: legacyEmpty),
      IndicatorStatusModelWithLoadingMoreBusying() => _LoadingMoreBusying(),
      IndicatorStatusModelWithFullScreenBusying() => isSliver
          ? SliverFillRemaining(child: _FullScreenBusying())
          : _FullScreenBusying(),
      IndicatorStatusModelWithError() => _Error(),
      IndicatorStatusModelWithFullScreenError(
        :final refreshBase,
        :final error
      ) =>
        isSliver
            ? SliverFillRemaining(
                child: _FullScreenError(
                  retry: refreshBase.errorRefresh,
                  error: error,
                ),
              )
            : _FullScreenError(
                retry: refreshBase.errorRefresh,
                error: error,
              ),
      IndicatorStatusModelWithNoMoreLoad() => Padding(
          padding: const EdgeInsets.all(8.0),
          child: Center(
            child: Text(
              '没有更多了',
              style:
                  context.textTheme.labelMedium?.copyWith(color: Colors.grey),
            ),
          ),
        ),
    };
  }
}

///全面模式下出现异常
class _FullScreenError extends StatelessWidget {
  final VoidCallback? retry;
  final Object? error;

  const _FullScreenError({this.retry, this.error});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.center,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 无网络卡通形象(来自省钱玩家)
            Image.asset(
              'assets/images/network_error.png',
              width: context.screenWidth * 0.34,
              fit: BoxFit.contain,
            ),
            const SizedBox(height: 16),
            const Text(
              '网络貌似不佳',
              style: TextStyle(fontSize: 16, color: Color(0xFF333333)),
            ),
            const SizedBox(height: 8),
            const Text(
              '请检查无线数据设置或刷新重试',
              style: TextStyle(fontSize: 13, color: Color(0xFF999999)),
            ),
            if (retry != null)
              Padding(
                padding: const EdgeInsets.only(top: 24),
                child: OutlinedButton(
                  onPressed: retry,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(200, 44),
                    side: const BorderSide(color: Color(0xFFCCCCCC)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  child: const Text(
                    '点击刷新',
                    style: TextStyle(color: Color(0xFF666666), fontSize: 15),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

///全屏加载中
class _FullScreenBusying extends StatelessWidget {
  const _FullScreenBusying();

  @override
  Widget build(BuildContext context) {
    // 首屏加载用商品卡骨架屏替代小转圈，列表页（榜单/瀑布流/9.9/大额券等）
    // 在数据到达前就有完整布局占位，不再出现空窗期。
    // 翻页加载仍走 _LoadingMoreBusying 的紧凑转圈，避免骨架屏闪烁。
    return const GoodsListSkeleton();
  }
}

///加载中状态
class _LoadingMoreBusying extends StatelessWidget {
  const _LoadingMoreBusying();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(padding: EdgeInsets.all(8.0), child: MyLoading()),
    );
  }
}

///无数据
class _Empty extends ConsumerWidget {
  final Widget? child;
  final VoidCallback? retry;

  ///true = 收藏页等"空是正常状态"的页面,保留原"暂时没有数据呢~"样式;
  ///false = 栏目/榜单等页面,展示可点的"重新加载"按钮(替换原来点了没反应的"浏览购物"死按钮)
  final bool legacy;

  const _Empty({this.child, this.retry, this.legacy = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 页面传入了自定义空态(如 SizedBox 隐藏、自定义重试按钮)时,完全尊重原样
    if (child != null) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 30),
        alignment: Alignment.center,
        child: child,
      );
    }

    // 默认空态:红色清单插画 + "暂无数据" + 红色渐变胶囊按钮"去首页逛逛"
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 24),
      alignment: Alignment.center,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            'assets/images/empty_list_red.png',
            width: 120,
            height: 130,
            fit: BoxFit.contain,
          ),
          const SizedBox(height: 10),
          Text(
            '暂无数据',
            style: TextStyle(
              fontSize: 15,
              color: Colors.grey.shade600,
              height: 1.0,
            ),
          ),
          const SizedBox(height: 22),
          // 底部粉色投影
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.pink.shade100.withValues(alpha: 0.6),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: () {
                  // 频道页(京东/拼多多等)都是从首页 push 进来的,pop 即回首页;
                  // 若不在 push 栈里(如首页自身)则用 go 回到首页。
                  final nav = Navigator.of(context);
                  if (nav.canPop()) {
                    nav.pop();
                  } else {
                    context.go('/home');
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 34, vertical: 12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFF6A6A), Color(0xFFF5304B)],
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                    ),
                  ),
                  child: const Text(
                    '去首页逛逛',
                    style: TextStyle(
                      fontSize: 15,
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      height: 1.0,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

///出现错误
class _Error extends StatelessWidget {
  const _Error();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20),
      alignment: Alignment.center,
      child: const Text('服务繁忙,请稍后重试 (-2)'),
    );
  }
}

///什么都没有
class _Nothing extends StatelessWidget {
  const _Nothing();

  @override
  Widget build(BuildContext context) {
    return const Center(child: Text("我也是有底线的哦～"));
  }
}
