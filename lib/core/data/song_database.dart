import 'song.dart';

/// 曲目数据库：定数、名称、谱师等静态信息。
///
/// 数据由 `assets/data/songdata.json` 加载（来源于 phi-plugin 4.1.0.1 的
/// `info.csv`，见项目 README 的数据来源说明）。
class SongDatabase {
  SongDatabase._(this._byId, this.songs);

  final Map<String, Song> _byId;

  /// 所有曲目（按 JSON 中的顺序）。
  final List<Song> songs;

  factory SongDatabase.fromJson(Map<String, dynamic> json) {
    final rawSongs = json['songs'] as Map<String, dynamic>;
    final byId = <String, Song>{};
    final list = <Song>[];
    rawSongs.forEach((key, value) {
      final song = Song.fromJson(value as Map<String, dynamic>);
      byId[key] = song;
      list.add(song);
    });
    return SongDatabase._(byId, List.unmodifiable(list));
  }

  int get length => songs.length;

  bool get isEmpty => songs.isEmpty;

  /// 按定数表 id 精确查找。
  Song? operator [](String id) => _byId[id];

  /// 用存档中的原始 id 查找曲目。
  ///
  /// 存档 id 形如 `MARENOL.LeaF.0`（曲名.作者.版本），而定数表 id 形如
  /// `MARENOL.LeaF`。曲名或作者本身可能包含 `.`，因此这里从最长的前缀
  /// 开始逐级尝试，避免误拆。
  Song? find(String rawId) {
    final direct = _byId[rawId];
    if (direct != null) return direct;

    final parts = rawId.split('.');
    for (var length = parts.length - 1; length >= 1; length--) {
      final candidate = parts.sublist(0, length).join('.');
      final song = _byId[candidate];
      if (song != null) return song;
    }
    return null;
  }

  /// 按曲名、作者、id 模糊搜索。
  List<Song> search(String keyword) {
    final query = keyword.trim().toLowerCase();
    if (query.isEmpty) return const [];
    return songs.where((song) {
      return song.name.toLowerCase().contains(query) ||
          song.composer.toLowerCase().contains(query) ||
          song.id.toLowerCase().contains(query);
    }).toList(growable: false);
  }

  /// 所有拥有某难度的曲目。
  List<Song> withDifficulty(Difficulty difficulty) =>
      songs.where((s) => s.hasDifficulty(difficulty)).toList(growable: false);
}
