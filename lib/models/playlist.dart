class Playlist {
  final String id;
  final String name;

  /// IDs das músicas, na ordem de reprodução.
  final List<String> musicIds;

  final DateTime createdAt;

  Playlist({
    required this.id,
    required this.name,
    List<String>? musicIds,
    DateTime? createdAt,
  })  : musicIds = List<String>.unmodifiable(musicIds ?? const <String>[]),
        createdAt = createdAt ?? DateTime.now();

  int get length => musicIds.length;

  bool get isEmpty => musicIds.isEmpty;

  bool contains(String musicId) => musicIds.contains(musicId);

  Playlist copyWith({
    String? id,
    String? name,
    List<String>? musicIds,
    DateTime? createdAt,
  }) {
    return Playlist(
      id: id ?? this.id,
      name: name ?? this.name,
      musicIds: musicIds ?? this.musicIds,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  /// Adiciona uma música ao final. Ignora se já estiver na playlist.
  Playlist addMusic(String musicId) {
    if (contains(musicId)) return this;
    return copyWith(musicIds: [...musicIds, musicId]);
  }

  /// Remove uma música da playlist.
  Playlist removeMusic(String musicId) {
    return copyWith(
      musicIds: musicIds.where((id) => id != musicId).toList(),
    );
  }

  /// Move uma música de uma posição para outra (reordenar).
  Playlist moveMusic(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= musicIds.length) return this;
    final list = [...musicIds];
    final item = list.removeAt(oldIndex);
    final target = newIndex.clamp(0, list.length);
    list.insert(target, item);
    return copyWith(musicIds: list);
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'musicIds': musicIds,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory Playlist.fromJson(Map<String, dynamic> json) {
    return Playlist(
      id: json['id'] as String,
      name: json['name'] as String,
      musicIds: (json['musicIds'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const <String>[],
      createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? ''),
    );
  }

  @override
  bool operator ==(Object other) => other is Playlist && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
