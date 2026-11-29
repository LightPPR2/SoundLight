import 'package:youtube_explode_dart/youtube_explode_dart.dart';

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
  YoutubeService();

  /// Mantido como true para compatibilidade caso a UI verifique antes de buscar.
  bool get hasApiKey => true;

  /// Pesquisa vídeos diretamente via youtube_explode_dart (sem precisar de API Key).
  Future<List<YoutubeVideo>> search(String query, {int maxResults = 15}) async {
    final text = query.trim();
    if (text.isEmpty) return [];

    final yt = YoutubeExplode();
    try {
      final results = await yt.search.search(text);
      return results.take(maxResults).map((v) {
        return YoutubeVideo(
          id: v.id.value,
          title: v.title,
          channel: v.author,
          thumbnailUrl: v.thumbnails.mediumResUrl,
        );
      }).toList();
    } catch (e) {
      throw const YoutubeServiceException(
        'Não foi possível pesquisar no YouTube. Verifique sua conexão.',
      );
    } finally {
      yt.close();
    }
  }

  /// Extrai a URL direta de áudio e metadados de um vídeo do YouTube localmente.
  static Future<({
    Uri streamUri,
    String title,
    String extension,
    int sizeBytes,
  })> getAudioStreamInfo(String input) async {
    final videoId = extractVideoId(input);
    if (videoId == null) {
      throw const YoutubeServiceException('Link do YouTube inválido.');
    }

    final yt = YoutubeExplode();
    try {
      final video = await yt.videos.get(videoId);
      final manifest = await yt.videos.streamsClient.getManifest(
        videoId,
        ytClients: [YoutubeApiClient.androidVr, YoutubeApiClient.ios],
      );

      final audioStreams = manifest.audioOnly.toList();
      if (audioStreams.isEmpty) {
        throw const YoutubeServiceException(
          'Nenhum fluxo de áudio encontrado para este vídeo.',
        );
      }

      final m4aStreams = audioStreams
          .where((s) => s.container.name.toLowerCase() == 'mp4')
          .toList();

      final bestStream = m4aStreams.isNotEmpty
          ? m4aStreams.withHighestBitrate()
          : audioStreams.withHighestBitrate();

      final ext = bestStream.container.name.toLowerCase() == 'mp4'
          ? 'm4a'
          : bestStream.container.name.toLowerCase();

      return (
        streamUri: bestStream.url,
        title: video.title,
        extension: ext,
        sizeBytes: bestStream.size.totalBytes,
      );
    } catch (e) {
      if (e is YoutubeServiceException) rethrow;
      throw YoutubeServiceException('Falha ao extrair áudio do YouTube: $e');
    } finally {
      yt.close();
    }
  }

  /// Extrai o ID do vídeo de um link do YouTube. Retorna null se não for válido.
  static String? extractVideoId(String input) {
    final text = input.trim();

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

