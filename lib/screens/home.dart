import 'package:flutter/material.dart';

import '../models/music.dart';
import '../services/audio_service.dart';
import '../services/file_service.dart';
import '../theme/app_theme.dart';
import '../widgets/music_card.dart';

class HomeScreen extends StatefulWidget {
  /// Troca de aba na navegação inferior (0 a 4).
  final ValueChanged<int> onNavigate;

  const HomeScreen({super.key, required this.onNavigate});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final FileService _files = FileService();
  final AudioPlayerService _audio = AudioPlayerService.instance;

  List<Music> _library = [];
  List<Music> _recent = [];
  bool _loading = true;
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final library = await _files.loadLibrary();
    final recent = await _files.loadRecent();
    if (!mounted) return;
    setState(() {
      _library = library;
      _recent = recent;
      _loading = false;
    });
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _import() async {
    if (_importing) return;
    setState(() => _importing = true);

    try {
      final imported = await _files.pickAndImport();
      if (imported.isNotEmpty) {
        await _files.addToLibrary(imported);
        await _reload();
        _showMessage(
          imported.length == 1
              ? '1 arquivo importado.'
              : '${imported.length} arquivos importados.',
        );
      } else {
        _showMessage('Nenhum arquivo foi selecionado.');
      }
    } catch (error) {
      _showMessage(error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _play(List<Music> list, int index) async {
    try {
      await _audio.playQueue(list, startIndex: index);
      await _files.markPlayed(list[index]);
      await _reload();
    } catch (_) {
      _showMessage('Não foi possível reproduzir essa mídia.');
    }
  }

  Future<void> _remove(Music music) async {
    if (_audio.currentMusic == music) {
      await _audio.stop();
    }
    await _files.removeFromLibrary(music);
    await _reload();
    _showMessage('Removida da biblioteca.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SoundLight'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Icon(
              Icons.graphic_eq_rounded,
              color: AppTheme.cyan.withOpacity(0.9),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            // Painel principal
            Container(
              padding: const EdgeInsets.all(20),
              decoration: AppTheme.glowBox(radius: AppTheme.radiusLarge),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Bem-vindo',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Sua música e seus vídeos em um só lugar.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _importing ? null : _import,
                    icon: _importing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.folder_open_rounded),
                    label: Text(
                      _importing ? 'Importando...' : 'Importar arquivos',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Atalhos
            const _SectionTitle('Atalhos'),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _ShortcutCard(
                    icon: Icons.ondemand_video_rounded,
                    label: 'YouTube',
                    onTap: () => widget.onNavigate(1),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ShortcutCard(
                    icon: Icons.download_rounded,
                    label: 'Downloads',
                    onTap: () => widget.onNavigate(2),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ShortcutCard(
                    icon: Icons.queue_music_rounded,
                    label: 'Playlists',
                    onTap: () => widget.onNavigate(3),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Músicas recentes
            const _SectionTitle('Músicas recentes'),
            const SizedBox(height: 12),
            if (_loading)
              const Center(child: CircularProgressIndicator())
            else if (_recent.isEmpty)
              const _EmptyState(
                icon: Icons.history_rounded,
                message: 'Nada reproduzido ainda.',
              )
            else
              _MusicList(
                musics: _recent,
                currentStream: _audio.currentMusicStream,
                initialCurrent: _audio.currentMusic,
                onTap: (index) => _play(_recent, index),
              ),
            const SizedBox(height: 24),

            // Biblioteca
            const _SectionTitle('Biblioteca'),
            const SizedBox(height: 12),
            if (_loading)
              const SizedBox.shrink()
            else if (_library.isEmpty)
              const _EmptyState(
                icon: Icons.library_music_rounded,
                message:
                    'Sua biblioteca está vazia. Importe arquivos para começar.',
              )
            else
              _MusicList(
                musics: _library,
                currentStream: _audio.currentMusicStream,
                initialCurrent: _audio.currentMusic,
                onTap: (index) => _play(_library, index),
                trailingBuilder: (music) => PopupMenuButton<String>(
                  icon: const Icon(
                    Icons.more_vert_rounded,
                    color: AppTheme.textSecondary,
                  ),
                  color: AppTheme.surfaceHigh,
                  onSelected: (value) {
                    if (value == 'remove') _remove(music);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'remove',
                      child: Text('Remover da biblioteca'),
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

class _MusicList extends StatelessWidget {
  final List<Music> musics;
  final Stream<Music?> currentStream;
  final Music? initialCurrent;
  final ValueChanged<int> onTap;
  final Widget Function(Music music)? trailingBuilder;

  const _MusicList({
    required this.musics,
    required this.currentStream,
    required this.initialCurrent,
    required this.onTap,
    this.trailingBuilder,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Music?>(
      stream: currentStream,
      initialData: initialCurrent,
      builder: (context, snapshot) {
        final current = snapshot.data;

        return Column(
          children: [
            for (var i = 0; i < musics.length; i++) ...[
              MusicCard(
                music: musics[i],
                isPlaying: current == musics[i],
                onTap: () => onTap(i),
                trailing: trailingBuilder?.call(musics[i]),
              ),
              if (i < musics.length - 1) const SizedBox(height: 8),
            ],
          ],
        );
      },
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;

  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(text, style: Theme.of(context).textTheme.titleLarge);
  }
}

class _ShortcutCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ShortcutCard({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18),
        decoration: AppTheme.glowBox(radius: AppTheme.radiusMedium),
        child: Column(
          children: [
            Icon(icon, color: AppTheme.cyan, size: 28),
            const SizedBox(height: 8),
            Text(label, style: Theme.of(context).textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;

  const _EmptyState({required this.icon, required this.message});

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
