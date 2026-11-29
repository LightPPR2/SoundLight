import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart' as bg;
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';

import '../models/music.dart';
import '../widgets/music_controls.dart';

class AudioPlayerService {
  AudioPlayerService._()
      : _equalizer = Platform.isAndroid ? AndroidEqualizer() : null {
    final eq = _equalizer;
    _player = AudioPlayer(
      audioPipeline:
          eq == null ? null : AudioPipeline(androidAudioEffects: [eq]),
    );
  }

  static final AudioPlayerService instance = AudioPlayerService._();

  /// Erro da inicialização da notificação (para diagnóstico).
  static String? initError;

  /// Equalizador nativo do Android. Nulo em outras plataformas.
  final AndroidEqualizer? _equalizer;

  late final AudioPlayer _player;

  List<Music> _queue = [];
  bool _initialized = false;

  /// Expõe o player para recursos avançados (visualizador).
  AudioPlayer get player => _player;

  List<Music> get queue => List.unmodifiable(_queue);

  Music? get currentMusic {
    final index = _player.currentIndex;
    if (index == null || index < 0 || index >= _queue.length) return null;
    return _queue[index];
  }

  Stream<Music?> get currentMusicStream =>
      _player.currentIndexStream.map((index) {
        if (index == null || index < 0 || index >= _queue.length) return null;
        return _queue[index];
      });

  Stream<bool> get playingStream => _player.playingStream;
  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<bool> get shuffleStream => _player.shuffleModeEnabledStream;

  Stream<RepeatMode> get repeatModeStream =>
      _player.loopModeStream.map(_fromLoopMode);

  bool get isPlaying => _player.playing;

  // ---------------------------------------------------------------------
  // Equalizador
  // ---------------------------------------------------------------------

  bool get hasEqualizer => _equalizer != null;

  bool get equalizerEnabled => _equalizer?.enabled ?? false;

  Stream<bool> get equalizerEnabledStream =>
      _equalizer?.enabledStream ?? Stream<bool>.value(false);

  /// Bandas do equalizador (frequência central, ganho mínimo e máximo).
  /// Retorna null se não houver equalizador (fora do Android).
  Future<AndroidEqualizerParameters?> equalizerParameters() async {
    final eq = _equalizer;
    if (eq == null) return null;
    return eq.parameters;
  }

  Future<void> setEqualizerEnabled(bool enabled) async {
    await _equalizer?.setEnabled(enabled);
  }

  /// Volta todas as bandas para 0 dB.
  Future<void> resetEqualizer() async {
    final params = await equalizerParameters();
    if (params == null) return;
    for (final band in params.bands) {
      await band.setGain(0);
    }
  }

  // ---------------------------------------------------------------------
  // Inicialização, segundo plano e notificação
  // ---------------------------------------------------------------------

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
    } catch (_) {
      // Sem sessão configurada o áudio ainda toca.
    }

    // Segundo plano e notificação. Se falhar (por exemplo, fora do Android
    // ou sem a configuração do manifest), o áudio continua tocando em
    // primeiro plano normalmente.
    try {
      await bg.AudioService.init(
        builder: () => _SoundLightHandler(_player, () => _queue),
        config: const bg.AudioServiceConfig(
          androidNotificationChannelId: 'com.soundlight.channel.audio',
          androidNotificationChannelName: 'SoundLight',
          androidNotificationOngoing: true,
        ),
      );
    } catch (e) {
      initError = e.toString();
    }
  }

  // ---------------------------------------------------------------------
  // Reprodução
  // ---------------------------------------------------------------------

  AudioSource _sourceFor(Music music) {
    switch (music.source) {
      case MusicSource.local:
        return AudioSource.file(music.path);
      case MusicSource.url:
        return AudioSource.uri(Uri.parse(music.path));
      case MusicSource.youtube:
        // YouTube só toca pelo player incorporado, nunca por aqui.
        throw UnsupportedError(
          'Conteúdo do YouTube é reproduzido apenas pelo player incorporado.',
        );
    }
  }

  RepeatMode _fromLoopMode(LoopMode mode) {
    switch (mode) {
      case LoopMode.off:
        return RepeatMode.off;
      case LoopMode.all:
        return RepeatMode.all;
      case LoopMode.one:
        return RepeatMode.one;
    }
  }

  LoopMode _toLoopMode(RepeatMode mode) {
    switch (mode) {
      case RepeatMode.off:
        return LoopMode.off;
      case RepeatMode.all:
        return LoopMode.all;
      case RepeatMode.one:
        return LoopMode.one;
    }
  }

  /// Carrega uma lista de músicas e começa a tocar a partir de [startIndex].
  /// Itens do YouTube são ignorados.
  Future<void> playQueue(List<Music> musics, {int startIndex = 0}) async {
    await init();

    final playable =
        musics.where((m) => m.source != MusicSource.youtube).toList();
    if (playable.isEmpty) return;

    // Ajusta o índice inicial caso itens do YouTube tenham sido removidos.
    var index = 0;
    if (startIndex >= 0 && startIndex < musics.length) {
      final target = musics[startIndex];
      final found = playable.indexOf(target);
      index = found < 0 ? 0 : found;
    }

    _queue = playable;

    await _player.setAudioSource(
      ConcatenatingAudioSource(
        children: playable.map(_sourceFor).toList(),
      ),
      initialIndex: index,
      initialPosition: Duration.zero,
    );
    await _player.play();
  }

  /// Toca uma única música.
  Future<void> playOne(Music music) => playQueue([music]);

  Future<void> play() => _player.play();

  Future<void> pause() => _player.pause();

  Future<void> togglePlayPause() {
    return _player.playing ? _player.pause() : _player.play();
  }

  Future<void> next() => _player.seekToNext();

  Future<void> previous() => _player.seekToPrevious();

  Future<void> seek(Duration position) => _player.seek(position);

  Future<void> setShuffle(bool enabled) async {
    if (enabled) {
      await _player.shuffle();
    }
    await _player.setShuffleModeEnabled(enabled);
  }

  Future<void> toggleShuffle() {
    return setShuffle(!_player.shuffleModeEnabled);
  }

  Future<void> setRepeatMode(RepeatMode mode) {
    return _player.setLoopMode(_toLoopMode(mode));
  }

  /// Alterna: desligado -> todas -> uma -> desligado.
  Future<void> toggleRepeat() {
    switch (_fromLoopMode(_player.loopMode)) {
      case RepeatMode.off:
        return setRepeatMode(RepeatMode.all);
      case RepeatMode.all:
        return setRepeatMode(RepeatMode.one);
      case RepeatMode.one:
        return setRepeatMode(RepeatMode.off);
    }
  }

  Future<void> stop() => _player.stop();

  Future<void> dispose() async {
    await _player.dispose();
  }
}

/// Liga o player à notificação e aos controles do sistema (tela de bloqueio,
/// fones Bluetooth). Não tem lógica própria: só repassa para o [AudioPlayer].
class _SoundLightHandler extends bg.BaseAudioHandler with bg.SeekHandler {
  _SoundLightHandler(this._player, this._getQueue) {
    _player.playbackEventStream.listen(
      (event) => playbackState.add(_transform(event)),
      onError: (Object _, StackTrace __) {},
    );
    _player.currentIndexStream.listen((_) => _updateMediaItem());
    _player.durationStream.listen((_) => _updateMediaItem());
  }

  final AudioPlayer _player;
  final List<Music> Function() _getQueue;

  Uri? _artUri(Music music) {
    final cover = music.coverPath;
    if (cover == null || cover.isEmpty) return null;
    return cover.startsWith('http') ? Uri.tryParse(cover) : Uri.file(cover);
  }

  void _updateMediaItem() {
    final index = _player.currentIndex;
    final queue = _getQueue();
    if (index == null || index < 0 || index >= queue.length) return;

    final music = queue[index];
    mediaItem.add(
      bg.MediaItem(
        id: music.id,
        title: music.title,
        artist: music.artist,
        duration: _player.duration,
        artUri: _artUri(music),
      ),
    );
  }

  bg.PlaybackState _transform(PlaybackEvent event) {
    return bg.PlaybackState(
      controls: [
        bg.MediaControl.skipToPrevious,
        if (_player.playing) bg.MediaControl.pause else bg.MediaControl.play,
        bg.MediaControl.skipToNext,
        bg.MediaControl.stop,
      ],
      systemActions: const {
        bg.MediaAction.seek,
        bg.MediaAction.seekForward,
        bg.MediaAction.seekBackward,
      },
      androidCompactActionIndices: const [0, 1, 2],
      processingState: const {
        ProcessingState.idle: bg.AudioProcessingState.idle,
        ProcessingState.loading: bg.AudioProcessingState.loading,
        ProcessingState.buffering: bg.AudioProcessingState.buffering,
        ProcessingState.ready: bg.AudioProcessingState.ready,
        ProcessingState.completed: bg.AudioProcessingState.completed,
      }[_player.processingState]!,
      playing: _player.playing,
      updatePosition: _player.position,
      bufferedPosition: _player.bufferedPosition,
      speed: _player.speed,
      queueIndex: event.currentIndex,
    );
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> skipToNext() => _player.seekToNext();

  @override
  Future<void> skipToPrevious() => _player.seekToPrevious();

  @override
  Future<void> stop() async {
    await _player.stop();
    return super.stop();
  }
}
