import 'dart:io';

import 'package:flutter/material.dart';

import '../models/music.dart';
import '../theme/app_theme.dart';

class MusicCard extends StatelessWidget {
  final Music music;
  final bool isPlaying;
  final VoidCallback? onTap;

  /// Widget opcional à direita (ex.: botão de menu ou remover).
  final Widget? trailing;

  const MusicCard({
    super.key,
    required this.music,
    this.isPlaying = false,
    this.onTap,
    this.trailing,
  });

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes;
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Widget _buildCover() {
    final cover = music.coverPath;
    final placeholder = Icon(
      music.kind == MediaKind.video
          ? Icons.movie_rounded
          : Icons.music_note_rounded,
      color: AppTheme.cyan,
    );

    Widget child = placeholder;
    if (cover != null && cover.isNotEmpty) {
      final isNetwork = cover.startsWith('http');
      child = ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
        child: isNetwork
            ? Image.network(
                cover,
                width: 50,
                height: 50,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => placeholder,
              )
            : Image.file(
                File(cover),
                width: 50,
                height: 50,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => placeholder,
              ),
      );
    }

    return Container(
      width: 50,
      height: 50,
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
    final theme = Theme.of(context);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
          border: Border.all(
            color: isPlaying
                ? AppTheme.cyan.withOpacity(0.6)
                : AppTheme.cyan.withOpacity(0.1),
          ),
          boxShadow: isPlaying
              ? [
                  BoxShadow(
                    color: AppTheme.cyan.withOpacity(0.15),
                    blurRadius: 14,
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            _buildCover(),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    music.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: isPlaying ? AppTheme.cyan : AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    music.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (music.duration > Duration.zero) ...[
              const SizedBox(width: 8),
              Text(
                _formatDuration(music.duration),
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (isPlaying) ...[
              const SizedBox(width: 8),
              const Icon(
                Icons.graphic_eq_rounded,
                color: AppTheme.cyan,
                size: 20,
              ),
            ],
            if (trailing != null) ...[
              const SizedBox(width: 4),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}
