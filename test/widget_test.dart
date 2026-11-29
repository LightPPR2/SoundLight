import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:soundlight/main.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('App abre e mostra a navegação inferior', (tester) async {
    await tester.pumpWidget(const SoundLightApp());
    await tester.pumpAndSettle();

    expect(find.text('Início'), findsOneWidget);
    expect(find.text('YouTube'), findsOneWidget);
    expect(find.text('Downloads'), findsOneWidget);
    expect(find.text('Playlists'), findsWidgets);
    expect(find.text('Player'), findsWidgets);
  });

  testWidgets('Trocar de aba mostra a tela correspondente', (tester) async {
    await tester.pumpWidget(const SoundLightApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('nav-playlists')));
    await tester.pumpAndSettle();

    expect(find.text('Nenhuma playlist criada'), findsOneWidget);
  });
}
