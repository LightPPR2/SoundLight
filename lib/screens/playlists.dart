import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/music.dart';
import '../models/playlist.dart';
import '../services/audio_service.dart';
import '../services/file_service.dart';
import '../theme/app_theme.dart';
import '../widgets/music_card.dart';

/// Persistência das playlists (JSON no shared_preferences).
class _PlaylistStore {
  static const String _key = 'playlists';

  static Future<List<Playlist>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null || raw.isEmpty) return [];
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => Playlist.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveAll(List<Playlist> playlists) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode(playlists.map((p) => p.toJson()).toList()),
    );
  }

  static Future<void> save(Playlist playlist) async {
    final all = await load();
    final index = all.indexWhere((p) => p.id == playlist.id);
    if (index < 0) {
      all.add(playlist);
    } else {
      all[index] = playlist;
    }
    await saveAll(all);
  }
}

String _countLabel(int n) => n == 1 ? '1 música' : '$n músicas';

class PlaylistsScreen extends StatefulWidget {
  const PlaylistsScreen({super.key});

  @override
  State<PlaylistsScreen> createState() => _PlaylistsScreenState();
}

class _PlaylistsScreenState extends State<PlaylistsScreen> {
  List<Playlist> _playlists = [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final list = await _PlaylistStore.load();
    if (!mounted) return;
    setState(() => _playlists = list);
  }

  Future<String?> _askName({
    required String title,
    required String confirm,
    String initial = '',
  }) {
    final controller = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceHigh,
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 40,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Nome da playlist'),
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(confirm),
          ),
        ],
      ),
    );
  }

  Future<void> _create() async {
    final name = await _askName(title: 'Nova playlist', confirm: 'Criar');
    if (name == null || name.isEmpty) return;

    final playlist = Playlist(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name,
    );
    await _PlaylistStore.save(playlist);
    await _reload();
  }

  Future<void> _rename(Playlist playlist) async {
    final name = await _askName(
      title: 'Renomear playlist',
      confirm: 'Salvar',
      initial: playlist.name,
    );
    if (name == null || name.isEmpty) return;

    await _PlaylistStore.save(playlist.copyWith(name: name));
    await _reload();
  }

  Future<void> _delete(Playlist playlist) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceHigh,
        title: const Text('Excluir playlist'),
        content: Text(
          'Excluir "${playlist.name}"? As músicas continuam na biblioteca.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final all = await _PlaylistStore.load();
    await _PlaylistStore.saveAll(
      all.where((p) => p.id != playlist.id).toList(),
    );
    await _reload();
  }

  Future<void> _open(Playlist playlist) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlaylistDetailScreen(playlist: playlist),
      ),
    );
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Playlists')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        backgroundColor: AppTheme.cyan,
        foregroundColor: const Color(0xFF00252B),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
        ),
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Nova playlist',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          if (_playlists.isEmpty)
            Container(
              width: double.infinity,
              padding:
                  const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
              decoration: AppTheme.glowBox(radius: AppTheme.radiusLarge),
              child: Column(
                children: [
                  const Icon(
                    Icons.queue_music_rounded,
                    color: AppTheme.cyan,
                    size: 48,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Nenhuma playlist criada',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Crie uma playlist para organizar suas músicas e a ordem de reprodução.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            )
          else
            for (final playlist in _playlists) ...[
              _PlaylistTile(
                playlist: playlist,
                onTap: () => _open(playlist),
                onRename: () => _rename(playlist),
                onDelete: () => _delete(playlist),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

class _PlaylistTile extends StatelessWidget {
  final Playlist playlist;
  final VoidCallback onTap;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  const _PlaylistTile({
    required this.playlist,
    required this.onTap,
    required this.onRename,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
        decoration: AppTheme.glowBox(radius: AppTheme.radiusMedium),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: AppTheme.surfaceHigh,
                borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                border: Border.all(color: AppTheme.cyan.withOpacity(0.3)),
              ),
              child: const Icon(
                Icons.queue_music_rounded,
                color: AppTheme.cyan,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    playlist.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _countLabel(playlist.length),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              icon: const Icon(
                Icons.more_vert_rounded,
                color: AppTheme.textSecondary,
              ),
              color: AppTheme.surfaceHigh,
              onSelected: (value) {
                if (value == 'rename') onRename();
                if (value == 'delete') onDelete();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'rename', child: Text('Renomear')),
                PopupMenuItem(value: 'delete', child: Text('Excluir')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Tela de uma playlist: tocar, adicionar, remover e reordenar músicas.
class PlaylistDetailScreen extends StatefulWidget {
  final Playlist playlist;

  const PlaylistDetailScreen({super.key, required this.playlist});

  @override
  State<PlaylistDetailScreen> createState() => _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends State<PlaylistDetailScreen> {
  final FileService _files = FileService();
  final AudioPlayerService _audio = AudioPlayerService.instance;

  late Playlist _playlist;
  List<Music> _library = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _playlist = widget.playlist;
    _loadLibrary();
  }

  Future<void> _loadLibrary() async {
    final library = await _files.loadLibrary();
    if (!mounted) return;

    // Remove da playlist músicas que não existem mais na biblioteca.
    final ids = library.map((m) => m.id).toSet();
    var cleaned = _playlist;
    for (final id in _playlist.musicIds) {
      if (!ids.contains(id)) cleaned = cleaned.removeMusic(id);
    }

    setState(() {
      _library = library;
      _playlist = cleaned;
      _loading = false;
    });

    if (cleaned.length != _playlist.length || cleaned != _playlist) {
      await _PlaylistStore.save(cleaned);
    }
  }

  /// Músicas da playlist, na ordem de reprodução.
  List<Music> get _musics {
    final byId = {for (final m in _library) m.id: m};
    return [
      for (final id in _playlist.musicIds)
        if (byId[id] != null) byId[id]!,
    ];
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _commit(Playlist updated) async {
    setState(() => _playlist = updated);
    await _PlaylistStore.save(updated);
  }

  Future<void> _play(int index) async {
    final list = _musics;
    if (list.isEmpty) return;

    try {
      await _audio.playQueue(list, startIndex: index);
      await _files.markPlayed(list[index]);
    } catch (_) {
      _showMessage('Não foi possível reproduzir essa mídia.');
    }
  }

  Future<void> _addMusics() async {
    final available =
        _library.where((m) => !_playlist.contains(m.id)).toList();

    if (available.isEmpty) {
      _showMessage(
        _library.isEmpty
            ? 'Sua biblioteca está vazia. Importe arquivos na aba Início.'
            : 'Todas as músicas da biblioteca já estão nesta playlist.',
      );
      return;
    }

    final selected = await showModalBottomSheet<List<Music>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTheme.radiusLarge),
        ),
      ),
      builder: (_) => _AddMusicSheet(musics: available),
    );

    if (selected == null || selected.isEmpty) return;

    var updated = _playlist;
    for (final music in selected) {
      updated = updated.addMusic(music.id);
    }
    await _commit(updated);
  }

  void _onReorder(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex -= 1;
    _commit(_playlist.moveMusic(oldIndex, newIndex));
  }

  @override
  Widget build(BuildContext context) {
    final musics = _musics;

    return Scaffold(
      appBar: AppBar(
        title: Text(_playlist.name, maxLines: 1),
        actions: [
          IconButton(
            tooltip: 'Adicionar músicas',
            onPressed: _loading ? null : _addMusics,
            icon: const Icon(Icons.playlist_add_rounded, color: AppTheme.cyan),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : musics.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.library_music_rounded,
                          color: AppTheme.textSecondary,
                          size: 48,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Esta playlist está vazia.',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: _addMusics,
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Adicionar músicas'),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _countLabel(musics.length),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                          ElevatedButton.icon(
                            onPressed: () => _play(0),
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text('Tocar'),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: StreamBuilder<Music?>(
                        stream: _audio.currentMusicStream,
                        initialData: _audio.currentMusic,
                        builder: (context, snapshot) {
                          final current = snapshot.data;

                          return ReorderableListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                            buildDefaultDragHandles: false,
                            itemCount: musics.length,
                            onReorder: _onReorder,
                            itemBuilder: (context, index) {
                              final music = musics[index];

                              return Padding(
                                key: ValueKey(music.id),
                                padding: const EdgeInsets.only(bottom: 8),
                                child: MusicCard(
                                  music: music,
                                  isPlaying: current == music,
                                  onTap: () => _play(index),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'Remover da playlist',
                                        onPressed: () => _commit(
                                          _playlist.removeMusic(music.id),
                                        ),
                                        icon: const Icon(
                                          Icons.remove_circle_outline_rounded,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                      ReorderableDragStartListener(
                                        index: index,
                                        child: const Padding(
                                          padding: EdgeInsets.all(8),
                                          child: Icon(
                                            Icons.drag_handle_rounded,
                                            color: AppTheme.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
    );
  }
}

/// Seleção múltipla de músicas da biblioteca para adicionar à playlist.
class _AddMusicSheet extends StatefulWidget {
  final List<Music> musics;

  const _AddMusicSheet({required this.musics});

  @override
  State<_AddMusicSheet> createState() => _AddMusicSheetState();
}

class _AddMusicSheetState extends State<_AddMusicSheet> {
  final Set<String> _selected = {};

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.of(context).size.height * 0.7;

    return SafeArea(
      child: SizedBox(
        height: height,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Adicionar músicas',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: widget.musics.length,
                itemBuilder: (context, index) {
                  final music = widget.musics[index];
                  return CheckboxListTile(
                    value: _selected.contains(music.id),
                    activeColor: AppTheme.cyan,
                    checkColor: const Color(0xFF00252B),
                    title: Text(
                      music.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      music.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    onChanged: (checked) {
                      setState(() {
                        if (checked == true) {
                          _selected.add(music.id);
                        } else {
                          _selected.remove(music.id);
                        }
                      });
                    },
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _selected.isEmpty
                      ? null
                      : () => Navigator.pop(
                            context,
                            widget.musics
                                .where((m) => _selected.contains(m.id))
                                .toList(),
                          ),
                  child: Text(
                    _selected.isEmpty
                        ? 'Selecione músicas'
                        : 'Adicionar (${_selected.length})',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
