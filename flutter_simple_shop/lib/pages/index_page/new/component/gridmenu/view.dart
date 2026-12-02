import 'package:dd_js_util/dd_js_util.dart';
import 'package:dd_js_util/model/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:go_router/go_router.dart';

import '../../../../../api/new/part.dart';
import '../../../../../common/view.dart';
import '../../../../../freezed/home_menu.dart';
import '../../../model/menus.dart';
import '../../index_card_wrapper.dart';

///宫格配置会话级缓存(5分钟TTL):宫格是纯后台配置,变化频率极低;
///模块重建(下拉刷新/滚回视口)时复用同一 Future,不再每次都发请求。
Future<List<GridMenuConfigItem>>? _gridMenuConfigFuture;
DateTime? _gridMenuConfigAt;

/// 首页的网格菜单(配置从服务端读取,后台管理可改标题和图标;读取失败回退内置默认)
class GridMenuComponent extends MyView {
  const GridMenuComponent({super.key});

  @override
  Widget renderView(BuildContext context, ApplicationModel appCore) {
    final now = DateTime.now();
    final cached = _gridMenuConfigFuture;
    if (cached == null ||
        _gridMenuConfigAt == null ||
        now.difference(_gridMenuConfigAt!) >
            const Duration(minutes: 5)) {
      _gridMenuConfigAt = now;
      _gridMenuConfigFuture = MyNewApiByGridMenu()
          .request(const RequestParams(showDefaultLoading: false))
        ..catchError((_) => <GridMenuConfigItem>[]);
    }
    return FutureBuilder<List<GridMenuConfigItem>>(
      future: _gridMenuConfigFuture,
      builder: (context, snap) {
        final menus = <HomeMenu>[];
        if (snap.hasData) {
          for (final item in snap.data!) {
            final menu = buildHomeMenuFromConfig(item);
            if (menu != null) menus.add(menu);
          }
        }
        if (menus.isEmpty) {
          menus.addAll(indexMenus); //回退内置默认宫格
        }
        return IndexCardWrapper(
          // 用严格网格而非瀑布流:瀑布流会把每项放进"当前最短列",带角标的
          // 图标(领红包/直降)比普通图标高,导致后面项错位、出现假空位。
          // GridView.count 每行固定5列等高,图标始终整齐排列。
          // childAspectRatio 必须让格子高度>=内容高度(12+55+6+文字+12≈99px),
          // 默认1.0时格子是正方形,窄屏下高度不足会把文字挤出去、与下方模块重叠。
          child: LayoutBuilder(builder: (context, constraints) {
            final itemWidth = constraints.maxWidth / 5;
            return GridView.count(
              padding: EdgeInsets.zero,
              crossAxisCount: 5,
              childAspectRatio: itemWidth / 100,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: menus.map(HomeMenuLayout.new).toList(),
            );
          }),
        );
      },
    );
  }
}

class HomeMenuLayout extends StatelessWidget {
  final HomeMenu homeMenu;

  const HomeMenuLayout(this.homeMenu, {super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      //所有图标统一为固定大小(对齐参考站 xszaa.yhzu.cn 的 55x55 逻辑像素)
      const double iconSize = 55;
      return InkWell(
        onTap: () {
          if (homeMenu.onTap != null) {
            homeMenu.onTap?.call();
            return;
          }
          if (homeMenu.routerPath != null) {
            context.push(homeMenu.routerPath!, extra: homeMenu.extra);
          }
        },
        onLongPress: homeMenu.onLongTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              //图标统一55px渲染,不加灰色背景层
              if (homeMenu.svgpath.isNotEmpty)
                SvgPicture.asset(homeMenu.svgpath,
                    width: iconSize, height: iconSize),
              if (homeMenu.icon != null)
                SizedBox(
                    width: iconSize,
                    height: iconSize,
                    child: FittedBox(fit: BoxFit.contain, child: homeMenu.icon!)),
              const SizedBox(height: 6),
              Text(homeMenu.title,
                  maxLines: 1,
                  style: context.textTheme.labelSmall?.copyWith(
                      fontSize: homeMenu.title.length > 4 ? 9 : null))
            ],
          ),
        ),
      );
    });
  }
}
