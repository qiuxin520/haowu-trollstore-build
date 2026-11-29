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
    return IfWidget(
        expression: () => currentIndex == index,
        trueBuild: () => ExtendedImage.asset(
              'assets/nav/$filename.png',
              height: kNavIconSize,
              width: kNavIconSize,
              color: const Color(0xFFE02020),
            ),
        elseBuild: () => ExtendedImage.asset(
              'assets/nav/$filename-n.png',
              height: kNavIconSize,
              width: kNavIconSize,
              color: context.iconColor,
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

  Widget _buildAssetFallback(String filename, BuildContext context) {
    return ExtendedImage.asset('assets/nav/$filename.png',
        height: kNavIconSize, width: kNavIconSize, color: context.iconColor);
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
              final fallbackKeys = ['home', 'jiujiu', 'fenlei', 'shoucang', 'my'];
              final fallback = fallbackKeys[index];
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

final bottomMenus = IList<AppbarMenu>(const IListConst([
  AppbarMenu(icon: 'home', title: '首页'),
  AppbarMenu(icon: 'jiujiu', title: '小编推荐'),
  AppbarMenu(icon: 'fenlei', title: '分类'),
  AppbarMenu(icon: 'shoucang', title: '收藏'),
  AppbarMenu(icon: 'my', title: '我的'),
]));
