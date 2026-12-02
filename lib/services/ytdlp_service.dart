import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class YtDlpService {
  static const MethodChannel _channel = MethodChannel('soundlight/ytdlp');
  static final Map<String, void Function(double)> _listeners = {};
  static bool _handlerReady = false;
  static Future<void>? _initFuture;

  static bool get available => !kIsWeb && Platform.isAndroid;

  static void _setupHandler() {
    if (_handlerReady) return;
    _handlerReady = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'progress') {
        final args = Map<String, dynamic>.from(call.arguments as Map);
        final cb = _listeners[args['prefix'] as String];
        final v = (args['value'] as num).toDouble().clamp(0.0, 1.0);
        cb?.call(v);
      }
      return null;
    });
  }

  static Future<void> ensureInit() async {
    _setupHandler();
    final f = _initFuture ??= _channel.invokeMethod<bool>('init').then((_) {});
    try {
      await f;
    } catch (e) {
      _initFuture = null;
      debugPrint('[YtDlp] init falhou: $e');
      rethrow;
    }
  }

  /// Baixa via yt-dlp embutido. Retorna o caminho do arquivo final.
  static Future<String> download({
    required String url,
    required bool isVideo,
    required String outDir,
    required String prefix,
    void Function(double progress)? onProgress,
  }) async {
    await ensureInit();
    if (onProgress != null) _listeners[prefix] = onProgress;
    try {
      debugPrint('[YtDlp] baixando $url (video=$isVideo)');
      final path = await _channel.invokeMethod<String>('download', {
        'url': url,
        'isVideo': isVideo,
        'outDir': outDir,
        'prefix': prefix,
      }).timeout(const Duration(minutes: 15));
      if (path == null || path.isEmpty) {
        throw Exception('yt-dlp não retornou arquivo');
      }
      debugPrint('[YtDlp] pronto: $path');
      return path;
    } on PlatformException catch (e) {
      debugPrint('[YtDlp] erro: ${e.code} ${e.message}');
      throw Exception('yt-dlp: ${e.message ?? e.code}');
    } finally {
      _listeners.remove(prefix);
    }
  }
}
