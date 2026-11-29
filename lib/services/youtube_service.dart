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

  /// Tenta extrair o manifesto usando clientes que não exigem PO Token.
  static Future<StreamManifest> _getWorkingManifest(
    YoutubeExplode yt,
    String videoId,
  ) async {
    final clientsToTry = [
      [YoutubeApiClient.androidVr],
      [YoutubeApiClient.tv],
      [YoutubeApiClient.safari],
      [YoutubeApiClient.android],
    ];

    Object? lastError;
    for (final clientList in clientsToTry) {
      try {
        return await yt.videos.streamsClient.getManifest(
          videoId,
          ytClients: clientList,
        );
      } catch (e) {
        lastError = e;
      }
    }
    throw YoutubeServiceException(
      'Bloqueado pelo YouTube em todos os clientes: $lastError',
    );
  }

  static Future<({
    Uri streamUri,
    String title,
    String extension,
    int sizeBytes,
    StreamInfo streamInfo,
  })> getStreamInfo(String input, {bool isVideo = false}) async {
    final videoId = extractVideoId(input);
    if (videoId == null) {
      throw const YoutubeServiceException('Link do YouTube inválido.');
    }

    final yt = YoutubeExplode();
    try {
      final video = await yt.videos.get(videoId);
      final manifest = await _getWorkingManifest(yt, videoId);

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
          streamInfo: bestVideo as StreamInfo,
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
        streamInfo: bestAudio as StreamInfo,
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
