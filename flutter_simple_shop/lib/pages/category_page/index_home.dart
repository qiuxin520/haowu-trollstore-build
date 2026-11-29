part of '../index.dart';

class CategoryIndexPage extends ConsumerStatefulWidget {
  const CategoryIndexPage({super.key});

  @override
  CategoryIndexPageState createState() => CategoryIndexPageState();
}

class CategoryIndexPageState extends ConsumerState<CategoryIndexPage> {
  int current = 0;

  /// 顶部红色渐变搜索栏(参考站/classify样式)
  Widget _renderHeader() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFFF1F4B), Color(0xFFFE3B35)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
      ),
      padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 8),
      child: GestureDetector(
        onTap: () {
          context.navToWidget(to: const SearchPage());
        },
        child: Container(
          height: 36,
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: (Colors.white),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              const Icon(Icons.search, size: 18, color: Color(0xFF999999)),
              const SizedBox(width: 6),
              Text('输入商品名称或粘贴宝贝标题搜索',
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade500)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: EditePageHandle(
        child: Builder(builder: (context) {
          final categorys = ref.watch(categoryRiverpod.select((value) => value.categorys));
          final current = ref.watch(categoryRiverpod.select((value) => value.current));
          if (categorys.isEmpty) {
            return const Center(child: Text('没有数据'));
          }
          return Column(
            children: [
              _renderHeader(),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    //左侧分类栏
                    Container(
                      width: 90,
                      color: const Color(0xFFF7F8FA),
                      child: ListView.builder(
                          padding: EdgeInsets.zero,
                          itemCount: categorys.length,
                          itemBuilder: (context, index) {
                            return GestureDetector(
                              onTap: () => ref.read(categoryRiverpod).setCurrent(categorys[index]),
                              child: LeftWidgetItem(item: categorys[index], isCurrent: current.cid == categorys[index].cid),
                            );
                          }),
                    ),
                    //右侧子分类网格
                    Expanded(
                      child: Container(
                        color: (Colors.white),
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              WaterfallFlow.builder(
                                padding: const EdgeInsets.all(kDefaultPadding),
                                gridDelegate: SliverWaterfallFlowDelegateWithFixedCrossAxisCount(crossAxisCount: context.isDesktop ? 5 : 3, mainAxisSpacing: 16, crossAxisSpacing: 20),
                                itemBuilder: (context, sIndex) {
                                  return RightWidgetItme(category: current, item: current.subcategories[sIndex]);
                                },
                                itemCount: (current.subcategories).length,
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                              )
                            ],
                          ),
                        ),
                      ),
                    )
                  ],
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}
