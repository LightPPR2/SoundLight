import 'package:flutter/foundation.dart';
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
    } catch (e, st) {
      debugPrint('[YT] search falhou: $e\n$st');
      throw YoutubeServiceException(
        'Não foi possível pesquisar no YouTube: $e',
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
    StreamInfo? streamInfo,
  })> getStreamInfo(String input, {bool isVideo = false}) async {
    final videoId = extractVideoId(input);
    if (videoId == null) {
      throw const YoutubeServiceException('Link do YouTube inválido.');
    }

    final yt = YoutubeExplode();

    try {
      // Título
      var title = 'youtube_$videoId';
      try {
        final video = await yt.videos
            .get(videoId)
            .timeout(const Duration(seconds: 10));
        if (video.title.trim().isNotEmpty) title = video.title.trim();
      } catch (e) {
        debugPrint('[YT] título falhou: $e');
      }

      // Manifest: testa vários clientes
      final clients = [
        YoutubeApiClient.androidVr,
        YoutubeApiClient.tv,
        YoutubeApiClient.android,
      ];

      StreamManifest? manifest;
      Object? lastError;

      for (final client in clients) {
        try {
          debugPrint('[YT] tentando cliente $client');
          final m = await yt.videos.streamsClient.getManifest(
            videoId,
            ytClients: [client],
          ).timeout(const Duration(seconds: 20));
          if (m.audioOnly.isNotEmpty || m.muxed.isNotEmpty) {
            manifest = m;
            debugPrint(
              '[YT] ok com $client: ${m.audioOnly.length} áudio, ${m.muxed.length} muxed',
            );
            break;
          }
          debugPrint('[YT] $client retornou manifest vazio');
        } catch (e, st) {
          debugPrint('[YT] cliente $client falhou: $e\n$st');
          lastError = e;
        }
      }

      if (manifest == null) {
        throw YoutubeServiceException(
          'Não foi possível extrair esse vídeo ($lastError).',
        );
      }

      if (isVideo) {
        final muxedStreams = manifest.muxed.toList();
        if (muxedStreams.isEmpty) {
          throw const YoutubeServiceException(
            'Nenhum fluxo de vídeo (com áudio) encontrado.',
          );
        }
        final best = muxedStreams.withHighestBitrate();
        return (
          streamUri: best.url,
          title: title,
          extension: 'mp4',
          sizeBytes: best.size.totalBytes,
          streamInfo: best,
        );
      }

      final audioStreams = manifest.audioOnly.toList();
      if (audioStreams.isEmpty) {
        final muxed = manifest.muxed.toList();
        if (muxed.isEmpty) {
          throw const YoutubeServiceException(
            'Nenhum fluxo de áudio encontrado.',
          );
        }
        final fallback = muxed.withHighestBitrate();
        return (
          streamUri: fallback.url,
          title: title,
          extension: 'mp4',
          sizeBytes: fallback.size.totalBytes,
          streamInfo: fallback,
        );
      }

      final m4aStreams = audioStreams
          .where((s) => s.container.name.toLowerCase() == 'mp4')
          .toList();

      final bestAudio = m4aStreams.isNotEmpty
          ? m4aStreams.withHighestBitrate()
          : audioStreams.withHighestBitrate();

      final containerName = bestAudio.container.name.toLowerCase();
      final ext = containerName == 'mp4' ? 'm4a' : containerName;

      return (
        streamUri: bestAudio.url,
        title: title,
        extension: ext,
        sizeBytes: bestAudio.size.totalBytes,
        streamInfo: bestAudio,
      );
    } catch (e, st) {
      debugPrint('[YT] getStreamInfo falhou: $e\n$st');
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
    try {
      return VideoId.parseVideoId(trimmed);
    } catch (_) {
      return null;
    }
  }

  static bool isYoutubeLink(String input) {
    return extractVideoId(input) != null;
  }
}
