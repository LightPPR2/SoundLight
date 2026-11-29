import 'package:dio/dio.dart';

/// Resultado de pesquisa do YouTube (apenas metadados).
class YoutubeVideo {
  final String id;
  final String title;
  final String channel;
  final String thumbnailUrl;

  const YoutubeVideo({
    required this.id,
    required this.title,
    required this.channel,
    required this.thumbnailUrl,
  });
}

class YoutubeServiceException implements Exception {
  final String message;

  const YoutubeServiceException(this.message);

  @override
  String toString() => message;
}

class YoutubeService {
  YoutubeService({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;

  /// Chave da YouTube Data API v3, informada na compilação:
  /// flutter build apk --dart-define=YOUTUBE_API_KEY=sua_chave
  static const String _apiKey = String.fromEnvironment('YOUTUBE_API_KEY');

  static const String _searchUrl =
      'https://www.googleapis.com/youtube/v3/search';

  bool get hasApiKey => _apiKey.isNotEmpty;

  /// Pesquisa vídeos pela API oficial do YouTube.
  Future<List<YoutubeVideo>> search(String query, {int maxResults = 15}) async {
    final text = query.trim();
    if (text.isEmpty) return [];

    if (!hasApiKey) {
      throw const YoutubeServiceException(
        'Chave da API do YouTube não configurada. '
        'Compile com --dart-define=YOUTUBE_API_KEY=sua_chave.',
      );
    }

    try {
      final response = await _dio.get<Map<String, dynamic>>(
        _searchUrl,
        queryParameters: {
          'part': 'snippet',
          'type': 'video',
          'maxResults': maxResults,
          'q': text,
          'key': _apiKey,
        },
      );

      final items = (response.data?['items'] as List<dynamic>?) ?? [];
      final videos = <YoutubeVideo>[];

      for (final item in items) {
        final map = item as Map<String, dynamic>;
        final id = (map['id'] as Map<String, dynamic>?)?['videoId'] as String?;
        final snippet = map['snippet'] as Map<String, dynamic>?;
        if (id == null || snippet == null) continue;

        final thumbs = snippet['thumbnails'] as Map<String, dynamic>?;
        final thumb = (thumbs?['medium'] ?? thumbs?['default'])
            as Map<String, dynamic>?;

        videos.add(
          YoutubeVideo(
            id: id,
            title: (snippet['title'] as String?) ?? 'Sem título',
            channel: (snippet['channelTitle'] as String?) ?? '',
            thumbnailUrl: (thumb?['url'] as String?) ?? '',
          ),
        );
      }

      return videos;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 403) {
        throw const YoutubeServiceException(
          'Acesso negado pela API do YouTube (chave inválida ou cota excedida).',
        );
      }
      throw const YoutubeServiceException(
        'Não foi possível pesquisar no YouTube. Verifique sua conexão.',
      );
    }
  }

  /// Extrai o ID do vídeo de um link do YouTube. Retorna null se não for válido.
  static String? extractVideoId(String input) {
    final text = input.trim();

    // Já é um ID de 11 caracteres.
    if (RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(text)) return text;

    final uri = Uri.tryParse(text);
    if (uri == null || uri.host.isEmpty) return null;

    final host = uri.host.toLowerCase();

    if (host == 'youtu.be' || host == 'www.youtu.be') {
      final id = uri.pathSegments.isNotEmpty ? uri.pathSegments.first : '';
      return RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(id) ? id : null;
    }

    final isYoutube = host == 'youtube.com' || host.endsWith('.youtube.com');
    if (!isYoutube) return null;

    final v = uri.queryParameters['v'];
    if (v != null && RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(v)) return v;

    // Formatos /embed/ID, /shorts/ID e /live/ID.
    final segments = uri.pathSegments;
    if (segments.length >= 2 &&
        const ['embed', 'shorts', 'live'].contains(segments.first)) {
      final id = segments[1];
      if (RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(id)) return id;
    }

    return null;
  }

  /// Indica se o texto é um link (ou ID) válido do YouTube.
  static bool isYoutubeLink(String input) => extractVideoId(input) != null;
}
