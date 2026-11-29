import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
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

    expect(find.byType(NavigationBar), findsOneWidget);

    expect(find.text('Início'), findsWidgets);
    expect(find.text('YouTube'), findsWidgets);
    expect(find.text('Downloads'), findsWidgets);
    expect(find.text('Playlists'), findsWidgets);
    expect(find.text('Player'), findsWidgets);

    final navigationBar = tester.widget<NavigationBar>(
      find.byType(NavigationBar),
    );

    expect(navigationBar.selectedIndex, 0);
    expect(navigationBar.destinations.length, 5);
  });

  testWidgets('Trocar de aba mostra a tela correspondente', (tester) async {
    await tester.pumpWidget(const SoundLightApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('nav-playlists')));
    await tester.pumpAndSettle();

    final navigationBar = tester.widget<NavigationBar>(
      find.byType(NavigationBar),
    );

    expect(navigationBar.selectedIndex, 3);
    expect(find.text('Nenhuma playlist criada'), findsOneWidget);
  });
}
