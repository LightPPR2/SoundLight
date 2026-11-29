enum MusicSource { local, url, youtube }

enum MediaKind { audio, video }

class Music {
  final String id;
  final String title;
  final String artist;

  /// Caminho do arquivo local, URL direta ou ID do vídeo do YouTube.
  final String path;

  final MusicSource source;
  final MediaKind kind;
  final Duration duration;

  /// Caminho ou URL da capa. Se nulo, a interface usa um ícone nativo.
  final String? coverPath;

  const Music({
    required this.id,
    required this.title,
    required this.path,
    required this.source,
    this.artist = 'Artista desconhecido',
    this.kind = MediaKind.audio,
    this.duration = Duration.zero,
    this.coverPath,
  });

  Music copyWith({
    String? id,
    String? title,
    String? artist,
    String? path,
    MusicSource? source,
    MediaKind? kind,
    Duration? duration,
    String? coverPath,
  }) {
    return Music(
      id: id ?? this.id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      path: path ?? this.path,
      source: source ?? this.source,
      kind: kind ?? this.kind,
      duration: duration ?? this.duration,
      coverPath: coverPath ?? this.coverPath,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'artist': artist,
      'path': path,
      'source': source.name,
      'kind': kind.name,
      'durationMs': duration.inMilliseconds,
      'coverPath': coverPath,
    };
  }

  factory Music.fromJson(Map<String, dynamic> json) {
    return Music(
      id: json['id'] as String,
      title: json['title'] as String,
      artist: (json['artist'] as String?) ?? 'Artista desconhecido',
      path: json['path'] as String,
      source: MusicSource.values.firstWhere(
        (s) => s.name == json['source'],
        orElse: () => MusicSource.local,
      ),
      kind: MediaKind.values.firstWhere(
        (k) => k.name == json['kind'],
        orElse: () => MediaKind.audio,
      ),
      duration: Duration(milliseconds: (json['durationMs'] as int?) ?? 0),
      coverPath: json['coverPath'] as String?,
    );
  }

  @override
  bool operator ==(Object other) => other is Music && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
