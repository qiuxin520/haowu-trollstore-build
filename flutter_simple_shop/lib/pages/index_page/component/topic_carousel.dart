part of '../../index.dart';

/// 大淘客热门活动轮播(兜底方案)
/// 注意:大淘客 goodsLabel 是 90~180px 的小角标图,拉伸当 banner 会严重模糊,
/// 所以这里用渐变色卡片+活动名文字展示,点击进活动商品页
class IndexTopicComponentCarousel extends ConsumerWidget {
  final List<DtkActivity> activities;

  const IndexTopicComponentCarousel(this.activities, {super.key});

  ///活动名对应的卡片渐变色(循环使用)
  static const _gradients = [
    [Color(0xFFFF4E00), Color(0xFFFE2E45)],
    [Color(0xFF7C4DFF), Color(0xFF536DFE)],
    [Color(0xFFFFB300), Color(0xFFFF7043)],
    [Color(0xFF26A69A), Color(0xFF00796B)],
    [Color(0xFFEC407A), Color(0xFFAB47BC)],
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = activities.take(8).toList();
    return Swiper(
      itemBuilder: (BuildContext context, int index) {
        final item = shown[index];
        final colors = _gradients[index % _gradients.length];
        return Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(
              gradient: LinearGradient(
                  colors: colors,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight),
              borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.activityName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Text(
                        item.goodsCount > 0
                            ? '精选好物 · 大额补贴 · 共${item.goodsCount}件'
                            : '精选好物 · 大额补贴',
                        style: TextStyle(
                            color: Colors.white.withOpacity(0.85),
                            fontSize: 12)),
                  ],
                ),
              ),
              //大淘客活动角标图(原始小图,按原比例展示不拉伸)
              if (item.goodsLabel.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Image.network(item.goodsLabel,
                      height: 44, fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) =>
                          const SizedBox.shrink()),
                ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18)),
                child: const Text('去抢购',
                    style: TextStyle(
                        color: Color(0xFFFE2E45),
                        fontSize: 13,
                        fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        );
      },
      itemCount: shown.length,
      pagination: const SwiperPagination(),
      onTap: (int index) async {
        final DtkActivity(:activityId, :activityName) = shown[index];
        context.navToWidget(
            to: DtkActivityGoodsPage(
                activityId: activityId, name: activityName));
      },
    );
  }
}
