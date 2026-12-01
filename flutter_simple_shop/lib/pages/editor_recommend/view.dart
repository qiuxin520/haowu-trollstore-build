import 'package:dd_js_util/dd_js_util.dart';
import 'package:dd_js_util/model/models.dart';
import 'package:flutter/material.dart';
import 'package:loading_more_list_fast/loading_more_list_fast.dart';
import 'package:loading_more_list_library_fast/loading_more_list_library_fast.dart';

import '../../api/new/part.dart';
import '../../util/index.dart';
import '../../widgets/app_refresh.dart';
import '../../widgets/index.dart';
import '../../widgets/loading/custom_loading_more_widget.dart';

///小编推荐页(对接大淘客CMS种草社区 /editorrecommend)
class EditorRecommendIndex extends StatefulWidget {
  const EditorRecommendIndex({super.key});

  @override
  State<EditorRecommendIndex> createState() => _EditorRecommendIndexState();
}

class _EditorRecommendIndexState extends State<EditorRecommendIndex>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController = TabController(
      length: kEditorCategories.length,
      vsync: this,
      initialIndex: 0);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('小编推荐'),
      ),
      body: Column(
        children: [
          Material(
            color: context.cardColor,
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelColor: const Color.fromRGBO(252, 54, 74, 1.0),
              unselectedLabelColor:
                  context.isDarkModel ? Colors.white70 : Colors.black87,
              indicatorColor: const Color.fromRGBO(252, 54, 74, 1.0),
              dividerColor: Colors.transparent,
              tabs: kEditorCategories.map((e) => Tab(text: e.$2)).toList(),
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: kEditorCategories
                  .map((e) => _EditorArticleTab(categoryId: e.$1))
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _EditorArticleTab extends StatefulWidget {
  final int categoryId;

  const _EditorArticleTab({required this.categoryId});

  @override
  State<_EditorArticleTab> createState() => _EditorArticleTabState();
}

class _EditorArticleTabState extends State<_EditorArticleTab>
    with AutomaticKeepAliveClientMixin {
  late final _repository = _EditorArticleRepository(widget.categoryId);

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return AppRefresh(
      onRefresh: () async {
        await _repository.refresh(true);
      },
      child: LoadingMoreList(ListConfig<EditorArticle>(
        itemBuilder: (context, item, index) => _EditorArticleCard(item),
        sourceList: _repository,
        padding: const EdgeInsets.all(10),
        indicatorBuilder: (context, status) {
          return CustomLoadingMoreWidget(context, status, retry: () {
            _repository.refresh(true);
          });
        },
      )),
    );
  }

  @override
  bool get wantKeepAlive => true;
}

class _EditorArticleRepository extends LoadingMoreBase<EditorArticle> {
  final int categoryId;

  _EditorArticleRepository(this.categoryId);

  int _page = 1;
  bool _hasMore = true;

  @override
  Future<bool> refresh([bool notifyStateChanged = false]) {
    _page = 1;
    _hasMore = true;
    return super.refresh(notifyStateChanged);
  }

  @override
  Future<bool> loadData([bool isLoadMoreAction = false]) async {
    if (_page == 1) clear();
    final list = await MyNewApiByEditorArticles().request(RequestParams(
        showDefaultLoading: false,
        data: {
          "categoryId": "$categoryId",
          "pageId": "$_page",
          "pageSize": "10"
        }));
    if (list.isNotEmpty) {
      addAll(list);
      _page++;
      _hasMore = list.length >= 10;
      return true;
    }
    //空数据也视为加载成功(显示"暂时没有数据"),而不是报错
    _hasMore = false;
    return true;
  }

  @override
  bool get hasMore => _hasMore;
}

///发布时间转相对时间
String _formatPublishTime(String raw) {
  final time = DateTime.tryParse(raw.replaceFirst(' ', 'T'));
  if (time == null) return raw;
  final diff = DateTime.now().difference(time);
  if (diff.inMinutes < 1) return '刚刚';
  if (diff.inMinutes < 60) return '${diff.inMinutes}分钟前';
  if (diff.inHours < 24) return '${diff.inHours}小时前';
  if (diff.inDays < 30) return '${diff.inDays}天前';
  return raw.split(' ').first;
}

///一篇文章卡片
class _EditorArticleCard extends StatelessWidget {
  final EditorArticle article;

  const _EditorArticleCard(this.article);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          //头部:头像+昵称+时间
          Row(
            children: [
              SizedBox(
                width: 38,
                height: 38,
                child: ClipOval(
                  child: SimpleImage(url: article.avatar),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(article.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: context.isDarkModel
                                ? Colors.white
                                : const Color(0xFF333333))),
                    const SizedBox(height: 2),
                    Text(_formatPublishTime(article.publishTime),
                        style: const TextStyle(
                            fontSize: 11, color: Colors.grey)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          //推荐语
          if (article.content.isNotEmpty)
            Text(article.content,
                style: TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: context.isDarkModel
                        ? Colors.white70
                        : const Color(0xFF333333))),
          //种草图片 九宫格
          if (article.sharePic.isNotEmpty) ...[
            const SizedBox(height: 10),
            _buildPicGrid(context),
          ],
          //商品卡
          if (article.goods.isNotEmpty) ...[
            const SizedBox(height: 10),
            ...article.goods.map((g) => _EditorGoodsCard(g)),
          ],
        ],
      ),
    );
  }

  Widget _buildPicGrid(BuildContext context) {
    final pics = article.sharePic.take(9).toList();
    return LayoutBuilder(builder: (context, c) {
      const spacing = 4.0;
      const columns = 3;
      final size = (c.maxWidth - spacing * (columns - 1)) / columns;
      return Wrap(
        spacing: spacing,
        runSpacing: spacing,
        children: pics
            .map((p) => GestureDetector(
                  onTap: () =>
                      _preview(context, pics, pics.indexOf(p)),
                  child: SizedBox(
                    width: size,
                    height: size,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: SimpleImage(url: p),
                    ),
                  ),
                ))
            .toList(),
      );
    });
  }

  Future<void> _preview(
      BuildContext context, List<String> pics, int index) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _EditorPicPreviewPage(pics: pics, initialIndex: index),
      ),
    );
  }
}

///种草图片大图预览
class _EditorPicPreviewPage extends StatelessWidget {
  final List<String> pics;
  final int initialIndex;

  const _EditorPicPreviewPage({required this.pics, required this.initialIndex});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('$initialIndex/${pics.length}'),
      ),
      body: PageView.builder(
        itemCount: pics.length,
        controller: PageController(initialPage: initialIndex),
        itemBuilder: (context, index) {
          return Center(
            child: InteractiveViewer(
              child: SizedBox.expand(
                child: SimpleImage(url: pics[index]),
              ),
            ),
          );
        },
      ),
    );
  }
}

///文章内商品卡片
class _EditorGoodsCard extends StatelessWidget {
  final EditorGoods goods;

  const _EditorGoodsCard(this.goods);

  @override
  Widget build(BuildContext context) {
    final salesText = goods.xiaoliang >= 10000
        ? '已售${(goods.xiaoliang / 10000).toStringAsFixed(0)}万+'
        : '已售${goods.xiaoliang}+';
    return GestureDetector(
      onTap: () {
        NavigatorUtil.gotoGoodsDetailPage(context, goods.id, newViewPage: true,
            product: NavigatorUtil.productFromEditor(goods));
      },
      child: Container(
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: context.isDarkModel
              ? const Color(0xFF2E2E2E)
              : const Color(0xFFF7F8FA),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 76,
              height: 76,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SimpleImage(url: goods.pic),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(goods.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 13,
                          height: 1.3,
                          color: context.isDarkModel
                              ? Colors.white
                              : const Color(0xFF333333))),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text.rich(TextSpan(children: [
                        const TextSpan(
                            text: '券后¥',
                            style: TextStyle(
                                fontSize: 11,
                                color: Color.fromRGBO(252, 54, 74, 1.0))),
                        TextSpan(
                            text: '${goods.jiage}',
                            style: const TextStyle(
                                fontSize: 16,
                                color: Color.fromRGBO(252, 54, 74, 1.0),
                                fontWeight: FontWeight.bold)),
                      ])),
                      const SizedBox(width: 6),
                      if (goods.quanJine > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            border: Border.all(
                                color: const Color.fromRGBO(252, 54, 74, 1.0)),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: Text('券${goods.quanJine}元',
                              style: const TextStyle(
                                  fontSize: 10,
                                  color: Color.fromRGBO(252, 54, 74, 1.0))),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (num.tryParse(goods.yuanjia) != null &&
                          num.tryParse(goods.yuanjia)! > goods.jiage)
                        Text('¥${goods.yuanjia}',
                            style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey[400],
                                decoration: TextDecoration.lineThrough)),
                      const SizedBox(width: 8),
                      Text(salesText,
                          style: const TextStyle(
                              fontSize: 11, color: Colors.grey)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: const Color.fromRGBO(252, 54, 74, 1.0),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Text('立即抢',
                  style: TextStyle(fontSize: 12, color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }
}
