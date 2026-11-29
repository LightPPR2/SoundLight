import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/music.dart';
import 'youtube_service.dart';

enum DownloadStatus { checking, downloading, completed, failed, canceled }

class DownloadException implements Exception {
  final String message;

  const DownloadException(this.message);

  @override
  String toString() => message;
}

/// Resultado da verificação de uma URL.
class UrlCheck {
  final Uri uri;
  final String fileName;
  final MediaKind kind;
  final String extension;
  final int? sizeBytes;
  final String? customUserAgent;
  final bool isYoutubeStream;

  const UrlCheck({
    required this.uri,
    required this.fileName,
    required this.kind,
    required this.extension,
    this.sizeBytes,
    this.customUserAgent,
    this.isYoutubeStream = false,
  });
}

/// Registro de um download (em andamento ou no histórico).
class DownloadItem {
  final String id;
  final String url;
  final String fileName;
  final MediaKind kind;
  final DateTime createdAt;
  final DownloadStatus status;
  final double progress;
  final String? filePath;
  final String? error;

  const DownloadItem({
    required this.id,
    required this.url,
    required this.fileName,
    required this.kind,
    required this.createdAt,
    this.status = DownloadStatus.checking,
    this.progress = 0,
    this.filePath,
    this.error,
  });

  DownloadItem copyWith({
    DownloadStatus? status,
    double? progress,
    String? filePath,
    String? error,
  }) {
    return DownloadItem(
      id: id,
      url: url,
      fileName: fileName,
      kind: kind,
      createdAt: createdAt,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      filePath: filePath ?? this.filePath,
      error: error ?? this.error,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'url': url,
      'fileName': fileName,
      'kind': kind.name,
      'createdAt': createdAt.toIso8601String(),
      'status': status.name,
      'filePath': filePath,
      'error': error,
    };
  }

  factory DownloadItem.fromJson(Map<String, dynamic> json) {
    return DownloadItem(
      id: json['id'] as String,
      url: json['url'] as String,
      fileName: json['fileName'] as String,
      kind: MediaKind.values.firstWhere(
        (k) => k.name == json['kind'],
        orElse: () => MediaKind.audio,
      ),
      createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? '') ??
          DateTime.now(),
      status: DownloadStatus.values.firstWhere(
        (s) => s.name == json['status'],
        orElse: () => DownloadStatus.failed,
      ),
      progress: json['status'] == DownloadStatus.completed.name ? 1 : 0,
      filePath: json['filePath'] as String?,
      error: json['error'] as String?,
    );
  }
}

class DownloadService {
  DownloadService({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;

  static const String _historyKey = 'download_history';

  static const Map<String, MediaKind> _knownExtensions = {
    'mp3': MediaKind.audio,
    'm4a': MediaKind.audio,
    'aac': MediaKind.audio,
    'wav': MediaKind.audio,
    'flac': MediaKind.audio,
    'ogg': MediaKind.audio,
    'opus': MediaKind.audio,
    'mp4': MediaKind.video,
    'mkv': MediaKind.video,
    'webm': MediaKind.video,
    'mov': MediaKind.video,
    '3gp': MediaKind.video,
  };

  static const Map<String, String> _mimeToExtension = {
    'audio/mpeg': 'mp3',
    'audio/mp3': 'mp3',
    'audio/mp4': 'm4a',
    'audio/x-m4a': 'm4a',
    'audio/aac': 'aac',
    'audio/wav': 'wav',
    'audio/x-wav': 'wav',
    'audio/flac': 'flac',
    'audio/ogg': 'ogg',
    'audio/opus': 'opus',
    'video/mp4': 'mp4',
    'video/webm': 'webm',
    'video/quicktime': 'mov',
    'video/x-matroska': 'mkv',
    'video/3gpp': '3gp',
  };

  final Map<String, CancelToken> _tokens = {};
  final Set<String> _canceledIds = {};

  Future<Directory> _libraryDir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/library');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  String _sanitize(String name) {
    final cleaned = name.replaceAll(RegExp(r'[^\w\.\- ]'), '_').trim();
    return cleaned.isEmpty ? 'arquivo' : cleaned;
  }

  /// Verifica se a URL é compatível, sem baixar o conteúdo.
  Future<UrlCheck> checkUrl(String input, {bool isVideo = false}) async {
    final text = input.trim();
    final uri = Uri.tryParse(text);

    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      throw const DownloadException('Informe uma URL válida (http ou https).');
    }

    if (YoutubeService.isYoutubeLink(text)) {
      try {
        final info = await YoutubeService.getStreamInfo(text, isVideo: isVideo);
        final safeTitle = _sanitize(info.title);
        return UrlCheck(
          uri: info.streamUri,
          fileName: '$safeTitle.${info.extension}',
          kind: isVideo ? MediaKind.video : MediaKind.audio,
          extension: info.extension,
          sizeBytes: info.sizeBytes,
          customUserAgent: info.userAgent,
          isYoutubeStream: true,
        );
      } on YoutubeServiceException catch (e) {
        throw DownloadException(e.message);
      }
    }

    String? contentType;
    int? size;

    try {
      final response = await _dio.head<void>(
        text,
        options: Options(
          followRedirects: true,
          validateStatus: (status) => status != null && status < 400,
        ),
      );
      contentType = response.headers.value('content-type')?.toLowerCase();
      final length = response.headers.value('content-length');
      size = length == null ? null : int.tryParse(length);
    } on DioException {
      throw const DownloadException(
        'Não foi possível acessar essa URL. Verifique o link e a conexão.',
      );
    }

    final mime = contentType?.split(';').first.trim();

    var name = uri.pathSegments.isNotEmpty ? uri.pathSegments.last : '';
    var ext = '';
    final dot = name.lastIndexOf('.');
    if (dot > 0 && dot < name.length - 1) {
      ext = name.substring(dot + 1).toLowerCase();
    }

    if (!_knownExtensions.containsKey(ext)) {
      final fromMime = mime == null ? null : _mimeToExtension[mime];
      if (fromMime == null) {
        throw const DownloadException(
          'Conteúdo não compatível. Só é possível baixar arquivos de áudio ou vídeo.',
        );
      }
      ext = fromMime;
      name = name.isEmpty ? 'download.$ext' : '$name.$ext';
    }

    return UrlCheck(
      uri: uri,
      fileName: _sanitize(name),
      kind: _knownExtensions[ext]!,
      extension: ext,
      sizeBytes: size,
    );
  }

  /// Baixa streams do YouTube em blocos (Range requests) para contornar throttling.
  Future<void> _downloadChunked({
    required Uri uri,
    required String destPath,
    required int totalBytes,
    required String userAgent,
    required CancelToken token,
    required String id,
    required void Function(double progress) onProgress,
  }) async {
    const int chunkSize = 1024 * 1024; // 1 MB por requisição
    final file = File(destPath);
    final sink = file.openWrite();
    var received = 0;

    try {
      while (received < totalBytes) {
        if (_canceledIds.contains(id) || token.isCancelled) {
          throw const DownloadException('Download cancelado.');
        }

        final end = math.min(received + chunkSize - 1, totalBytes - 1);
        final response = await _dio.get<List<int>>(
          uri.toString(),
          cancelToken: token,
          options: Options(
            responseType: ResponseType.bytes,
            receiveTimeout: const Duration(seconds: 25),
            sendTimeout: const Duration(seconds: 15),
            headers: {
              'User-Agent': userAgent,
              'Range': 'bytes=$received-$end',
              'Accept': '*/*',
              'Connection': 'keep-alive',
            },
          ),
        );

        final bytes = response.data;
        if (bytes == null || bytes.isEmpty) {
          throw const DownloadException('Resposta vazia do servidor.');
        }

        sink.add(bytes);
        received += bytes.length;
        onProgress((received / totalBytes).clamp(0.0, 1.0));
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
  }

  /// Baixa o arquivo verificado. [onUpdate] recebe o progresso (0 a 1).
  Future<({DownloadItem item, Music music})> download(
    UrlCheck check, {
    void Function(DownloadItem item)? onUpdate,
  }) async {
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final id = stamp.toString();
    final dir = await _libraryDir();
    final destPath = '${dir.path}/${stamp}_${check.fileName}';

    var item = DownloadItem(
      id: id,
      url: check.uri.toString(),
      fileName: check.fileName,
      kind: check.kind,
      createdAt: DateTime.now(),
      status: DownloadStatus.downloading,
    );
    onUpdate?.call(item);

    final token = CancelToken();
    _tokens[id] = token;

    try {
      if (check.isYoutubeStream &&
          check.sizeBytes != null &&
          check.sizeBytes! > 0) {
        await _downloadChunked(
          uri: check.uri,
          destPath: destPath,
          totalBytes: check.sizeBytes!,
          userAgent: check.customUserAgent ??
              'com.google.android.apps.youtube.vr.oculus/1.56.21 (Linux; U; Android 12L; Quest 3 Build/SQ3A.220605.009.A1) gzip',
          token: token,
          id: id,
          onProgress: (p) {
            item = item.copyWith(progress: p);
            onUpdate?.call(item);
          },
        );
      } else {
        await _dio.download(
check.uri.toString(),
destPath,
cancelToken: token,
options: Options(
receiveTimeout: const Duration(seconds: 30),
headers: check.customUserAgent != null
? {'User-Agent': check.customUserAgent!}
: null,
),
onReceiveProgress: (received, total) {
if (total <= 0) return;
item = item.copyWith(progress: received / total);
onUpdate?.call(item);
},
);
}
item = item.copyWith(
status: DownloadStatus.completed,
progress: 1,
filePath: destPath,
);
onUpdate?.call(item);
await _saveToHistory(item);
final dot = check.fileName.lastIndexOf('.');
final title = (dot > 0 ? check.fileName.substring(0, dot) : check.fileName)
.replaceAll('_', ' ')
.trim();
final music = Music(
id: destPath,
title: title,
path: destPath,
source: MusicSource.local,
kind: check.kind,
);
return (item: item, music: music);
} on DownloadException catch (e) {
item = item.copyWith(
status: _canceledIds.contains(id)
? DownloadStatus.canceled
: DownloadStatus.failed,
error: e.message,
);
onUpdate?.call(item);
await _saveToHistory(item);
rethrow;
} on DioException catch (e) {
final canceled = CancelToken.isCancel(e);
item = item.copyWith(
status: canceled ? DownloadStatus.canceled : DownloadStatus.failed,
error: canceled
? 'Download cancelado.'
: 'Falha no download. Tente novamente.',
);
onUpdate?.call(item);
await _saveToHistory(item);
throw DownloadException(item.error!);
} catch (e) {
item = item.copyWith(
status: DownloadStatus.failed,
error: 'Erro no download: $e',
);
onUpdate?.call(item);
await _saveToHistory(item);
throw DownloadException(item.error!);
} finally {
_tokens.remove(id);
_canceledIds.remove(id);
}
}
void cancel(String id) {
_canceledIds.add(id);
_tokens[id]?.cancel();
}
Future<List> loadHistory() async {
final prefs = await SharedPreferences.getInstance();
final raw = prefs.getString(_historyKey);
if (raw == null || raw.isEmpty) return [];
final list = jsonDecode(raw) as List;
return list
.map((e) => DownloadItem.fromJson(e as Map<String, dynamic>))
.toList();
}
Future _saveToHistory(DownloadItem item) async {
final history = await loadHistory();
history.removeWhere((e) => e.id == item.id);
history.insert(0, item);
if (history.length > 50) {
history.removeRange(50, history.length);
}
final prefs = await SharedPreferences.getInstance();
await prefs.setString(
_historyKey,
jsonEncode(history.map((e) => e.toJson()).toList()),
);
}
Future clearHistory() async {
final prefs = await SharedPreferences.getInstance();
await prefs.remove(_historyKey);
}
}
