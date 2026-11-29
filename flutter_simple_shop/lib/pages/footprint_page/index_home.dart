part of '../index.dart';

/// 浏览足迹仓库:服务端分页,按最近浏览时间倒序
class FootprintRepository extends LoadingMoreBase<FootprintItem> {
  int _page = 0;
  bool _hasMore = true;

  @override
  bool get hasMore => _hasMore;

  @override
  Future<bool> refresh([bool notifyStateChanged = false]) async {
    _page = 0;
    _hasMore = true;
    return super.refresh(notifyStateChanged);
  }

  @override
  Future<bool> loadData([bool isLoadMoreAction = false]) async {
    try {
      final result = await FootprintListApi.query(page: _page, pageSize: 20);
      if (_page == 0) clear();
      addAll(result.list);
      _hasMore = !result.last && result.list.isNotEmpty;
      _page++;
      return true;
    } catch (e) {
      // 未登录/认证过期按空列表处理,避免显示"网络貌似不佳"误导用户
      final msg = '$e';
      if (msg.contains('403') || msg.contains('401') ||
          msg.contains('登录') || msg.contains('权限')) {
        if (_page == 0) clear();
      }
      _hasMore = false;
      // 返回 true 走空态(而不是错误态)
      return true;
    }
  }

  Future<void> removeItem(int id) async {
    final ok = await removeFootprint(id);
    if (ok) await refresh(true);
  }
}

/// 浏览足迹页面:展示用户打开过的商品,支持删除/清空/再次购买
class FootprintPage extends ConsumerStatefulWidget {
  const FootprintPage({super.key});

  @override
  ConsumerState<FootprintPage> createState() => _FootprintPageState();
}

class _FootprintPageState extends ConsumerState<FootprintPage> {
  late final FootprintRepository _repository;

  @override
  void initState() {
    super.initState();
    _repository = FootprintRepository();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _repository.refresh(false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        // 与参考站一致:红色标题栏 + 白色文字/图标
        backgroundColor: const Color(0xFFFE3B35),
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('我的足迹',
            style: TextStyle(color: Colors.white)),
        actions: [
          IconButton(
            tooltip: '清空足迹',
            icon: const Icon(Icons.delete_outline, color: Colors.white),
            onPressed: _clearAll,
          ),
        ],
      ),
      body: AppRefresh(
        onRefresh: () async {
          await _repository.refresh(true);
        },
        child: LoadingMoreList<FootprintItem>(
          ListConfig<FootprintItem>(
            itemBuilder: (context, item, index) =>
                _FootprintCell(item: item, repository: _repository),
            sourceList: _repository,
            indicatorBuilder: (context, status) => CustomLoadingMoreWidget(
              context,
              status,
              legacyEmpty: true,
              emptyChild: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset('assets/images/empty_favorite.png',
                      width: 140, height: 140, fit: BoxFit.contain),
                  const SizedBox(height: 4),
                  const Text('暂无足迹内容',
                      style: TextStyle(fontSize: 15, color: Color(0xFF666666))),
                ],
              ),
              retry: () => _repository.refresh(true),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _clearAll() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清空足迹'),
        content: const Text('确定清空全部浏览足迹吗?此操作不可恢复。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('确定')),
        ],
      ),
    );
    if (confirm == true) {
      final ok = await clearFootprint();
      if (ok && mounted) {
        _repository.refresh(true);
        SmartDialog.showToast('已清空足迹');
      }
    }
  }
}

/// 足迹列表项:商品图 + 标题 + 价格 + 浏览时间/次数,左滑删除,点击进详情
class _FootprintCell extends StatelessWidget {
  final FootprintItem item;
  final FootprintRepository repository;

  const _FootprintCell({required this.item, required this.repository});

  @override
  Widget build(BuildContext context) {
    final price = item.price > 0 ? item.price : 0;
    final origin = item.originalPrice > 0 ? item.originalPrice : 0;
    final coupon = (origin - price).round();
    return Slidable(
      key: ValueKey(item.id),
      endActionPane: ActionPane(
        extentRatio: 0.2,
        motion: const ScrollMotion(),
        children: [
          SlidableAction(
            onPressed: (_) => repository.removeItem(item.id),
            backgroundColor: const Color(0xFFFE4A49),
            foregroundColor: Colors.white,
            icon: Icons.delete,
            label: '删除',
          ),
        ],
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => NavigatorUtil.gotoGoodsDetailPage(context, item.goodsId,
            product: NavigatorUtil.productFromFootprint(item)),
        // 与收藏页一致的大淘客同款横条卡片
        child: Container(
          margin: const EdgeInsets.only(left: 10, right: 10, bottom: 10),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: context.isDarkModel
                ? const Color(0xFF252525)
                : Colors.white,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 116,
                height: 116,
                child: SimpleImage(
                  url: item.imageUrl,
                  radius: 8.borderRadius,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 116,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            margin: const EdgeInsets.only(top: 2, right: 5),
                            width: 15,
                            height: 15,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: const Color(0xFFFF2B22),
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: const Text('淘',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    height: 1.1)),
                          ),
                          Expanded(
                            child: Text(
                              item.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.35,
                                color: context.isDarkModel
                                    ? Colors.white
                                    : const Color(0xFF333333),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          SavingsEntryButton(keyword: item.title),
                        ],
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          const Text('券后',
                              style: TextStyle(
                                  fontSize: 11, color: Color(0xFF666666))),
                          const Text('¥',
                              style: TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFFFF2B22),
                                  fontWeight: FontWeight.bold)),
                          Text(
                            price > 0 ? _fmtPrice(price) : '--',
                            style: const TextStyle(
                                fontSize: 21,
                                color: Color(0xFFFF2B22),
                                fontWeight: FontWeight.w800),
                          ),
                          if (origin > 0)
                            Text(
                              '¥${_fmtPrice(origin)}',
                              style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey,
                                  decoration: TextDecoration.lineThrough),
                            ),
                        ],
                      ),
                      Row(
                        children: [
                          if (coupon > 0)
                            Container(
                              margin: const EdgeInsets.only(right: 8),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 4, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFF3B30),
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: Text('券 $coupon元',
                                  style: const TextStyle(
                                      color: Colors.white, fontSize: 10)),
                            ),
                          Expanded(
                            child: Text(
                              '最近浏览 ${_formatTime(item.lastTime)} · 共${item.visitCount}次',
                              textAlign: TextAlign.right,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 11, color: Color(0xFF999999)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _fmtPrice(num v) {
    final s = v.toStringAsFixed(2);
    return s.endsWith('.00') ? s.substring(0, s.length - 3) : s;
  }

  String _formatTime(int millis) {
    if (millis <= 0) return '';
    final dt = DateTime.fromMillisecondsSinceEpoch(millis);
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return '刚刚';
    if (diff.inHours < 1) return '${diff.inMinutes}分钟前';
    if (diff.inDays < 1) return '${diff.inHours}小时前';
    if (diff.inDays == 1) return '昨天';
    if (diff.inDays < 7) return '${diff.inDays}天前';
    return '${dt.month}月${dt.day}日';
  }
}
