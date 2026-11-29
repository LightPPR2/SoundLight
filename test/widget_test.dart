import 'package:flutter_test/flutter_test.dart';

import 'package:soundlight/main.dart';

void main() {
  testWidgets('App abre e mostra a navegação inferior', (tester) async {
    await tester.pumpWidget(const SoundLightApp());

    // As 5 abas existem na barra inferior.
    expect(find.text('Início'), findsOneWidget);
    expect(find.text('YouTube'), findsWidgets);
    expect(find.text('Downloads'), findsWidgets);
    expect(find.text('Playlists'), findsWidgets);
    expect(find.text('Player'), findsWidgets);
  });

  testWidgets('Trocar de aba mostra a tela correspondente', (tester) async {
    await tester.pumpWidget(const SoundLightApp());

    // Toca na aba Playlists (o texto aparece na barra inferior).
    await tester.tap(find.text('Playlists').last);
    await tester.pumpAndSettle();

    expect(find.text('Nenhuma playlist criada'), findsOneWidget);
  });
}
