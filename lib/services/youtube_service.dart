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

  // Instâncias públicas da Piped API (usadas por apps como LibreTube/NewPipe)
  static const List<String> _pipedInstances = [
    'https://kavin.rocks',
    'https://adminforge.de',
    'https://private.coffee',
    'https://projectsegfau.lt',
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

  /// Tenta extrair URL direta via Piped API (evita bloqueios de cliente e rate limit).
  static Future<({Uri url, String title, String extension, int sizeBytes})?>
      _tryPiped(String videoId, {required bool isVideo}) async {
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 7),
        receiveTimeout: const Duration(seconds: 10),
        headers: {'User-Agent': 'SoundLight/1.0'},
      ),
    );

    for (final baseUrl in _pipedInstances) {
      try {
        final response = await dio.get<Map<String, dynamic>>(
          '$baseUrl/streams/$videoId',
        );
        final data = response.data;
        if (data == null) continue;

        final rawTitle = (data['title'] as String?)?.trim();
        final title = (rawTitle != null && rawTitle.isNotEmpty)
            ? rawTitle
            : 'youtube_$videoId';

        if (isVideo) {
          final videoStreams = (data['videoStreams'] as List<dynamic>?) ?? [];
          // Filtra apenas streams MP4 com áudio embutido (videoOnly == false)
          final muxed = videoStreams
              .whereType<Map<String, dynamic>>()
              .where((s) =>
                  s['videoOnly'] == false &&
                  (s['mimeType'] as String? ?? '').contains('mp4') &&
                  (s['url'] as String? ?? '').isNotEmpty)
              .toList();

          if (muxed.isNotEmpty) {
            final best = muxed.first;
            final uri = Uri.tryParse(best['url'] as String);
            if (uri != null) {
              return (
                url: uri,
                title: title,
                extension: 'mp4',
                sizeBytes: (best['contentLength'] as int?) ?? 0,
              );
            }
          }
        } else {
          final audioStreams = (data['audioStreams'] as List<dynamic>?) ?? [];
          final validAudios = audioStreams
              .whereType<Map<String, dynamic>>()
              .where((s) => (s['url'] as String? ?? '').isNotEmpty)
              .toList();

          if (validAudios.isNotEmpty) {
            // Prefere M4A (audio/mp4) por compatibilidade universal no Android
            final m4a = validAudios.where(
              (s) => (s['mimeType'] as String? ?? '').contains('mp4'),
            );
            final chosen = m4a.isNotEmpty ? m4a.first : validAudios.first;
            final mime = (chosen['mimeType'] as String? ?? '').toLowerCase();
            final ext = mime.contains('mp4') ? 'm4a' : 'webm';
            final uri = Uri.tryParse(chosen['url'] as String);

            if (uri != null) {
              return (
                url: uri,
                title: title,
                extension: ext,
                sizeBytes: (chosen['contentLength'] as int?) ?? 0,
              );
            }
          }
        }
      } catch (_) {
        // Tenta próxima instância Piped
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

    // 1. Tenta primeiro pela Piped API (retorna stream direto sem streamInfo)
    final pipedResult = await _tryPiped(videoId, isVideo: isVideo);
    if (pipedResult != null) {
      return (
        streamUri: pipedResult.url,
        title: pipedResult.title,
        extension: pipedResult.extension,
        sizeBytes: pipedResult.sizeBytes,
        streamInfo: null,
      );
    }

    // 2. Plano B: youtube_explode_dart testando todos os clientes sem travar no primeiro erro
    final title = await _fetchTitleSafe(videoId);
    final yt = YoutubeExplode();

    try {
      final clients = [
        YoutubeApiClient.ios,
        YoutubeApiClient.safari,
        YoutubeApiClient.android,
        YoutubeApiClient.androidVr,
        YoutubeApiClient.tv,
      ];

      StreamManifest? manifest;
      Object? lastError;

      for (final client in clients) {
        try {
          manifest = await yt.videos.streamsClient.getManifest(
            videoId,
            ytClients: [client],
          );
          if (manifest.audioOnly.isNotEmpty || manifest.muxed.isNotEmpty) {
            break;
          }
        } catch (e) {
          lastError = e;
          manifest = null;
        }
      }

      if (manifest == null) {
        throw YoutubeServiceException(
          'Não foi possível extrair esse vídeo do YouTube ($lastError).',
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
