part of '../../index.dart';

/// 搜索关键字组件:展示「搜索发现」热词胶囊,每 8 秒自动轮换下一批热词。
class SearchKeyWorlds extends ConsumerStatefulWidget {
  const SearchKeyWorlds({super.key});

  @override
  SearchKeyWorldsState createState() => SearchKeyWorldsState();
}

class SearchKeyWorldsState extends ConsumerState<SearchKeyWorlds> {
  static const _pageSize = 10;
  static const _rotateInterval = Duration(seconds: 8);

  List<String> _allWords = const []; //热词池(接口返回的全量)
  List<String> _keyWorlds = List.generate(_pageSize, (_) => '        ');
  int _offset = 0;
  Timer? _rotateTimer;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      try {
        final result = await MySearchKeyWordApi()
            .request(const RequestParams(showDefaultLoading: false));
        if (mounted && result.isNotEmpty) {
          setState(() {
            _allWords = result;
            _keyWorlds = result.take(_pageSize).toList();
          });
          //热词超过一页才启动自动轮换
          if (_allWords.length > _pageSize) _startRotate();
        }
      } catch (_) {
        // 热词加载失败保留占位,不影响搜索主流程
      }
    });
  }

  ///每 8 秒滚动切换下一批热词,到末尾从头循环
  void _startRotate() {
    _rotateTimer?.cancel();
    _rotateTimer = Timer.periodic(_rotateInterval, (_) {
      if (!mounted || _allWords.isEmpty) return;
      setState(() {
        _offset = (_offset + _pageSize) % _allWords.length;
        final batch = <String>[];
        for (var i = 0; i < _pageSize; i++) {
          batch.add(_allWords[(_offset + i) % _allWords.length]);
        }
        _keyWorlds = batch;
      });
    });
  }

  @override
  void dispose() {
    _rotateTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '搜索发现',
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(
              height: 12,
            ),
            Wrap(
              spacing: 5,
              runSpacing: 2,
              children: _keyWorlds.map(_item).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _item(String item) {
    return InkWell(
      onTap: () {
        if (item.trim().isEmpty) {
          return;
        }
        context.navToWidget(to: SearchListIndex(value: item));
      },
      child: Chip(
        label: Text(item),
      ),
    );
  }
}
