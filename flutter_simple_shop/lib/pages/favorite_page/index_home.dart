
part of '../index.dart';

///收藏页面
class FavoriteIndexHome extends ConsumerStatefulWidget {
  const FavoriteIndexHome({super.key});

  @override
  ConsumerState<FavoriteIndexHome> createState() => _FavoriteIndexHomeState();
}

class _FavoriteIndexHomeState extends ConsumerState<FavoriteIndexHome>
    with AutomaticKeepAliveClientMixin {
  @override
  void initState() {
    super.initState();
    //每次进入都从本地重新读一遍,避免沿用上次的空状态
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final repository = getIt.get<FavoritesRepository>();
      if (repository.isLoading) return;
      repository.refresh(false);
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      appBar: AppBar(
        // 与参考站一致:红色标题栏 + 白色文字/图标
        backgroundColor: const Color(0xFFFE3B35),
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('我的收藏',
            style: TextStyle(color: Colors.white)),
        actions: [
          //主题面板:8色主题圆点+跟随/亮/暗+设置入口(参考站浮动面板样式)
          PopupMenuButton<void>(
            tooltip: '主题设置',
            icon: const Icon(Icons.palette_outlined),
            offset: const Offset(0, 52),
            color: const Color(0xFF2A2A2A),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            itemBuilder: (_) => const [
              PopupMenuItem<void>(
                enabled: false,
                child: ThemeFloatPanel(),
              ),
            ],
          ),
          //浏览足迹
          IconButton(
            tooltip: '浏览足迹',
            icon: const Icon(Icons.history),
            onPressed: () => context.push(pagerUtil.footprint.routername),
          ),
          //清除APP缓存(内存图片缓存+磁盘图片缓存)
          IconButton(
            tooltip: '清除缓存',
            icon: const Icon(Icons.delete_outline, color: Colors.white),
            onPressed: _clearAppCache,
          ),
        ],
      ),
      body: const _FavoritesListWidget(),
    );
  }

  ///清除APP缓存:先展示当前图片缓存大小,确认后清内存+磁盘缓存
  Future<void> _clearAppCache() async {
    var size = 0;
    try {
      size = await getCachedSizeBytes();
    } catch (_) {}
    final sizeText = size > 0
        ? '当前图片缓存约 ${(size / 1024 / 1024).toStringAsFixed(1)} MB'
        : '当前缓存占用很小';
    showConfirmDialog(context, '将清除APP的图片等缓存数据（不影响收藏、账号和数据）。\n$sizeText,确定清除吗?', () async {
      try {
        //内存图片缓存
        clearMemoryImageCache();
      } catch (_) {}
      try {
        //磁盘图片缓存(ExtendedImage缓存目录)
        await clearDiskCachedImages();
      } catch (_) {}
      SmartDialog.showToast('缓存已清除');
    });
  }

  @override
  bool get wantKeepAlive => true;
}

class _FavoritesListWidget extends ConsumerStatefulWidget {
  const _FavoritesListWidget();

  @override
  ConsumerState<_FavoritesListWidget> createState() =>
      _FavoritesListWidgetState();
}

class _FavoritesListWidgetState extends ConsumerState<_FavoritesListWidget> {
  final FavoritesRepository _favRepo = getIt.get<FavoritesRepository>();
  final NewProductsLoadMore _recommendRepo = NewProductsLoadMore();

  @override
  void initState() {
    super.initState();
    _recommendRepo.refresh(false);
  }

  @override
  void dispose() {
    _recommendRepo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppRefresh(
      onRefresh: () async {
        await _favRepo.refresh(true);
        await _recommendRepo.refresh(true);
      },
      child: LoadingMoreCustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          // 收藏区:有收藏显示横条列表,空收藏显示参考站同款空态
          SliverToBoxAdapter(
            child: ListenableBuilder(
              listenable: _favRepo,
              builder: (context, _) {
                if (_favRepo.isLoading && _favRepo.length == 0) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 60),
                    child: Center(child: SheepLoading()),
                  );
                }
                if (_favRepo.length == 0) {
                  return const _FavoriteEmptyView();
                }
                return Column(
                  children: _favRepo
                      .map((item) => FavoriteGoodsItem(
                            item: item,
                            isShowEditIcon: false,
                            repository: _favRepo,
                          ))
                      .toList(),
                );
              },
            ),
          ),
          // 为您精选
          const SliverToBoxAdapter(child: _RecommendTitle()),
          LoadingMoreSliverList(
            SliverListConfig<Product>(
              itemBuilder: (c, ite, index) => WaterfallGoodsCard(ite),
              sourceList: _recommendRepo,
              indicatorBuilder: CustomLoadingMoreWidgetWithSliver.new,
              extendedListDelegate:
                  SliverWaterfallFlowDelegateWithFixedCrossAxisCount(
                crossAxisCount: context.waterfallFlowCrossAxisCount,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              padding: const EdgeInsets.all(10),
            ),
          ),
        ],
      ),
    );
  }
}

/// 大淘客收藏页空态:哭泣购物袋 + 暂无收藏 + 渐变胶囊按钮
class _FavoriteEmptyView extends StatelessWidget {
  const _FavoriteEmptyView();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 24),
        Image.asset('assets/images/empty_favorite.png',
            width: 140, height: 140, fit: BoxFit.contain),
        const SizedBox(height: 4),
        const Text('暂无收藏',
            style: TextStyle(fontSize: 15, color: Color(0xFF666666))),
        const SizedBox(height: 18),
        GestureDetector(
          onTap: () => context.go('/home'),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [
                Color(0xFFFA4DBE),
                Color(0xFFFBAA58),
              ]),
              borderRadius: BorderRadius.circular(22),
            ),
            child: const Text('去首页逛逛吧',
                style: TextStyle(color: Colors.white, fontSize: 14)),
          ),
        ),
        const SizedBox(height: 30),
      ],
    );
  }
}

/// 「为您精选」分割线:左右粉色细线 + 中间爱心图标
class _RecommendTitle extends StatelessWidget {
  const _RecommendTitle();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(width: 55, height: 1, color: const Color(0xFFFFC4D6)),
          const SizedBox(width: 8),
          const Icon(Icons.favorite, size: 16, color: Color(0xFFFC3F78)),
          const SizedBox(width: 4),
          const Text('为您精选',
              style: TextStyle(
                  color: Color(0xFFFC3F78),
                  fontSize: 15,
                  fontWeight: FontWeight.w500)),
          const SizedBox(width: 8),
          Container(width: 55, height: 1, color: const Color(0xFFFFC4D6)),
        ],
      ),
    );
  }
}

///收藏页右上角浮动主题面板(参考站样式):
///两行主题色圆点 + 跟随/亮/暗 分段按钮 + 设置齿轮入口
class ThemeFloatPanel extends ConsumerWidget {
  const ThemeFloatPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        //主题色圆点(两行四列)
        Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.center,
          children: const [
            _ThemeDot(data: CustomAppThemeData.deepBlue),
            _ThemeDot(data: CustomAppThemeData.redWine),
            _ThemeDot(data: CustomAppThemeData.green),
            _ThemeDot(data: CustomAppThemeData.indigo),
            _ThemeDot(data: CustomAppThemeData.wasabi),
            _ThemeDot(data: CustomAppThemeData.gold),
            _ThemeDot(data: CustomAppThemeData.brandBlue),
            _ThemeDot(data: CustomAppThemeData.red),
          ],
        ),
        const SizedBox(height: 10),
        //跟随/亮/暗
        const DarkAndLightSetting(),
        //设置齿轮
        SizedBox(
          height: 34,
          child: IconButton(
            visualDensity: VisualDensity.compact,
            iconSize: 22,
            color: Colors.white,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () {
              Navigator.of(context).pop();
              context.navToWidget(to: const ThemeSettingPage());
            },
          ),
        ),
      ],
    );
  }
}

///主题色圆点(小号)
class _ThemeDot extends StatelessWidget {
  final CustomAppThemeData data;

  const _ThemeDot({required this.data});

  @override
  Widget build(BuildContext context) {
    final theme = FlexThemeData.light(scheme: data.flexScheme);
    return GestureDetector(
      onTap: () => AppThemeUtil().changeThemeWithEnum(data),
      child: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: theme.primaryColor,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}
