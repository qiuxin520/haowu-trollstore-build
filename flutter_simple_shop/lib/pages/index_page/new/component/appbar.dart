part of '../../../index.dart';

/// 首页导航栏
class IndexHomeAppbar extends View implements PreferredSizeWidget {
  final TabController tabController;

  const IndexHomeAppbar({super.key, required this.tabController});

  Future<void> navTo(BuildContext context) async {
    await context.navToWidget(to: const SearchPage());
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 38 + 36);

  @override
  Widget renderView(BuildContext context, ApplicationModel appCore) {
    return ScreenTypeLayout.builder(
      mobile: (_) => MobileAppbar(tabController: tabController),
      desktop: (p0) {
        return DeskTopAppbar(tabController: tabController);
      },
    );
  }
}

///桌面端导航条
class DeskTopAppbar extends StatelessWidget {
  final TabController tabController;

  const DeskTopAppbar({super.key, required this.tabController});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: kToolbarHeight + 38 + 36,
      width: context.screenWidth,
      decoration: BoxDecoration(
          color: context.cardColor, borderRadius: BorderRadius.circular(20)),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("好物安利", style: context.textTheme.titleLarge)
                  .marginOnly(left: 12),
              Container(
                      constraints: const BoxConstraints(maxWidth: 180),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                          color: Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.grey.shade400)),
                      child: const Text("搜索内容,比如:辣条").addIcon(
                          icon: Icon(Icons.search,
                              size: 17, color: context.primaryColor)))
                  .marginOnly(right: 12)
                  .click(() {
                context.push(pagerUtil.search.routername);
              }),
            ],
          ).expanded,
          SearchGuideBar(),
          SizedBox(height: 38, child: IndexHomeBottomTabbar(tabController))
        ],
      ),
    );
  }
}

///手机版导航条
class MobileAppbar extends View implements PreferredSizeWidget {
  final TabController tabController;

  const MobileAppbar({super.key, required this.tabController});

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 38 + 36);

  Future<void> navTo(BuildContext context) async {
    await context.push(pagerUtil.search.routername);
  }

  @override
  Widget renderView(BuildContext context, ApplicationModel appCore) {
    //参考大淘客CMS模板:渐变头部+白色搜索栏+白色分类导航
    //头部颜色后台可配(app-logo接口 headerColor),未配置用默认红色渐变
    return FutureBuilder<AppLogoConfigItem>(
      future: MyNewApiByAppLogo.loadConfig(),
      initialData: MyNewApiByAppLogo.fallback,
      builder: (context, snapshot) {
        final config = snapshot.data ?? MyNewApiByAppLogo.fallback;
        final custom = config.headerColorValue;
        //浅色头部(如后台配 #F6F6F6)时,Logo/分类/引导条文字改深色,否则白字看不清。
        final onLight = config.isLightHeader;
        final fg = onLight ? const Color(0xFF333333) : Colors.white;
        final colors = custom != null
            ? [
                custom,
                Color.lerp(custom, Colors.white, 0.18) ?? custom,
              ]
            : const [
                Color.fromRGBO(252, 54, 74, 1.0),
                Color.fromRGBO(255, 100, 88, 1.0),
              ];
        //状态栏跟随首页头部颜色:浅色头部(#F6F6F6)用深色图标,深色头部用白色图标。
        //否则头部改浅后状态栏仍是白底白图标,时间/信号/电池看不清。
        //未配置自定义色时保持全局白底深图标,不引入行为变化。
        final overlay = custom != null
            ? SystemUiOverlayStyle(
                statusBarColor: custom,
                statusBarIconBrightness:
                    onLight ? Brightness.dark : Brightness.light,
                statusBarBrightness:
                    onLight ? Brightness.light : Brightness.dark,
              )
            : const SystemUiOverlayStyle(
                statusBarColor: Colors.white,
                statusBarIconBrightness: Brightness.dark,
                statusBarBrightness: Brightness.light,
              );
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlay,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: colors,
              ),
            ),
            child: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            //必须显式传 overlay:AppBar 的 backgroundColor 是透明,
            //它会把透明算成暗色并推断出白色状态栏图标,覆盖外层 AnnotatedRegion,
            //导致浅色头部(#F6F6F6)上出现白底白图标。
            systemOverlayStyle: overlay,
            leadingWidth: 58,
            leading: Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Center(child: Logo(color: fg)),
            ),
            title: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  //搜索框红色描边(参考设计稿):白底+主红细边
                  border: Border.all(color: const Color(0xFFF5252B), width: 1.5)),
              child: Row(
                children: [
                  const Icon(CupertinoIcons.search,
                      color: Colors.grey, size: 18),
                  const SizedBox(width: 6),
                  Text(
                    '输入或者粘贴关键词 支持淘宝天猫京东拼多多',
                    style: context.textTheme.bodyMedium
                        ?.copyWith(color: Colors.grey, fontSize: 12),
                  )
                ],
              ),
            ).click(() => navTo(context)),
            bottom: PreferredSize(
              preferredSize: Size(context.screenWidth, 38 + 36),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SearchGuideBar(onLight: onLight),
                  SizedBox(
                      height: 38,
                      child: IndexHomeBottomTabbar(tabController,
                          onLight: onLight)),
                ],
              ),
            ),
          ),
          ),
        );
      },
    );
  }
}

class IndexHomeBottomTabbar extends View {
  final TabController tabController;

  ///头部为浅色背景时,分类文字/指示条用深色。
  final bool onLight;

  const IndexHomeBottomTabbar(this.tabController,
      {super.key, this.onLight = false});

  @override
  Widget renderView(BuildContext context, ApplicationModel appCore) {
    final base = onLight ? const Color(0xFF333333) : Colors.white;
    return TabBar(
      controller: tabController,
      isScrollable: true,
      tabAlignment: TabAlignment.start,
      dividerHeight: 0,
      labelColor: base,
      unselectedLabelColor:
          onLight ? base.withValues(alpha: 0.65) : base.withValues(alpha: 0.75),
      indicatorColor: base,
      indicatorWeight: 3,
      indicatorSize: TabBarIndicatorSize.label,
      labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
      unselectedLabelStyle: const TextStyle(fontSize: 14),
      tabs: [
        const Tab(
          text: '精选',
        ),
        ...appCore.watchCategory.map(CategoryItemLayout.new)
      ],
      onTap: (int index) {},
    );
  }
}

///分类布局
class CategoryItemLayout extends StatelessWidget {
  final Category item;

  const CategoryItemLayout(this.item, {super.key});

  @override
  Widget build(BuildContext context) {
    return ScreenTypeLayout.builder(mobile: (ctx) {
      return Tab(
        text: item.cname,
      );
    }, desktop: (ctx) {
      return Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ImageView(
                image: MyImage.network(
                    url: item.cpic,
                    params: ImageParams(
                        size: 22,
                        shape: BoxShape.rectangle,
                        borderRadius: BorderRadius.circular(8)))),
            const SizedBox(width: 4),
            Text(item.cname)
          ],
        ),
      );
    });
  }
}

///首页搜索栏下方的「三步查券」引导条(参考大淘客CMS模板)
///灰底圆角胶囊: 三步查券 → ①进入淘宝 → ②复制商品标题 → ③粘贴搜索 → 橙色「攻略」
class SearchGuideBar extends StatelessWidget {
  ///头部为浅色背景时,引导条文字/序号用深色。
  final bool onLight;

  const SearchGuideBar({super.key, this.onLight = false});

  @override
  Widget build(BuildContext context) {
    final fg = onLight ? const Color(0xFF333333) : Colors.white;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: onLight
              ? Colors.black.withValues(alpha: 0.06)
              : Colors.white.withValues(alpha: 0.24),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Row(
          children: [
            Text('三步查券',
                style: TextStyle(
                    color: fg, fontSize: 12, fontWeight: FontWeight.bold)),
            const SizedBox(width: 6),
            _StepTag(no: '1', text: '进入淘宝', onLight: onLight),
            _StepTag(no: '2', text: '复制商品标题', onLight: onLight),
            _StepTag(no: '3', text: '粘贴搜索', onLight: onLight),
            const Spacer(),
            GestureDetector(
              onTap: () => _showGuide(context),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFB23C), Color(0xFFFF7A00)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text('攻略',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showGuide(BuildContext context) {
    // 省钱攻略改为标准路由页面:标准 AppBar 返回键居中(不再偏高),
    // iOS 用 CupertinoPageRoute 恢复系统左滑返回手势(弹窗无此手势)
    final page = Scaffold(
      appBar: AppBar(title: const Text('省钱攻略')),
      body: SingleChildScrollView(
        child: Image.asset(
          'assets/images/save_guide.webp',
          width: double.infinity,
          fit: BoxFit.fitWidth,
        ),
      ),
    );
    Navigator.of(context).push(
      defaultTargetPlatform == TargetPlatform.iOS
          ? CupertinoPageRoute<void>(builder: (_) => page)
          : MaterialPageRoute<void>(builder: (_) => page),
    );
  }
}

class _StepTag extends StatelessWidget {
  final String no;
  final String text;
  final bool onLight;

  const _StepTag({required this.no, required this.text, this.onLight = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 15,
            height: 15,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: onLight ? const Color(0xFFF5252B) : Colors.white,
              shape: BoxShape.circle,
            ),
            child: Text(
              no,
              style: TextStyle(
                  color: onLight
                      ? Colors.white
                      : const Color.fromRGBO(252, 54, 74, 1.0),
                  fontSize: 10,
                  fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 3),
          Text(text,
              style: TextStyle(
                  color: onLight ? const Color(0xFF333333) : Colors.white,
                  fontSize: 12)),
        ],
      ),
    );
  }
}
