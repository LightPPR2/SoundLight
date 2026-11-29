import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum RepeatMode { off, all, one }

class MusicControls extends StatelessWidget {
  final bool isPlaying;
  final bool shuffle;
  final RepeatMode repeatMode;

  final VoidCallback? onPlayPause;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback? onToggleShuffle;
  final VoidCallback? onToggleRepeat;

  const MusicControls({
    super.key,
    required this.isPlaying,
    this.shuffle = false,
    this.repeatMode = RepeatMode.off,
    this.onPlayPause,
    this.onPrevious,
    this.onNext,
    this.onToggleShuffle,
    this.onToggleRepeat,
  });

  @override
  Widget build(BuildContext context) {
    final repeatActive = repeatMode != RepeatMode.off;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        IconButton(
          tooltip: 'Aleatório',
          onPressed: onToggleShuffle,
          icon: Icon(
            Icons.shuffle_rounded,
            color: shuffle ? AppTheme.cyan : AppTheme.textSecondary,
          ),
        ),
        IconButton(
          tooltip: 'Anterior',
          onPressed: onPrevious,
          iconSize: 36,
          icon: const Icon(Icons.skip_previous_rounded),
        ),
        IconButton(
          tooltip: isPlaying ? 'Pausar' : 'Reproduzir',
          onPressed: onPlayPause,
          iconSize: 68,
          icon: Icon(
            isPlaying
                ? Icons.pause_circle_filled_rounded
                : Icons.play_circle_fill_rounded,
            color: AppTheme.cyan,
          ),
        ),
        IconButton(
          tooltip: 'Próxima',
          onPressed: onNext,
          iconSize: 36,
          icon: const Icon(Icons.skip_next_rounded),
        ),
        IconButton(
          tooltip: switch (repeatMode) {
            RepeatMode.off => 'Repetir: desligado',
            RepeatMode.all => 'Repetir: todas',
            RepeatMode.one => 'Repetir: uma',
          },
          onPressed: onToggleRepeat,
          icon: Icon(
            repeatMode == RepeatMode.one
                ? Icons.repeat_one_rounded
                : Icons.repeat_rounded,
            color: repeatActive ? AppTheme.cyan : AppTheme.textSecondary,
          ),
        ),
      ],
    );
  }
}
