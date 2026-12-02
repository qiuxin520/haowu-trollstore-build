part of '../index.dart';

class CategoryIndexPage extends ConsumerStatefulWidget {
  const CategoryIndexPage({super.key});

  @override
  CategoryIndexPageState createState() => CategoryIndexPageState();
}

class CategoryIndexPageState extends ConsumerState<CategoryIndexPage> {
  int current = 0;

  //分类页深色模式配色(参考站深色:纯黑内容区+深灰左侧栏+白字)
  static const _darkPageBg = Color(0xFF0F0F0F);
  static const _darkSideBg = Color(0xFF1A1A1A);
  static const _darkFieldBg = Color(0xFF1F1F1F);

  /// 顶部搜索栏(参考站样式:牛吉祥物+白底红边搜索框)
  Widget _renderHeader() {
    final isDark = context.isDarkModel;
    return Container(
      color: isDark ? _darkPageBg : Colors.white,
      padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // 左侧牛吉祥物(app-logo后台可配,默认牛头像)
            const Logo(),
            const SizedBox(width: 8),
            // 搜索框:白底+主红细边(深色模式改深灰底,红边保留品牌色)
            Expanded(
              child: GestureDetector(
                onTap: () {
                  context.navToWidget(to: const SearchPage());
                },
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: isDark ? _darkFieldBg : Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFF5252B), width: 1.5),
                  ),
                  child: Row(
                    children: [
                      Icon(CupertinoIcons.search,
                          size: 18,
                          color: isDark
                              ? const Color(0xFF8A8A8A)
                              : const Color(0xFF999999)),
                      const SizedBox(width: 6),
                      Text('输入或者粘贴关键词 支持淘宝天猫京东拼多多',
                          style: TextStyle(
                              fontSize: 12,
                              color: isDark
                                  ? const Color(0xFF8A8A8A)
                                  : Colors.grey.shade500)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkModel;
    return Scaffold(
      backgroundColor: isDark ? _darkPageBg : Colors.white,
      body: EditePageHandle(
        child: Builder(builder: (context) {
          final categorys = ref.watch(categoryRiverpod.select((value) => value.categorys));
          final current = ref.watch(categoryRiverpod.select((value) => value.current));
          if (categorys.isEmpty) {
            // 数据到达前用骨架屏占位(左侧分类条 + 右侧宫格),避免冷启动空窗
            return Column(
              children: [
                _renderHeader(),
                const Expanded(child: _CategorySkeleton()),
              ],
            );
          }
          return Column(
            children: [
              _renderHeader(),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    //左侧分类栏(深色模式:深灰底,与右侧纯黑内容区区分)
                    Container(
                      width: 90,
                      color: isDark ? _darkSideBg : const Color(0xFFF7F8FA),
                      child: ListView.builder(
                          padding: EdgeInsets.zero,
                          itemCount: categorys.length,
                          itemBuilder: (context, index) {
                            return GestureDetector(
                              onTap: () => ref.read(categoryRiverpod).setCurrent(categorys[index]),
                              child: LeftWidgetItem(item: categorys[index], isCurrent: current.cid == categorys[index].cid),
                            );
                          }),
                    ),
                    //右侧子分类网格
                    Expanded(
                      child: Container(
                        color: isDark ? _darkPageBg : Colors.white,
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              WaterfallFlow.builder(
                                padding: const EdgeInsets.all(kDefaultPadding),
                                gridDelegate: SliverWaterfallFlowDelegateWithFixedCrossAxisCount(crossAxisCount: context.isDesktop ? 5 : 3, mainAxisSpacing: 16, crossAxisSpacing: 20),
                                itemBuilder: (context, sIndex) {
                                  return RightWidgetItme(category: current, item: current.subcategories[sIndex]);
                                },
                                itemCount: (current.subcategories).length,
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                              )
                            ],
                          ),
                        ),
                      ),
                    )
                  ],
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}

/// 分类页首屏骨架:左侧分类条 + 右侧圆形图标宫格,与真实布局同构。
/// 数据(缓存或网络)到达前的占位,消除冷启动空窗。
class _CategorySkeleton extends StatelessWidget {
  const _CategorySkeleton();

  @override
  Widget build(BuildContext context) {
    final dark = context.isDarkModel;
    final base = dark ? const Color(0xFF1F1F1F) : const Color(0xFFECECEC);
    final highlight = dark ? const Color(0xFF2C2C2C) : const Color(0xFFF8F8F8);
    final sideBg = dark ? const Color(0xFF1A1A1A) : const Color(0xFFF7F8FA);
    final pageBg = dark ? const Color(0xFF0F0F0F) : Colors.white;

    Widget block({double? width, double? height, double radius = 6}) =>
        Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(radius),
          ),
        );

    return Shimmer.fromColors(
      baseColor: base,
      highlightColor: highlight,
      period: const Duration(milliseconds: 1200),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 左侧一级分类条
          Container(
            width: 90,
            color: sideBg,
            child: Column(
              children: List.generate(
                10,
                (_) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: block(height: 16, width: 56),
                ),
              ),
            ),
          ),
          // 右侧宫格
          Expanded(
            child: Container(
              color: pageBg,
              padding: const EdgeInsets.all(kDefaultPadding),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: context.isDesktop ? 5 : 3,
                  mainAxisSpacing: 16,
                  crossAxisSpacing: 20,
                ),
                itemCount: context.isDesktop ? 15 : 12,
                itemBuilder: (context, index) => Column(
                  children: [
                    block(width: 60, height: 60, radius: 60),
                    const SizedBox(height: 10),
                    block(height: 12, width: 48),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
