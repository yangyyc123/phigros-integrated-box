import 'package:material_ui/material_ui.dart';

import '../../app_state.dart';
import '../../core/data/score.dart';
import '../../core/data/song.dart';
import '../../core/data/song_database.dart';
import '../../core/rks/rks_calculator.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// rks 计算器：单曲 rks、收歌所需 ACC、目标 rks 反推。
class CalculatorPage extends StatefulWidget {
  const CalculatorPage({super.key, required this.state});

  final AppState state;

  @override
  State<CalculatorPage> createState() => _CalculatorPageState();
}

class _CalculatorPageState extends State<CalculatorPage> {
  Song? _song;
  Difficulty _difficulty = Difficulty.in_;
  double _accuracy = 100;
  final TextEditingController _accController =
      TextEditingController(text: '100.00');
  final TextEditingController _targetController =
      TextEditingController(text: '15.00');

  @override
  void dispose() {
    _accController.dispose();
    _targetController.dispose();
    super.dispose();
  }

  double? get _chartConstant => _song?.constantOf(_difficulty);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('rks 计算器')),
      body: ListenableBuilder(
        listenable: widget.state,
        builder: (context, _) {
          final database = widget.state.songDatabase;
          if (database == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _songCard(database),
                    const SizedBox(height: 16),
                    _accuracyCard(),
                    const SizedBox(height: 16),
                    _resultCard(),
                    const SizedBox(height: 16),
                    _targetCard(),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _songCard(SongDatabase database) {
    final theme = Theme.of(context);
    final song = _song;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '选择曲目',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () async {
                    final picked = await _pickSong(database);
                    if (picked != null) {
                      setState(() {
                        _song = picked;
                        if (!picked.hasDifficulty(_difficulty)) {
                          _difficulty = picked.availableDifficulties.first;
                        }
                      });
                    }
                  },
                  icon: const Icon(Icons.search, size: 16),
                  label: const Text('选择曲目'),
                ),
              ],
            ),
            if (song == null)
              Text(
                '还没有选择曲目。点击右上角「选择曲目」开始计算。',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    song.name,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${song.composer} · ${song.chapter ?? '未知章节'}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final d in song.availableDifficulties)
                        ChoiceChip(
                          label: Text(
                            '${d.label}  ${(song.constantOf(d) ?? 0).toStringAsFixed(1)}',
                          ),
                          selected: _difficulty == d,
                          onSelected: (_) => setState(() => _difficulty = d),
                          selectedColor: difficultyColor(d.label)
                              .withValues(alpha: 0.24),
                          showCheckmark: false,
                        ),
                    ],
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _accuracyCard() {
    final theme = Theme.of(context);
    final constant = _chartConstant;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '准确率 ACC',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                SizedBox(
                  width: 110,
                  child: TextField(
                    controller: _accController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    textAlign: TextAlign.right,
                    decoration: const InputDecoration(suffixText: '%'),
                    onSubmitted: (value) {
                      final parsed = double.tryParse(value);
                      if (parsed != null) {
                        _accuracy = parsed.clamp(0, 100);
                        _accController.text =
                            _accuracy.toStringAsFixed(2);
                        setState(() {});
                      }
                    },
                  ),
                ),
              ],
            ),
            Slider(
              value: _accuracy.clamp(0, 100),
              min: 0,
              max: 100,
              divisions: 10000,
              label: '${_accuracy.toStringAsFixed(2)}%',
              onChanged: constant == null
                  ? null
                  : (value) {
                      setState(() {
                        _accuracy = value;
                        _accController.text = value.toStringAsFixed(2);
                      });
                    },
            ),
            if (constant == null)
              Text(
                '请先选择曲目后再调整 ACC。',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _resultCard() {
    final theme = Theme.of(context);
    final constant = _chartConstant;
    final rks = constant == null ? 0.0 : singleRks(constant, _accuracy);
    final score = Score(
      songId: _song?.id ?? '',
      difficulty: _difficulty,
      score: (_accuracy * 10000).round().clamp(0, 1000000),
      accuracy: _accuracy,
      fullCombo: _accuracy >= 100,
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '单曲 rks',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    rks.toStringAsFixed(3),
                    style: const TextStyle(
                      fontSize: 40,
                      height: 1.05,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    constant == null
                        ? '选择曲目后显示'
                        : '定数 ${constant.toStringAsFixed(1)} · 估算分数 ${score.score}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            StatusBadge(status: score.status),
          ],
        ),
      ),
    );
  }

  Widget _targetCard() {
    final theme = Theme.of(context);
    final constant = _chartConstant;
    final target = double.tryParse(_targetController.text) ?? 0;
    final needed = constant == null ? null : expectedAccuracy(constant, target);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '反算：达到目标单曲 rks 所需 ACC',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                SizedBox(
                  width: 120,
                  child: TextField(
                    controller: _targetController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: '目标 rks'),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 16),
                if (needed != null && constant != null)
                  Expanded(
                    child: Text(
                      needed > 100
                          ? '该定数无法达到此 rks（需要 ${needed.toStringAsFixed(2)}% ACC）'
                          : '需要 ${needed.toStringAsFixed(2)}% ACC',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: needed > 100
                            ? theme.colorScheme.error
                            : theme.colorScheme.primary,
                      ),
                    ),
                  )
                else
                  Text(
                    '请先选择曲目',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<Song?> _pickSong(SongDatabase database) async {
    final controller = TextEditingController();
    var query = '';
    final result = await showDialog<Song>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            final list = database.songs
                .where((s) =>
                    query.isEmpty ||
                    s.name.toLowerCase().contains(query) ||
                    s.composer.toLowerCase().contains(query))
                .take(200)
                .toList();
            return AlertDialog(
              title: const Text('选择曲目'),
              content: SizedBox(
                width: 480,
                height: 420,
                child: Column(
                  children: [
                    TextField(
                      controller: controller,
                      autofocus: true,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search, size: 18),
                        hintText: '搜索曲名 / 作者',
                      ),
                      onChanged: (value) => setState(
                        () => query = value.trim().toLowerCase(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: ListView.builder(
                        itemCount: list.length,
                        itemBuilder: (context, index) {
                          final song = list[index];
                          return ListTile(
                            dense: true,
                            title: Text(song.name),
                            subtitle: Text(
                              '${song.composer} · IN '
                              '${(song.constantOf(Difficulty.in_) ?? 0).toStringAsFixed(1)}',
                            ),
                            onTap: () => Navigator.of(context).pop(song),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('取消'),
                ),
              ],
            );
          },
        );
      },
    );
    controller.dispose();
    return result;
  }
}
