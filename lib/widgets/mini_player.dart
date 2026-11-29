import 'dart:io';

import 'package:flutter/material.dart';

import '../models/music.dart';
import '../services/audio_service.dart';
import '../theme/app_theme.dart';

class MiniPlayer extends StatelessWidget {
  final VoidCallback onOpenPlayer;

  const MiniPlayer({super.key, required this.onOpenPlayer});

  Widget _buildCover(Music? music) {
    final placeholder = Icon(
      music?.kind == MediaKind.video
          ? Icons.movie_rounded
          : Icons.music_note_rounded,
      color: AppTheme.cyan,
    );

    final cover = music?.coverPath;
    Widget child = placeholder;

    if (cover != null && cover.isNotEmpty) {
      final isNetwork = cover.startsWith('http');
      child = ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
        child: isNetwork
            ? Image.network(
                cover,
                width: 46,
                height: 46,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => placeholder,
              )
            : Image.file(
                File(cover),
                width: 46,
                height: 46,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => placeholder,
              ),
      );
    }

    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: AppTheme.surfaceHigh,
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
        border: Border.all(color: AppTheme.cyan.withOpacity(0.3)),
      ),
      child: Center(child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final audio = AudioPlayerService.instance;

    return StreamBuilder<Music?>(
      stream: audio.currentMusicStream,
      initialData: audio.currentMusic,
      builder: (context, musicSnap) {
        final music = musicSnap.data;
        final hasMusic = music != null;

        return GestureDetector(
          onTap: onOpenPlayer,
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            padding: const EdgeInsets.all(10),
            decoration: AppTheme.glowBox(radius: AppTheme.radiusMedium),
            child: Row(
              children: [
                _buildCover(music),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        music?.title ?? 'Nenhuma música selecionada',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        music?.artist ?? 'SoundLight',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                StreamBuilder<bool>(
                  stream: audio.playingStream,
                  initialData: audio.isPlaying,
                  builder: (context, playingSnap) {
                    final playing = playingSnap.data ?? false;
                    return IconButton(
                      tooltip: playing ? 'Pausar' : 'Reproduzir',
                      onPressed: hasMusic ? audio.togglePlayPause : null,
                      icon: Icon(
                        playing
                            ? Icons.pause_circle_filled_rounded
                            : Icons.play_circle_fill_rounded,
                        color: hasMusic
                            ? AppTheme.cyan
                            : AppTheme.textSecondary,
                        size: 38,
                      ),
                    );
                  },
                ),
                IconButton(
                  tooltip: 'Abrir player',
                  onPressed: onOpenPlayer,
                  icon: const Icon(
                    Icons.keyboard_arrow_up_rounded,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
