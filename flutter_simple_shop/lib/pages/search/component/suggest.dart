part of '../../index.dart';

final _riverpodSuggest = FutureProvider((ref) => MyNewApiByHotSearch()
    .request(const RequestParams(showDefaultLoading: false)));

///实时热搜榜(参考大淘客CMS搜索页样式)
///顶部琥珀色渐变标题条 + 排名列表(前三名带红橙色序号方块,新品带"新"角标)
class Suggest extends ConsumerWidget {
  const Suggest({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          //标题条(琥珀色渐变)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xFFFFE9C8).withValues(alpha: 0.9),
                  const Color(0xFFFFF6E8).withValues(alpha: 0.4),
                ],
              ),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('🔥', style: TextStyle(fontSize: 15)),
                SizedBox(width: 4),
                Text('实时热搜',
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFB26A00))),
              ],
            ),
          ),
          ref.watch(_riverpodSuggest).when(
                data: (list) {
                  if (list.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('暂无数据'),
                    );
                  }
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                    child: Column(
                      children:
                          list.asMap().entries
                              .map((en) => _renderItem(en.value, en.key + 1, context, ref))
                              .toList(),
                    ),
                  );
                },
                error: (e, s) => RiverpodErrorWidget(
                      message: '加载热搜榜单失败',
                      retry: () {
                        ref.invalidate(_riverpodSuggest);
                      },
                    ),
                loading: () => const Padding(
                      padding: EdgeInsets.all(16.0),
                      child: MyLoading(),
                    ).center,
                skipLoadingOnRefresh: false),
        ],
      ),
    );
  }

  ///排名序号:前三名红橙色方块,其余橙色数字
  Widget _rankBadge(int rank) {
    const topColors = [
      Color(0xFFFF4D3A),
      Color(0xFFFF7A2E),
      Color(0xFFFFA53D),
    ];
    if (rank <= 3) {
      return Container(
        width: 18,
        height: 18,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: topColors[rank - 1],
          borderRadius: BorderRadius.circular(3),
        ),
        child: Text('$rank',
            style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.bold)),
      );
    }
    return SizedBox(
      width: 18,
      child: Text('$rank',
          textAlign: TextAlign.center,
          style: const TextStyle(
              color: Color(0xFFFF8C2E),
              fontSize: 12,
              fontWeight: FontWeight.bold)),
    );
  }

  Widget _renderItem(HotSearchWorlds item, int rank, BuildContext context, WidgetRef ref) {
    //上游 rankNum 字段本身乱序(4/3倒置、11/10倒置、甚至重复17),且列表已按
    //hotValue 严格降序,直接用列表位置作为名次,显示 1,2,3... 连续正确。
    final keyword = (item.theme?.isNotEmpty ?? false)
        ? item.theme!
        : (item.words ?? '');
    if (keyword.isEmpty) return const SizedBox.shrink();
    return InkWell(
      onTap: () {
        context.navToWidget(to: SearchListIndex(value: keyword));
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            _rankBadge(rank),
            const SizedBox(width: 10),
            Expanded(
              child: Text(keyword,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14)),
            ),
            if (item.label!.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(left: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                    border: Border.all(color: const Color(0xFFFF8C2E)),
                    borderRadius: BorderRadius.circular(3)),
                child: Text(item.label!,
                    style: const TextStyle(
                        fontSize: 9, color: Color(0xFFFF8C2E))),
              ),
          ],
        ),
      ),
    );
  }
}
