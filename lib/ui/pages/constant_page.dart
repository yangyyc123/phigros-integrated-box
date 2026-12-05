import 'package:material_ui/material_ui.dart';

import '../../app_state.dart';
import '../../core/data/song.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// 定数表页：浏览、搜索、按难度与定数筛选。
class ConstantPage extends StatefulWidget {
  const ConstantPage({super.key, required this.state});

  final AppState state;

  @override
  State<ConstantPage> createState() => _ConstantPageState();
}

class _ConstantPageState extends State<ConstantPage> {
  final TextEditingController _search = TextEditingController();
  Difficulty _difficulty = Difficulty.in_;
  bool _descending = true;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('定数表'),
        actions: [
          IconButton(
            tooltip: _descending ? '从高到低' : '从低到高',
            icon: Icon(_descending ? Icons.sort : Icons.sort_outlined),
            onPressed: () => setState(() => _descending = !_descending),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: widget.state,
        builder: (context, _) {
          final database = widget.state.songDatabase;
          if (widget.state.initializing || database == null) {
            return const Center(child: CircularProgressIndicator());
          }

          final query = _search.text.trim().toLowerCase();
          final songs = database.songs
              .where((song) =>
                  song.hasDifficulty(_difficulty) &&
                  (query.isEmpty ||
                      song.name.toLowerCase().contains(query) ||
                      song.composer.toLowerCase().contains(query) ||
                      (song.chapter ?? '').toLowerCase().contains(query)))
              .toList();

          songs.sort((a, b) {
            final ca = a.constantOf(_difficulty) ?? 0;
            final cb = b.constantOf(_difficulty) ?? 0;
            final cmp = cb.compareTo(ca);
            return _descending ? cmp : -cmp;
          });

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                child: TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search, size: 18),
                    hintText: '搜索曲名 / 作者 / 章节',
                  ),
                ),
              ),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: [
                    for (final d in Difficulty.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(d.label),
                          selected: _difficulty == d,
                          onSelected: (_) => setState(() => _difficulty = d),
                          selectedColor:
                              difficultyColor(d.label).withValues(alpha: 0.24),
                          showCheckmark: false,
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
                child: Row(
                  children: [
                    Text(
                      '${songs.length} 首 · 最高定数 '
                      '${songs.isEmpty ? '-' : (songs.first.constantOf(_difficulty) ?? 0).toStringAsFixed(1)}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                  itemCount: songs.length,
                  separatorBuilder: (_, _) =>
                      const Divider(indent: 12, endIndent: 12, height: 1),
                  itemBuilder: (context, index) => _ConstantTile(
                    song: songs[index],
                    difficulty: _difficulty,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ConstantTile extends StatelessWidget {
  const _ConstantTile({required this.song, required this.difficulty});

  final Song song;
  final Difficulty difficulty;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final constant = song.constantOf(difficulty) ?? 0;
    final charter = song.charters[difficulty];
    return InkWell(
      onTap: () => _showDetail(context),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          song.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      DifficultyBadge(label: difficulty.label),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      song.composer,
                      if (song.chapter != null) song.chapter!,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              constant.toStringAsFixed(1),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (charter != null) ...[
              const SizedBox(width: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 110),
                child: Text(
                  charter,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showDetail(BuildContext context) {
    final theme = Theme.of(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                song.name,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${song.composer} · ${song.chapter ?? '未知章节'}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              for (final d in song.availableDifficulties)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      DifficultyBadge(label: d.label),
                      const SizedBox(width: 10),
                      Text(
                        (song.constantOf(d) ?? 0).toStringAsFixed(1),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        song.charters[d] ?? '—',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
