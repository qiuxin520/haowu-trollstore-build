part of '../index.dart';

class RightWidgetItme extends ConsumerWidget {
  final Subcategory item;
  final Category category;

  const RightWidgetItme({required this.item, required this.category, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GestureDetector(
      onTap: () {
        context.navToWidget(to: CategoryListPage(category: category, subcategory: item));
      },
      child: Column(
        children: <Widget>[
          ExtendedImageWidget(
            src: item.scpic,
            width: 60,
            height: 60,
            radius: BorderRadius.circular(60),
          ),
          const SizedBox(height: 6),
          Text(item.subcname, style: const TextStyle(fontSize: 13, color: Color(0xFF333333)))
        ],
      ),
    );
  }
}
