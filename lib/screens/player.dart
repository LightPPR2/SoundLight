import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide RepeatMode;
import 'package:just_audio/just_audio.dart';
import 'package:video_player/video_player.dart';

import '../models/music.dart';
import '../services/audio_service.dart';
import '../theme/app_theme.dart';
import '../widgets/music_controls.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  final AudioPlayerService _audio = AudioPlayerService.instance;

  /// Valor enquanto o usuário arrasta a barra (em milissegundos).
  double? _dragValue;

  bool _showVisualizer = false;

  String _format(Duration d) {
    final minutes = d.inMinutes;
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _openEqualizer(bool hasMusic) async {
    if (!_audio.hasEqualizer) {
      _showMessage('O equalizador só está disponível no Android.');
      return;
    }
    if (!hasMusic) {
      _showMessage('Toque uma música para usar o equalizador.');
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTheme.radiusLarge),
        ),
      ),
      builder: (_) => const _EqualizerSheet(),
    );
  }

  Widget _buildCover(Music? music) {
    if (music != null && music.kind == MediaKind.video) {
      return _VideoSurface(key: ValueKey(music.id), music: music);
    }

    return Center(
      child: Container(
        width: 260,
        height: 260,
        decoration: AppTheme.glowBox(radius: AppTheme.radiusLarge),
        child: const Icon(
          Icons.music_note_rounded,
          color: AppTheme.cyan,
          size: 96,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Player')),
      body: StreamBuilder<Music?>(
        stream: _audio.currentMusicStream,
        initialData: _audio.currentMusic,
        builder: (context, snapshot) {
          final music = snapshot.data;
          final hasMusic = music != null;

          return ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            children: [
              // Capa ou vídeo
              _buildCover(music),
              const SizedBox(height: 20),

              // Visualizador (animação decorativa)
              if (_showVisualizer) ...[
                _AudioVisualizer(audio: _audio),
                const SizedBox(height: 20),
              ] else
                const SizedBox(height: 8),

              // Título e artista
              Text(
                music?.title ?? 'Nenhuma música selecionada',
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 6),
              Text(
                music?.artist ?? 'SoundLight',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 24),

              // Barra de progresso
              StreamBuilder<Duration?>(
                stream: _audio.durationStream,
                builder: (context, durationSnap) {
                  final total = durationSnap.data ?? Duration.zero;
                  final maxMs = total.inMilliseconds.toDouble();

                  return StreamBuilder<Duration>(
                    stream: _audio.positionStream,
                    builder: (context, positionSnap) {
                      final position = positionSnap.data ?? Duration.zero;
                      final canSeek = hasMusic && maxMs > 0;
                      final value = canSeek
                          ? (_dragValue ?? position.inMilliseconds.toDouble())
                              .clamp(0.0, maxMs)
                          : 0.0;
                      final shown = Duration(milliseconds: value.round());

                      return Column(
                        children: [
                          Slider(
                            value: value,
                            min: 0,
                            max: canSeek ? maxMs : 1,
                            onChanged: canSeek
                                ? (v) => setState(() => _dragValue = v)
                                : null,
                            onChangeEnd: canSeek
                                ? (v) async {
                                    await _audio.seek(
                                      Duration(milliseconds: v.round()),
                                    );
                                    if (mounted) {
                                      setState(() => _dragValue = null);
                                    }
                                  }
                                : null,
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _format(shown),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                Text(
                                  _format(total),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
              const SizedBox(height: 16),

              // Controles ligados ao serviço de áudio
              StreamBuilder<bool>(
                stream: _audio.playingStream,
                initialData: _audio.isPlaying,
                builder: (context, playingSnap) {
                  return StreamBuilder<bool>(
                    stream: _audio.shuffleStream,
                    initialData: false,
                    builder: (context, shuffleSnap) {
                      return StreamBuilder<RepeatMode>(
                        stream: _audio.repeatModeStream,
                        initialData: RepeatMode.off,
                        builder: (context, repeatSnap) {
                          return MusicControls(
                            isPlaying: playingSnap.data ?? false,
                            shuffle: shuffleSnap.data ?? false,
                            repeatMode: repeatSnap.data ?? RepeatMode.off,
                            onPlayPause:
                                hasMusic ? _audio.togglePlayPause : null,
                            onPrevious: hasMusic ? _audio.previous : null,
                            onNext: hasMusic ? _audio.next : null,
                            onToggleShuffle:
                                hasMusic ? _audio.toggleShuffle : null,
                            onToggleRepeat:
                                hasMusic ? _audio.toggleRepeat : null,
                          );
                        },
                      );
                    },
                  );
                },
              ),
              const SizedBox(height: 28),

              // Equalizador e visualizador
              Row(
                children: [
                  Expanded(
                    child: _ToolCard(
                      icon: Icons.equalizer_rounded,
                      label: 'Equalizador',
                      onTap: () => _openEqualizer(hasMusic),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _ToolCard(
                      icon: Icons.graphic_eq_rounded,
                      label: 'Visualizador',
                      active: _showVisualizer,
                      onTap: () =>
                          setState(() => _showVisualizer = !_showVisualizer),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ToolCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  const _ToolCard({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18),
        decoration: AppTheme.glowBox(radius: AppTheme.radiusMedium).copyWith(
          border: Border.all(
            color: AppTheme.cyan.withValues(alpha: active ? 0.8 : 0.25),
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: active ? AppTheme.cyan : AppTheme.textSecondary,
              size: 28,
            ),
            const SizedBox(height: 8),
            Text(label, style: Theme.of(context).textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

/// Imagem do vídeo, sempre muda e sincronizada com o áudio do serviço.
/// O som vem do [AudioPlayerService]; aqui é só a parte visual.
class _VideoSurface extends StatefulWidget {
  final Music music;

  const _VideoSurface({super.key, required this.music});

  @override
  State<_VideoSurface> createState() => _VideoSurfaceState();
}

class _VideoSurfaceState extends State<_VideoSurface> {
  final AudioPlayerService _audio = AudioPlayerService.instance;

  VideoPlayerController? _controller;
  Timer? _syncTimer;
  int _generation = 0;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void didUpdateWidget(covariant _VideoSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.music.id != widget.music.id) {
      _teardown();
      _init();
    }
  }

  Future<void> _init() async {
    final generation = ++_generation;
    final controller = VideoPlayerController.file(
      File(widget.music.path),
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );

    try {
      await controller.initialize();
      await controller.setVolume(0);

      if (generation != _generation || !mounted) {
        await controller.dispose();
        return;
      }

      _controller = controller;
      await controller.seekTo(_audio.player.position);
      if (_audio.isPlaying) await controller.play();

      _syncTimer = Timer.periodic(
        const Duration(milliseconds: 400),
        (_) => _sync(controller),
      );

      if (mounted) setState(() => _failed = false);
    } catch (_) {
      await controller.dispose();
      if (generation == _generation && mounted) {
        setState(() => _failed = true);
      }
    }
  }

  /// Mantém a imagem alinhada com o áudio sem ficar dando seek toda hora.
  void _sync(VideoPlayerController controller) {
    if (!mounted || !controller.value.isInitialized) return;

    final audioPlaying = _audio.isPlaying;
    if (audioPlaying && !controller.value.isPlaying) {
      controller.play();
    } else if (!audioPlaying && controller.value.isPlaying) {
      controller.pause();
    }

    final drift = (controller.value.position - _audio.player.position)
        .inMilliseconds
        .abs();
    if (drift > 2500) controller.seekTo(_audio.player.position);
  }

  void _teardown() {
    _generation++;
    _syncTimer?.cancel();
    _syncTimer = null;
    _controller?.dispose();
    _controller = null;
    _failed = false;
  }

  @override
  void dispose() {
    _teardown();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    if (controller != null && controller.value.isInitialized) {
      return Container(
        decoration: AppTheme.glowBox(radius: AppTheme.radiusLarge),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
          child: AspectRatio(
            aspectRatio: controller.value.aspectRatio,
            child: VideoPlayer(controller),
          ),
        ),
      );
    }

    return Center(
      child: Container(
        width: 260,
        height: 260,
        decoration: AppTheme.glowBox(radius: AppTheme.radiusLarge),
        child: _failed
            ? const Icon(Icons.movie_rounded, color: AppTheme.cyan, size: 96)
            : const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

/// Barras animadas. Decorativo: não analisa o som real, só reage ao play/pause.
class _AudioVisualizer extends StatefulWidget {
  final AudioPlayerService audio;

  const _AudioVisualizer({required this.audio});

  @override
  State<_AudioVisualizer> createState() => _AudioVisualizerState();
}

class _AudioVisualizerState extends State<_AudioVisualizer>
    with SingleTickerProviderStateMixin {
  static const int _barCount = 28;

  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  StreamSubscription<bool>? _sub;
  bool _playing = false;

  @override
  void initState() {
    super.initState();
    _apply(widget.audio.isPlaying);
    _sub = widget.audio.playingStream.listen((playing) {
      if (!mounted) return;
      setState(() => _apply(playing));
    });
  }

  void _apply(bool playing) {
    _playing = playing;
    if (playing) {
      _anim.repeat();
    } else {
      _anim.stop();
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 64,
      child: AnimatedBuilder(
        animation: _anim,
        builder: (context, _) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < _barCount; i++)
                Container(
                  width: 6,
                  height: 6 + 58 * _level(i),
                  decoration: BoxDecoration(
                    color: AppTheme.cyan.withValues(alpha: 0.55 + 0.45 * _level(i)),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  /// Altura relativa (0 a 1) da barra [i] no instante atual.
  double _level(int i) {
    if (!_playing) return 0.05;
    final t = _anim.value;
    final speed = 1 + (i % 3);
    final wave = math.sin(2 * math.pi * (t * speed + i * 0.13));
    final wave2 = math.sin(2 * math.pi * (t * 2 + i * 0.29));
    final mixed = 0.5 + 0.35 * wave + 0.15 * wave2;
    return mixed.clamp(0.08, 1.0);
  }
}

/// Folha do equalizador: liga/desliga, uma barra por banda e redefinir.
class _EqualizerSheet extends StatefulWidget {
  const _EqualizerSheet();

  @override
  State<_EqualizerSheet> createState() => _EqualizerSheetState();
}

class _EqualizerSheetState extends State<_EqualizerSheet> {
  final AudioPlayerService _audio = AudioPlayerService.instance;

  late final Future<AndroidEqualizerParameters?> _future =
      _audio.equalizerParameters();

  String _freqLabel(double hz) {
    if (hz >= 1000) {
      final k = hz / 1000;
      final text = k == k.roundToDouble()
          ? k.toStringAsFixed(0)
          : k.toStringAsFixed(1);
      return '$text kHz';
    }
    return '${hz.round()} Hz';
  }

  String _dbLabel(double db) {
    final value = db.toStringAsFixed(1);
    return db > 0 ? '+$value dB' : '$value dB';
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.8;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Equalizador',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  StreamBuilder<bool>(
                    stream: _audio.equalizerEnabledStream,
                    initialData: _audio.equalizerEnabled,
                    builder: (context, snapshot) {
                      return Switch(
                        value: snapshot.data ?? false,
                        activeThumbColor: AppTheme.cyan,
                        onChanged: _audio.setEqualizerEnabled,
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Flexible(
                child: FutureBuilder<AndroidEqualizerParameters?>(
                  future: _future,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Padding(
                        padding: EdgeInsets.all(32),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }

                    final params = snapshot.data;
                    if (snapshot.hasError || params == null) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 32),
                        child: Center(
                          child: Text(
                            'Não foi possível carregar o equalizador.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      );
                    }

                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: ListView(
                            shrinkWrap: true,
                            children: [
                              for (final band in params.bands)
                                StreamBuilder<double>(
                                  stream: band.gainStream,
                                  initialData: band.gain,
                                  builder: (context, gainSnap) {
                                    final gain = (gainSnap.data ?? 0)
                                        .clamp(
                                          params.minDecibels,
                                          params.maxDecibels,
                                        )
                                        .toDouble();

                                    return Row(
                                      children: [
                                        SizedBox(
                                          width: 64,
                                          child: Text(
                                            _freqLabel(band.centerFrequency),
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall,
                                          ),
                                        ),
                                        Expanded(
                                          child: Slider(
                                            value: gain,
                                            min: params.minDecibels,
                                            max: params.maxDecibels,
                                            onChanged: band.setGain,
                                          ),
                                        ),
                                        SizedBox(
                                          width: 66,
                                          child: Text(
                                            _dbLabel(gain),
                                            textAlign: TextAlign.end,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall,
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: _audio.resetEqualizer,
                            icon: const Icon(Icons.restart_alt_rounded),
                            label: const Text('Redefinir'),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
