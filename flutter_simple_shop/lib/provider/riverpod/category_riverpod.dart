part of '../index.dart';

extension CategoryRiverpodEx on WidgetRef {
  IList<Category> get categorys =>
      watch(categoryRiverpod.select((value) => value.categorys));
}

final categoryRiverpod = ChangeNotifierProvider((ref) => CategoryState());

/// 分类数据本地缓存键(带版本号,将来结构变更升级 key 避免解析旧数据崩溃)。
/// 冷启动先把上次数据灌进界面(秒开),再后台拉网络覆盖,失败时静默保留缓存。
const _kCategoryCacheKey = 'category_super_cache_v1';

class CategoryState extends ChangeNotifier {
  IList<Category> categorys = const IListConst([]);

  /// 首帧可能还没读到缓存,给个空占位避免 build 时 LateInitializationError;
  /// 缓存/网络到达后会被真实分类替换。
  Category current = const Category();

  Category? currentWithProductList;

  Subcategory? currentSubCategory;

  IList<BlogCategory> blogCategorys = const IListConst([]);

  IList<JdOrPddCategory> jdCategory = const IListConst([]);

  /// 是否已灌入缓存(用于缓存优先渲染,避免首帧空窗)
  bool loadedFromCache = false;

  /// 加载分类数据:缓存优先 + 后台刷新。
  /// 1) 先读本地缓存 synchronously 灌入界面,分类页可秒开;
  /// 2) 再后台拉网络,成功后覆盖并回写缓存;
  /// 3) 网络失败时静默保留缓存(界面仍可用),不抛错阻塞启动。
  Future<IList<Category>> init() async {
    // 1. 缓存优先
    try {
      final sp = await SharedPreferences.getInstance();
      final raw = sp.getString(_kCategoryCacheKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = await decodeJsonSmart(raw);
        if (decoded is List && decoded.isNotEmpty) {
          final cached = decoded
              .map((e) => Category.fromJson(e as Map<String, dynamic>))
              .toList();
          categorys = cached.lock;
          current = cached.first;
          loadedFromCache = true;
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint('分类缓存读取失败: $e');
    }

    // 2. 后台拉网络覆盖
    try {
      final result = await MyNewApiByCategoryApi()
          .request(const RequestParams(showDefaultLoading: false));
      if (result.isNotEmpty) {
        categorys = result.lock;
        // 保留用户当前选中的分类(缓存里若已切到其它类目,刷新后不应跳回第一个)
        final curCid = current.cid;
        final matched = result.firstWhere(
          (c) => c.cid == curCid,
          orElse: () => result.first,
        );
        current = matched;
        // 3. 回写缓存(异步,失败静默)
        _writeCache(result);
      }
      notifyListeners();
    } catch (e, s) {
      // 静默降级:有缓存保留缓存,无缓存则分类页显示骨架屏/空态,均不抛异常
      // (init 被 application 以 fire-and-forget 方式调用,不能抛未捕获异常)
      debugPrint('分类网络刷新失败,保留缓存: $e');
    }
    return categorys;
  }

  Future<void> _writeCache(List<Category> data) async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(
        _kCategoryCacheKey,
        jsonEncode(data.map((c) => c.toJson()).toList()),
      );
    } catch (e) {
      debugPrint('分类缓存写入失败: $e');
    }
  }

  void setCurrent(Category category) {
    current = category;
    notifyListeners();
  }

  void setCurrentWithProductList(Category category) {
    currentWithProductList = category;
    notifyListeners();
  }

  void setCurrentSubCategory(Subcategory subcategory) {
    currentSubCategory = subcategory;
    notifyListeners();
  }

  int getIndexWithCategory(Category category) {
    return categorys.indexWhere((element) => element.cid == category.cid);
  }

  Category getCategoryByIndex(int index) {
    return categorys[index];
  }
}
