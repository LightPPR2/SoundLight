import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/music.dart';

class FileService {
  static const List<String> audioExtensions = [
    'mp3',
    'm4a',
    'aac',
    'wav',
    'flac',
    'ogg',
    'opus',
  ];

  static const List<String> videoExtensions = [
    'mp4',
    'mkv',
    'webm',
    'mov',
    '3gp',
  ];

  static const String _libraryKey = 'library_musics';
  static const String _recentKey = 'recent_music_ids';
  static const int _recentLimit = 20;

  /// Pasta interna do app onde os arquivos importados ficam guardados.
  Future<Directory> _libraryDir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/library');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  String _fileName(String path) => path.split(RegExp(r'[\\/]')).last;

  String _extension(String name) {
    final dot = name.lastIndexOf('.');
    if (dot < 0 || dot == name.length - 1) return '';
    return name.substring(dot + 1).toLowerCase();
  }

  String _titleFromName(String name) {
    final dot = name.lastIndexOf('.');
    final base = dot > 0 ? name.substring(0, dot) : name;
    return base.replaceAll('_', ' ').trim();
  }

  /// Abre o seletor de arquivos e importa os escolhidos para a pasta do app.
  /// Retorna lista vazia se o usuário cancelar.
  /// Não salva na biblioteca: use [addToLibrary] com o resultado.
  Future<List<Music>> pickAndImport() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.custom,
      allowedExtensions: [...audioExtensions, ...videoExtensions],
    );

    if (result == null) return [];

    final dir = await _libraryDir();
    final imported = <Music>[];

    for (final picked in result.files) {
      final sourcePath = picked.path;
      if (sourcePath == null) continue;

      try {
        final originalName =
            _fileName(picked.name.isNotEmpty ? picked.name : sourcePath);
        final ext = _extension(originalName);
        final isVideo = videoExtensions.contains(ext);

        final stamp = DateTime.now().microsecondsSinceEpoch;
        final destPath = '${dir.path}/${stamp}_$originalName';
        await File(sourcePath).copy(destPath);

        imported.add(
          Music(
            id: destPath,
            title: _titleFromName(originalName),
            path: destPath,
            source: MusicSource.local,
            kind: isVideo ? MediaKind.video : MediaKind.audio,
          ),
        );
      } catch (_) {
        // Arquivo ilegível ou sem permissão: ignora e segue para o próximo.
        continue;
      }
    }

    return imported;
  }

  /// Lê a biblioteca salva. Remove itens cujo arquivo local não existe mais.
  Future<List<Music>> loadLibrary() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_libraryKey);
    if (raw == null || raw.isEmpty) return [];

    try {
      final list = jsonDecode(raw) as List<dynamic>;
      final musics = list
          .map((e) => Music.fromJson(e as Map<String, dynamic>))
          .toList();

      return musics
          .where((m) =>
              m.source != MusicSource.local || File(m.path).existsSync())
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveLibrary(List<Music> musics) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _libraryKey,
      jsonEncode(musics.map((m) => m.toJson()).toList()),
    );
  }

  /// Adiciona músicas à biblioteca (ignora as que já existem) e salva.
  /// Devolve a biblioteca atualizada.
  Future<List<Music>> addToLibrary(List<Music> newMusics) async {
    final library = await loadLibrary();
    final ids = library.map((m) => m.id).toSet();

    final updated = [...library];
    for (final music in newMusics) {
      if (ids.add(music.id)) {
        updated.add(music);
      }
    }

    await _saveLibrary(updated);
    return updated;
  }

  /// Remove da biblioteca e dos recentes, e apaga o arquivo local.
  /// Devolve a biblioteca atualizada.
  Future<List<Music>> removeFromLibrary(Music music) async {
    final library = await loadLibrary();
    final updated = library.where((m) => m.id != music.id).toList();
    await _saveLibrary(updated);

    final prefs = await SharedPreferences.getInstance();
    final recent = prefs.getStringList(_recentKey) ?? [];
    await prefs.setStringList(
      _recentKey,
      recent.where((id) => id != music.id).toList(),
    );

    await deleteFile(music);
    return updated;
  }

  /// Registra que a música foi tocada (vai para o topo dos recentes).
  Future<void> markPlayed(Music music) async {
    final prefs = await SharedPreferences.getInstance();
    final recent = prefs.getStringList(_recentKey) ?? [];
    final updated = [music.id, ...recent.where((id) => id != music.id)]
        .take(_recentLimit)
        .toList();
    await prefs.setStringList(_recentKey, updated);
  }

  /// Músicas recentes, da mais nova para a mais antiga.
  Future<List<Music>> loadRecent() async {
    final prefs = await SharedPreferences.getInstance();
    final ids = prefs.getStringList(_recentKey) ?? [];
    if (ids.isEmpty) return [];

    final library = await loadLibrary();
    final byId = {for (final m in library) m.id: m};

    return [
      for (final id in ids)
        if (byId[id] != null) byId[id]!,
    ];
  }

  /// Apaga do armazenamento do app o arquivo de uma música local.
  Future<void> deleteFile(Music music) async {
    if (music.source != MusicSource.local) return;
    try {
      final file = File(music.path);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Se não conseguir apagar, não quebra o app.
    }
  }
}
