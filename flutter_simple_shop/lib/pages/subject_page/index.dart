import 'package:dd_js_util/model/models.dart';
import 'package:extended_image/extended_image.dart';
import 'package:flutter/material.dart';
import 'package:loading_more_list_fast/loading_more_list_fast.dart';
import 'package:loading_more_list_library_fast/loading_more_list_library_fast.dart';

import '../../api/new/part.dart';
import '../../widgets/loading/custom_loading_more_widget.dart';
import '../gather_page/index.dart' show GatherItemCard;
import '../../widgets/immersive_status_bar.dart';

/// 专题会场·APP原生页(轮播 link_type=4 banner 落地,参考站 #/custom-activity 的原生版):
/// 数据源 dd_server /api/hdk/subject-items(cmspro activity/hdkActivityItemList,
/// apikey服务端注入),商品点击走 /api/hdk/convert(source=hdk)转自家PID唤起淘宝。
/// [imgUrl] 用轮播图官方素材作头图,无需再调专题信息接口。
class SubjectPage extends StatefulWidget {
  final String id;
  final String title;
  final String imgUrl;

  const SubjectPage({super.key, required this.id, this.title = '', this.imgUrl = ''});

  @override
  State<SubjectPage> createState() => _SubjectPageState();
}

class _SubjectPageState extends State<SubjectPage> {
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final name = widget.title.isNotEmpty ? widget.title : '专题会场';
    return ImmersiveStatusBar(
      color: const Color(0xFFFF7E5F),
      darkIcons: false,
      transparent: true,
      child: Scaffold(
      backgroundColor: dark ? const Color(0xFF121212) : const Color(0xFFF5F6F9),
      body: Column(
        children: [
          // 顶栏(与专题主题色同系的粉红渐变,素材图为主视觉)
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFFFF7E5F), Color(0xFFF4436C)],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
            ),
            child: Column(
              children: [
                SizedBox(height: MediaQuery.of(context).padding.top),
                SizedBox(
                  height: 44,
                  child: Stack(children: [
                    const Positioned(
                        left: 2,
                        top: 0,
                        bottom: 0,
                        child: BackButton(color: Colors.white)),
                    Center(
                      child: Text(name,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.bold)),
                    ),
                  ]),
                ),
              ],
            ),
          ),
          // 官方专题头图(轮播同款素材,点它不重复跳转,纯展示)
          if (widget.imgUrl.isNotEmpty)
            GestureDetector(
              onTap: () {},
              child: SizedBox(
                width: double.infinity,
                child: ExtendedImage.network(
                  widget.imgUrl,
                  fit: BoxFit.cover,
                  cache: true,
                  loadStateChanged: (state) {
                    if (state.extendedImageLoadState == LoadState.failed) {
                      return const SizedBox(height: 0);
                    }
                    return null;
                  },
                ),
              ),
            ),
          // 商品列表(page分页)
          Expanded(
            child: _SubjectListView(key: ValueKey('subject-${widget.id}'), id: widget.id),
          ),
        ],
      ),
    ));
  }
}

/// 单个专题的商品列表(page递增分页,与选品合集的min_id游标不同)
class _SubjectListView extends StatefulWidget {
  final String id;

  const _SubjectListView({super.key, required this.id});

  @override
  State<_SubjectListView> createState() => _SubjectListViewState();
}

class _SubjectListViewState extends State<_SubjectListView> {
  late final _repository = _SubjectRepository(widget.id);

  @override
  Widget build(BuildContext context) {
    return LoadingMoreCustomScrollView(
      slivers: [
        LoadingMoreSliverList(SliverListConfig<GatherItem>(
            itemBuilder: (ctx, item, index) => GatherItemCard(item),
            sourceList: _repository,
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 16),
            indicatorBuilder: (context, status) {
              return CustomLoadingMoreWidgetWithSliver(
                context,
                status,
                retry: () {
                  _repository.refresh(true);
                },
              );
            })),
      ],
    );
  }
}

/// 分页仓库:cmspro hdkActivityItemList 用 page/page_size 翻页
class _SubjectRepository extends LoadingMoreBase<GatherItem> {
  final String id;

  _SubjectRepository(this.id);

  int _page = 1;
  static const _pageSize = 20;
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
    try {
      final result = await MyHdkSubjectItemsApi()
          .request(RequestParams(showDefaultLoading: false, data: {
        'id': id,
        'page': '$_page',
        'page_size': '$_pageSize',
      }));
      final list = result.list;
      if (list.isNotEmpty) {
        addAll(list);
        _hasMore = list.length >= _pageSize;
        _page++;
        return true;
      }
      _hasMore = false;
      return true;
    } catch (e) {
      _hasMore = false;
      return isLoadMoreAction;
    }
  }

  @override
  bool get hasMore => _hasMore;
}
