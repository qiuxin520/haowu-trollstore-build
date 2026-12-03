part of 'index.dart';

const kNavIconSize = 23.0;

class InitView extends ApplicationWidget {
  final Widget child;

  const InitView(this.child, {super.key});

  @override
  Widget buildApplication(ApplicationModel applicationModel) => child;

  @override
  Widget buildErrorWidget(
      Object e, StackTrace s, BuildContext context, WidgetRef ref) {
    return InitLoadingWidget(
      errorMessage: switch (e) { BaseApiException() => e.message, _ => "$e" },
      retry: () =>
          ref.invalidate(application(ApplocationContext(context, ref))),
    );
  }

  @override
  Widget buildInitLoadingWidget(WidgetRef ref) {
    return const InitLoadingWidget();
  }
}

///app底部导航(配置从服务端读取,后台管理可改标题和图标;读取失败回退内置默认)
class AppBottomNav extends View {
  final int currentIndex;
  final ValueChanged<int> onIndexChange;

  const AppBottomNav(
      {super.key, required this.currentIndex, required this.onIndexChange});

  ///内置图标(选中态和未选中态是两张着色模板图)
  ///选中色用淘宝红(与详情页价格/疯抢榜数字一致),不用主题紫色
  Widget _buildIcon(
      int currentIndex, int index, String filename, BuildContext context) {
    //本地图标是线上原图的副本(自带配色),直接显示不套 color,
    //保证断网时与联网时图标外观完全一致。
    return IfWidget(
        expression: () => currentIndex == index,
        trueBuild: () => Image.asset(
              'assets/nav/$filename.png',
              height: kNavIconSize,
              width: kNavIconSize,
              fit: BoxFit.contain,
            ),
        elseBuild: () => Opacity(
              opacity: 0.55, //与联网时 _buildNetworkIcon 未选中态一致
              child: Image.asset(
                'assets/nav/$filename-n.png',
                height: kNavIconSize,
                width: kNavIconSize,
                fit: BoxFit.contain,
              ),
            ));
  }

  ///自定义网络图标:选中显示 selectedIconUrl(为空或加载失败用普通图标),未选中降不透明度;
  ///加载失败回退内置图标
  Widget _buildNetworkIcon(int currentIndex, int index, String url,
      String selectedUrl, String fallback, BuildContext context) {
    Widget networkImage(String u, {Widget? errorTo}) =>
        Image.network(u,
            height: kNavIconSize,
            width: kNavIconSize,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) =>
                errorTo ?? _buildAssetFallback(fallback, context));
    return IfWidget(
        expression: () => currentIndex == index,
        trueBuild: () => selectedUrl.isNotEmpty
            ? networkImage(selectedUrl, errorTo: networkImage(url))
            : networkImage(url),
        elseBuild: () => Opacity(
            opacity: 0.55, child: networkImage(url)));
  }

  ///本地图标兜底:直接用线上同步下来的原图(已含选中/未选中两套配色),
  ///不再套 color 染色,否则会把描边图染成实心黑,与有网络时外观不一致。
  Widget _buildAssetFallback(String filename, BuildContext context) {
    return Opacity(
      opacity: 0.55,
      child: Image.asset('assets/nav/$filename.png',
          height: kNavIconSize, width: kNavIconSize, fit: BoxFit.contain),
    );
  }

  @override
  Widget renderView(BuildContext context, ApplicationModel appCore) {
    return FutureBuilder<List<BottomNavConfigItem>>(
      future: MyNewApiByBottomNav()
          .request(const RequestParams(showDefaultLoading: false)),
      builder: (context, snap) {
        final configs = snap.data ?? const <BottomNavConfigItem>[];
        return BottomNavigationBar(
          type: BottomNavigationBarType.fixed,
          currentIndex: currentIndex,
          selectedItemColor: const Color(0xFFE02020),
          onTap: (onIndexChange),
          items: List.generate(5, (index) {
              //按sortOrder找到对应的配置项(1-5对应5个固定tab)
              BottomNavConfigItem? config;
              for (final item in configs) {
                if (item.sortOrder == index + 1 && item.enabled) {
                  config = item;
                  break;
                }
              }
              //无网络时用与线上配置一致的兜底图标(本地 assets/nav 同名资源)
              final fallback = bottomNavFallbackIcons[index];
              final title = (config?.title.isNotEmpty ?? false)
                  ? config!.title
                  : bottomMenus[index].title;
              final hasNetworkIcon = config != null && config.iconUrl.isNotEmpty;
              return BottomNavigationBarItem(
                  label: title,
              icon: hasNetworkIcon
                  ? _buildNetworkIcon(currentIndex, index, config.iconUrl,
                      config.selectedIconUrl, fallback, context)
                  : _buildIcon(
                      currentIndex, index, config?.iconKey.isNotEmpty ?? false ? config!.iconKey : fallback, context));
            }));
      },
    );
  }
}

void remove() {}

///无网络时底部导航的兜底配置:与服务端 /api/bottom-nav/list 当前配置保持一致
///(首页/小编推荐/优惠线报/分类/我的),图标用本地 assets/nav 下同名资源,
///确保断网时导航外观与有网络时一致。
final bottomMenus = IList<AppbarMenu>(const IListConst([
  AppbarMenu(icon: 'home', title: '首页'),
  AppbarMenu(icon: 'tuijian', title: '小编推荐'),
  AppbarMenu(icon: 'xianbao', title: '优惠线报'),
  AppbarMenu(icon: 'fenlei', title: '分类'),
  AppbarMenu(icon: 'shoucang', title: '我的'),
]));

///兜底图标 key(与上面 title 一一对应):无网络时按此取本地图标
const bottomNavFallbackIcons = ['home', 'tuijian', 'xianbao', 'fenlei', 'shoucang'];
