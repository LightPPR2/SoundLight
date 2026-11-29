import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/music.dart';

class FileImportException implements Exception {
  final String message;
  const FileImportException(this.message);

  @override
  String toString() => message;
}

class FileService {
  static const List<String> audioExtensions = [
    'mp3', 'm4a', 'aac', 'wav', 'flac', 'ogg', 'opus',
  ];

  static const List<String> videoExtensions = [
    'mp4', 'mkv', 'webm', 'mov', '3gp',
  ];

  static const String _libraryKey = 'library_musics';
  static const String _recentKey = 'recent_music_ids';
  static const int _recentLimit = 20;

  Future<Directory> _libraryDir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/library');

    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }

    return dir;
  }

  String _extension(String name) {
    final dot = name.lastIndexOf('.');
    if (dot < 0 || dot == name.length - 1) return '';
    return name.substring(dot + 1).toLowerCase();
  }

  String _safeName(String name) {
    final cleaned = name
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    return cleaned.isEmpty ? 'arquivo_importado' : cleaned;
  }

  String _titleFromName(String name) {
    final dot = name.lastIndexOf('.');
    final base = dot > 0 ? name.substring(0, dot) : name;
    return base.replaceAll('_', ' ').trim();
  }

  Future<List<Music>> pickAndImport() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.custom,
      allowedExtensions: [...audioExtensions, ...videoExtensions],
      withReadStream: true,
    );

    if (result == null) return [];

    final dir = await _libraryDir();
    final imported = <Music>[];
    final errors = <String>[];

    for (final picked in result.files) {
      final originalName = _safeName(picked.name);
      final ext = _extension(originalName);

      if (!audioExtensions.contains(ext) && !videoExtensions.contains(ext)) {
        errors.add('$originalName: formato não suportado');
        continue;
      }

      final stamp = DateTime.now().microsecondsSinceEpoch;
      final destination = File('${dir.path}/${stamp}_$originalName');

      try {
        final sourcePath = picked.path;

        if (sourcePath != null && sourcePath.isNotEmpty) {
          await File(sourcePath).copy(destination.path);
        } else if (picked.readStream != null) {
          final output = destination.openWrite();
          try {
            await output.addStream(picked.readStream!);
          } finally {
            await output.close();
          }
        } else if (picked.bytes != null) {
          await destination.writeAsBytes(picked.bytes!, flush: true);
        } else {
          throw const FileImportException(
            'O Android não forneceu acesso ao conteúdo do arquivo.',
          );
        }

        if (!await destination.exists() ||
            await destination.length() == 0) {
          throw const FileImportException('O arquivo importado está vazio.');
        }

        imported.add(
          Music(
            id: destination.path,
            title: _titleFromName(originalName),
            path: destination.path,
            source: MusicSource.local,
            kind: videoExtensions.contains(ext)
                ? MediaKind.video
                : MediaKind.audio,
          ),
        );
      } catch (error) {
        errors.add('$originalName: $error');

        if (await destination.exists()) {
          await destination.delete();
        }
      }
    }

    if (imported.isEmpty && errors.isNotEmpty) {
      throw FileImportException(
        'Não foi possível importar os arquivos selecionados.\n'
        '${errors.take(3).join('\n')}',
      );
    }

    return imported;
  }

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
          .where((music) =>
              music.source != MusicSource.local ||
              File(music.path).existsSync())
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveLibrary(List<Music> musics) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      _libraryKey,
      jsonEncode(musics.map((music) => music.toJson()).toList()),
    );
  }

  Future<List<Music>> addToLibrary(List<Music> newMusics) async {
    final library = await loadLibrary();
    final ids = library.map((music) => music.id).toSet();
    final updated = [...library];

    for (final music in newMusics) {
      if (ids.add(music.id)) {
        updated.add(music);
      }
    }

    await _saveLibrary(updated);
    return updated;
  }

  Future<List<Music>> removeFromLibrary(Music music) async {
    final library = await loadLibrary();
    final updated =
        library.where((item) => item.id != music.id).toList();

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

  Future<void> markPlayed(Music music) async {
    final prefs = await SharedPreferences.getInstance();
    final recent = prefs.getStringList(_recentKey) ?? [];

    final updated = [
      music.id,
      ...recent.where((id) => id != music.id),
    ].take(_recentLimit).toList();

    await prefs.setStringList(_recentKey, updated);
  }

  Future<List<Music>> loadRecent() async {
    final prefs = await SharedPreferences.getInstance();
    final ids = prefs.getStringList(_recentKey) ?? [];

    if (ids.isEmpty) return [];

    final library = await loadLibrary();
    final byId = {for (final music in library) music.id: music};

    return [
      for (final id in ids)
        if (byId[id] != null) byId[id]!,
    ];
  }

  Future<void> deleteFile(Music music) async {
    if (music.source != MusicSource.local) return;

    try {
      final file = File(music.path);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Não interrompe a atualização da biblioteca.
    }
  }
}
