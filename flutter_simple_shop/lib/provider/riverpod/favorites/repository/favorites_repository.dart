part of '../../../index.dart';

///本地收藏仓库:数据来自设备本地存储(LocalFavorites),无需登录
class FavoritesRepository extends LoadingMoreBase<MyFavoritesModel> {
  FavoritesRepository() {
    _store.changes.addListener(_onStoreChanged);
  }

  LocalFavorites get _store => LocalFavorites.instance;

  ///本地收藏没有分页,用内部标记控制:
  ///必须在加载前置为 true,否则框架 _innerloadData 会因 !hasMore 直接返回,永远不执行 loadData
  bool _hasMore = true;

  @override
  bool get hasMore => _hasMore;

  @override
  Future<bool> refresh([bool notifyStateChanged = false]) async {
    //每次刷新重新放开首屏加载
    _hasMore = true;
    return super.refresh(notifyStateChanged);
  }

  @override
  Future<bool> loadData([bool isLoadMoreAction = false]) async {
    await _store.ensureLoaded();
    clear();
    addAll(_store.items);
    _hasMore = false;
    return true;
  }

  ///本地数据变更后同步列表(避免依赖页面重建)
  void _onStoreChanged() {
    if (isDispose()) return;
    _syncAfterStoreChanged();
  }

  Future<void> _syncAfterStoreChanged() async {
    var guard = 0;
    while (isLoading && guard < 20) {
      await Future.delayed(const Duration(milliseconds: 50));
      guard++;
    }
    if (isDispose()) return;
    await refresh(true);
  }

  Future<void> delete(MyFavoritesModel model) async {
    await _store.removeByProductId(model.productId);
  }

  Future<void> addNew(MyFavoritesModel model) async {
    await _store.add(model);
  }

  ///商品是否已收藏(本地数据须已加载)
  bool isFavorite(String productId) => _store.isFavoriteSync(productId);

  @override
  // ignore: must_call_super
  void dispose() {
    //单例仓库:LoadingMoreList 卸载时会调用 dispose,
    //这里忽略,避免收藏页退出后仓库被销毁导致再次进入无法加载/刷新
  }
}
