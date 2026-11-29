import 'package:youtube_explode_dart/youtube_explode_dart.dart';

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

  bool get hasApiKey => true;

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

  static Future<({
    Uri streamUri,
    String title,
    String extension,
    int sizeBytes,
    String userAgent,
  })> getStreamInfo(String input, {bool isVideo = false}) async {
    final videoId = extractVideoId(input);
    if (videoId == null) {
      throw const YoutubeServiceException('Link do YouTube inválido.');
    }

    final yt = YoutubeExplode();
    try {
      final video = await yt.videos.get(videoId);

      final candidates = [
        (
          client: YoutubeApiClient.androidVr,
          ua: 'com.google.android.apps.youtube.vr.oculus/1.56.21 (Linux; U; Android 12L; Quest 3 Build/SQ3A.220605.009.A1) gzip',
        ),
        (
          client: YoutubeApiClient.tv,
          ua: 'Mozilla/5.0 (ChromiumStylePlatform) Cobalt/Version',
        ),
        (
          client: YoutubeApiClient.safari,
          ua: 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15',
        ),
        (
          client: YoutubeApiClient.android,
          ua: 'com.google.android.youtube/19.29.37 (Linux; U; Android 14; en_US) gzip',
        ),
      ];

      StreamManifest? manifest;
      String selectedUa = candidates.first.ua;
      Object? lastError;

      for (final item in candidates) {
        try {
          manifest = await yt.videos.streamsClient.getManifest(
            videoId,
            ytClients: [item.client],
          );
          selectedUa = item.ua;
          break;
        } catch (e) {
          lastError = e;
        }
      }

      if (manifest == null) {
        throw YoutubeServiceException(
          'Bloqueado pelo YouTube em todos os clientes: $lastError',
        );
      }

      if (isVideo) {
        final muxedStreams = manifest.muxed.toList();
        if (muxedStreams.isEmpty) {
          throw const YoutubeServiceException(
            'Nenhum fluxo de vídeo encontrado.',
          );
        }
        final bestVideo = muxedStreams.withHighestBitrate();
        return (
          streamUri: bestVideo.url,
          title: video.title,
          extension: 'mp4',
          sizeBytes: bestVideo.size.totalBytes,
          userAgent: selectedUa,
        );
      }

      final audioStreams = manifest.audioOnly.toList();
      if (audioStreams.isEmpty) {
        throw const YoutubeServiceException(
          'Nenhum fluxo de áudio encontrado.',
        );
      }

      final m4aStreams = audioStreams
          .where((s) => s.container.name.toLowerCase() == 'mp4')
          .toList();

      final bestAudio = m4aStreams.isNotEmpty
          ? m4aStreams.withHighestBitrate()
          : audioStreams.withHighestBitrate();

      final ext = bestAudio.container.name.toLowerCase() == 'mp4'
          ? 'm4a'
          : bestAudio.container.name.toLowerCase();

      return (
        streamUri: bestAudio.url,
        title: video.title,
        extension: ext,
        sizeBytes: bestAudio.size.totalBytes,
        userAgent: selectedUa,
      );
    } catch (e) {
      if (e is YoutubeServiceException) rethrow;
      throw YoutubeServiceException('Falha ao extrair mídia do YouTube: $e');
    } finally {
      yt.close();
    }
  }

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
      final id = segments.elementAt(1);
      if (RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(id)) return id;
    }

    return null;
  }

  static bool isYoutubeLink(String input) => extractVideoId(input) != null;
}
