import 'package:dio/dio.dart';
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

  // Instâncias públicas da API Cobalt v10+
  static const List<String> _cobaltInstances = [
    'https://cobalt.tools',
    'https://kwiatekmiki.com',
    'https://timelessnesses.me',
  ];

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

  static Future<String> _fetchTitleSafe(String videoId) async {
    try {
      final dio = Dio();
      final res = await dio.get<Map<String, dynamic>>(
        'https://youtube.com',
        queryParameters: {
          'url': 'https://youtube.com',
          'format': 'json',
        },
        options: Options(receiveTimeout: const Duration(seconds: 6)),
      );
      final title = res.data?['title'] as String?;
      if (title != null && title.trim().isNotEmpty) return title.trim();
    } catch (_) {}
    return 'youtube_$videoId';
  }

  /// Tenta obter o link direto de download via API do Cobalt.
  static Future<({Uri url, String extension})?> _tryCobalt(
    String videoId, {
    required bool isVideo,
  }) async {
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 12),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          'User-Agent': 'SoundLight/1.0',
        },
      ),
    );

    final youtubeUrl = 'https://youtube.com';

    for (final endpoint in _cobaltInstances) {
      try {
        final response = await dio.post<Map<String, dynamic>>(
          endpoint,
          data: {
            'url': youtubeUrl,
            'downloadMode': isVideo ? 'auto' : 'audio',
            'audioFormat': 'mp3',
            'videoQuality': '720',
          },
        );

        final data = response.data;
        if (data == null) continue;

        final status = data['status'] as String?;
        final rawUrl = data['url'] as String?;

        if ((status == 'tunnel' || status == 'redirect') &&
            rawUrl != null &&
            rawUrl.isNotEmpty) {
          final parsed = Uri.tryParse(rawUrl);
          if (parsed != null) {
            return (
              url: parsed,
              extension: isVideo ? 'mp4' : 'mp3',
            );
          }
        }
      } catch (_) {
        // Tenta a próxima instância
      }
    }

    return null;
  }

  static Future<({
    Uri streamUri,
    String title,
    String extension,
    int sizeBytes,
    StreamInfo? streamInfo,
  })> getStreamInfo(String input, {bool isVideo = false}) async {
    final videoId = extractVideoId(input);
    if (videoId == null) {
      throw const YoutubeServiceException('Link do YouTube inválido.');
    }

    final title = await _fetchTitleSafe(videoId);

    // 1. Tenta primeiro via Cobalt (retorna URL direta para Dio, sem streamInfo)
    final cobaltResult = await _tryCobalt(videoId, isVideo: isVideo);
    if (cobaltResult != null) {
      return (
        streamUri: cobaltResult.url,
        title: title,
        extension: cobaltResult.extension,
        sizeBytes: 0,
        streamInfo: null,
      );
    }

    // 2. Plano B: youtube_explode_dart caso as instâncias do Cobalt estejam indisponíveis
    final yt = YoutubeExplode();
    try {
      StreamManifest manifest;
      try {
        manifest = await yt.videos.streamsClient.getManifest(
          videoId,
          ytClients: [YoutubeApiClient.androidVr],
        );
      } catch (_) {
        manifest = await yt.videos.streamsClient.getManifest(
          videoId,
          ytClients: [YoutubeApiClient.tv],
        );
      }

      if (isVideo) {
        final muxedStreams = manifest.muxed.toList();
        if (muxedStreams.isEmpty) {
          throw const YoutubeServiceException(
            'Nenhum fluxo de vídeo MP4 encontrado.',
          );
        }
        final bestVideo = muxedStreams.withHighestBitrate();
        return (
          streamUri: bestVideo.url,
          title: title,
          extension: 'mp4',
          sizeBytes: bestVideo.size.totalBytes,
          streamInfo: bestVideo as StreamInfo,
        );
      }

      final audioStreams = manifest.audioOnly.toList();
      if (audioStreams.isEmpty) {
        final muxed = manifest.muxed.toList();
        if (muxed.isEmpty) {
          throw const YoutubeServiceException('Nenhum fluxo de áudio encontrado.');
        }
        final fallback = muxed.first;
        return (
          streamUri: fallback.url,
          title: title,
          extension: 'mp4',
          sizeBytes: fallback.size.totalBytes,
          streamInfo: fallback as StreamInfo,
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
        title: title,
        extension: ext,
        sizeBytes: bestAudio.size.totalBytes,
        streamInfo: bestAudio as StreamInfo,
      );
    } catch (e) {
      if (e is YoutubeServiceException) rethrow;
      throw YoutubeServiceException('Falha ao extrair mídia: $e');
    } finally {
      yt.close();
    }
  }

  static String? extractVideoId(String input) {
    final trimmed = input.trim();
    if (RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(trimmed)) {
      return trimmed;
    }
    return VideoId.parseVideoId(trimmed);
  }

  static bool isYoutubeLink(String input) {
    return extractVideoId(input) != null;
  }
}
