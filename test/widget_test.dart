import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:soundlight/models/music.dart';
import 'package:soundlight/models/playlist.dart';
import 'package:soundlight/theme/app_theme.dart';
import 'package:soundlight/widgets/bottom_nav.dart';

void main() {
  testWidgets('Barra inferior mostra as 5 abas e avisa o toque', (tester) async {
    var tapped = -1;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          bottomNavigationBar: BottomNav(
            currentIndex: 0,
            onTap: (i) => tapped = i,
          ),
        ),
      ),
    );

    expect(find.text('Início'), findsOneWidget);
    expect(find.text('YouTube'), findsOneWidget);
    expect(find.text('Downloads'), findsOneWidget);
    expect(find.text('Playlists'), findsOneWidget);
    expect(find.text('Player'), findsOneWidget);

    await tester.tap(find.text('Playlists'));
    await tester.pump();
    expect(tapped, 3);
  });

  test('Music converte para JSON e volta igual', () {
    const music = Music(
      id: 'a',
      title: 'Faixa',
      path: '/tmp/a.mp3',
      source: MusicSource.local,
    );

    final copy = Music.fromJson(music.toJson());

    expect(copy.id, 'a');
    expect(copy.title, 'Faixa');
    expect(copy.source, MusicSource.local);
    expect(copy.kind, MediaKind.audio);
  });

  test('Playlist adiciona, evita duplicada, reordena e remove', () {
    var p = Playlist(id: '1', name: 'Teste');

    p = p.addMusic('a').addMusic('b').addMusic('c').addMusic('a');
    expect(p.musicIds, ['a', 'b', 'c']);

    p = p.moveMusic(0, 2);
    expect(p.musicIds, ['b', 'c', 'a']);

    p = p.removeMusic('c');
    expect(p.musicIds, ['b', 'a']);
  });
}
