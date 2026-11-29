import 'package:flutter/material.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../services/audio_service.dart';
import '../services/youtube_service.dart';
import '../theme/app_theme.dart';

class YoutubeScreen extends StatefulWidget {
  const YoutubeScreen({super.key});

  @override
  State<YoutubeScreen> createState() => _YoutubeScreenState();
}

class _YoutubeScreenState extends State<YoutubeScreen> {
  final TextEditingController _searchController = TextEditingController();
  final YoutubeService _youtube = YoutubeService();

  /// Criado só quando o primeiro vídeo é escolhido.
  YoutubePlayerController? _controller;

  bool _compact = false;
  bool _searching = false;
  String? _currentVideoId;
  String? _error;
  List<YoutubeVideo> _results = [];

  @override
  void dispose() {
    _searchController.dispose();
    _controller?.close();
    super.dispose();
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _playVideo(String videoId) async {
    // Evita áudio da biblioteca tocando junto com o vídeo.
    await AudioPlayerService.instance.pause();

    final controller = _controller;
    if (controller == null) {
      setState(() {
        _controller = YoutubePlayerController.fromVideoId(
          videoId: videoId,
          autoPlay: true,
          params: const YoutubePlayerParams(
            showControls: true,
            showFullscreenButton: true,
          ),
        );
        _currentVideoId = videoId;
      });
    } else {
      await controller.loadVideoById(videoId: videoId);
      if (mounted) setState(() => _currentVideoId = videoId);
    }
  }

  Future<void> _submit() async {
    final text = _searchController.text.trim();
    if (text.isEmpty || _searching) return;

    FocusScope.of(context).unfocus();

    // Link ou ID do YouTube: toca direto no player incorporado.
    final videoId = YoutubeService.extractVideoId(text);
    if (videoId != null) {
      await _playVideo(videoId);
      return;
    }

    setState(() {
      _searching = true;
      _error = null;
    });

    try {
      final results = await _youtube.search(text);
      if (!mounted) return;
      setState(() {
        _results = results;
        if (results.isEmpty) _error = 'Nenhum vídeo encontrado.';
      });
    } on YoutubeServiceException catch (e) {
      if (!mounted) return;
      setState(() {
        _results = [];
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _results = [];
        _error = 'Ocorreu um erro inesperado.';
      });
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Widget _buildPage(Widget? player) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('YouTube'),
        actions: [
          IconButton(
            tooltip: _compact ? 'Modo normal' : 'Modo compacto',
            onPressed: () => setState(() => _compact = !_compact),
            icon: Icon(
              _compact
                  ? Icons.open_in_full_rounded
                  : Icons.close_fullscreen_rounded,
              color: AppTheme.cyan,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          // Pesquisa
          TextField(
            controller: _searchController,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              hintText: 'Pesquisar ou colar link do YouTube',
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: AppTheme.textSecondary,
              ),
              suffixIcon: IconButton(
                onPressed: () => _searchController.clear(),
                icon: const Icon(
                  Icons.close_rounded,
                  color: AppTheme.textSecondary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Player incorporado
          if (player != null)
            Align(
              alignment: Alignment.center,
              child: FractionallySizedBox(
                widthFactor: _compact ? 0.55 : 1.0,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                  child: player,
                ),
              ),
            )
          else
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Container(
                decoration: AppTheme.glowBox(radius: AppTheme.radiusMedium),
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.ondemand_video_rounded,
                      color: AppTheme.cyan,
                      size: 44,
                    ),
                    SizedBox(height: 10),
                    Text(
                      'O player do YouTube aparecerá aqui',
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 24),

          // Resultados
          Text(
            'Resultados',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          if (_searching)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_results.isEmpty)
            _EmptyBox(
              icon: _error == null
                  ? Icons.search_rounded
                  : Icons.info_outline_rounded,
              message: _error ?? 'Pesquise um vídeo para começar.',
            )
          else
            for (final video in _results) ...[
              _VideoTile(
                video: video,
                isCurrent: video.id == _currentVideoId,
                onTap: () => _playVideo(video.id),
              ),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    if (controller == null) {
      return _buildPage(null);
    }

    return YoutubePlayerScaffold(
      controller: controller,
      aspectRatio: 16 / 9,
      builder: (context, player) => _buildPage(player),
    );
  }
}

class _VideoTile extends StatelessWidget {
  final YoutubeVideo video;
  final bool isCurrent;
  final VoidCallback onTap;

  const _VideoTile({
    required this.video,
    required this.isCurrent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: 96,
      height: 54,
      color: AppTheme.surfaceHigh,
      child: const Icon(
        Icons.ondemand_video_rounded,
        color: AppTheme.cyan,
      ),
    );

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
          border: Border.all(
            color: isCurrent
                ? AppTheme.cyan.withOpacity(0.6)
                : AppTheme.cyan.withOpacity(0.1),
          ),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
              child: video.thumbnailUrl.isEmpty
                  ? placeholder
                  : Image.network(
                      video.thumbnailUrl,
                      width: 96,
                      height: 54,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => placeholder,
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    video.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: isCurrent
                              ? AppTheme.cyan
                              : AppTheme.textPrimary,
                          fontSize: 14,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    video.channel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyBox extends StatelessWidget {
  final IconData icon;
  final String message;

  const _EmptyBox({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        border: Border.all(color: AppTheme.cyan.withOpacity(0.1)),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppTheme.textSecondary, size: 32),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
