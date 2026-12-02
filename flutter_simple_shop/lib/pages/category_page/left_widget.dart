part of '../index.dart';

///左侧分类词条的图标映射(cname → 本地 SVG);没配图标的分类保持纯文字
const Map<String, String> kCategorySvgIcons = <String, String>{
  '美食': 'assets/svg/cate/美食.svg',
  '居家日用': 'assets/svg/cate/居家日用.svg',
  '女装': 'assets/svg/cate/女装.svg',
  '美妆': 'assets/svg/cate/美妆.svg',
  '数码家电': 'assets/svg/cate/数码家电.svg',
  '鞋品': 'assets/svg/cate/鞋品.svg',
  '男装': 'assets/svg/cate/男装.svg',
  '内衣': 'assets/svg/cate/内衣.svg',
  '母婴': 'assets/svg/cate/母婴.svg',
  '家装家纺': 'assets/svg/cate/家装家纺.svg',
  '文娱车品': 'assets/svg/cate/文娱车品.svg',
  '配饰': 'assets/svg/cate/配饰.svg',
  '箱包': 'assets/svg/cate/箱包.svg',
  '户外运动': 'assets/svg/cate/户外运动.svg',
};

///左侧分类词条的显示文案(cname → 自定义显示名);没配的分类显示原 cname。
///注意:图标/尺寸映射仍按原始 cname 匹配,这里只改展示文字。
const Map<String, String> kCategoryDisplayNames = <String, String>{
  '美食': '零食美食',
  '美妆': '美妆护肤',
  '女装': '女士服装',
  '鞋品': '男女鞋品',
  '男装': '男士服装',
  '内衣': '内衣内裤',
  '母婴': '母婴用品',
  '配饰': '饰品配饰',
  '箱包': '行李箱包',
};

///各 SVG 的渲染容器尺寸。按"实际内容视觉大小一致"标定:
///每个 SVG 内容占画布比例不同(如美食/鞋品留白多),容器尺寸 = 20 / 内容最大边占比,
///使所有图标实际显示的内容大小都约 20px,与"居家日用"一致。
const Map<String, double> kCategorySvgIconSizes = <String, double>{
  '美食': 29,
  '居家日用': 21,
  '女装': 23,
  '美妆': 24,
  '数码家电': 20,
  '鞋品': 26,
  '男装': 20,
  '内衣': 25,
  '母婴': 20,
  '家装家纺': 24,
  '文娱车品': 20,
  '配饰': 20,
  '箱包': 20,
  '户外运动': 24,
};

class LeftWidgetItem extends StatelessWidget {
  final Category item;
  final bool isCurrent;

  const LeftWidgetItem({required this.item, required this.isCurrent, super.key});

  @override
  Widget build(BuildContext context) {
    final svg = kCategorySvgIcons[item.cname];
    final iconSize = kCategorySvgIconSizes[item.cname] ?? 21.0;
    final displayName = kCategoryDisplayNames[item.cname] ?? item.cname;
    //深色模式:选中项背景与右侧内容区同色(#0F0F0F)形成"连通"效果,文字白色;
    //未选中文字用中性灰,避免纯灰发灰看不清。
    final isDark = context.isDarkModel;
    final textColor = isDark
        ? (isCurrent ? Colors.white : const Color(0xFF8E8E8E))
        : (isCurrent ? const Color(0xFF222222) : const Color(0xFF333333));
    final itemBg = isDark
        ? (isCurrent ? const Color(0xFF0F0F0F) : Colors.transparent)
        : (isCurrent ? Colors.white : Colors.transparent);
    return Container(
      height: 50,
      decoration: BoxDecoration(
        color: itemBg,
        border: Border(
          left: BorderSide(
            width: 3,
            color: isCurrent ? const Color(0xFFFE2D40) : Colors.transparent,
          ),
        ),
      ),
      alignment: Alignment.center,
      child: svg != null
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      color: textColor,
                      fontWeight:
                          isCurrent ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                SvgPicture.asset(svg,
                    width: iconSize, height: iconSize),
              ],
            )
          : Text(
              displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                color: textColor,
                fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
              ),
            ),
    );
  }
}
