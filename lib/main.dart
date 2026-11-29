import 'dart:io';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import 'screens/downloads.dart';
import 'screens/home.dart';
import 'screens/player.dart';
import 'screens/playlists.dart';
import 'screens/youtube.dart';
import 'services/audio_service.dart';
import 'theme/app_theme.dart';
import 'widgets/bottom_nav.dart';
import 'widgets/mini_player.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Android 13+ exige permissão para mostrar a notificação do player.
  if (Platform.isAndroid) {
    try {
      await Permission.notification.request();
    } catch (_) {
      // Se falhar, o app abre mesmo assim.
    }
  }

  try {
    await AudioPlayerService.instance.init();
  } catch (_) {
    // Se a sessão de áudio falhar, o app abre mesmo assim.
  }

  runApp(const SoundLightApp());
}

class SoundLightApp extends StatelessWidget {
  const SoundLightApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SoundLight',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.dark,
      home: const MainShell(),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  static const int _playerIndex = 4;

  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final err = AudioPlayerService.initError;
      if (err != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 30),
            content: Text('Erro na notificação: $err'),
          ),
        );
      }
    });
  }

  void _goTo(int index) {
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final screens = <Widget>[
      HomeScreen(onNavigate: _goTo),
      const YoutubeScreen(),
      const DownloadsScreen(),
      const PlaylistsScreen(),
      const PlayerScreen(),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: screens,
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_currentIndex != _playerIndex)
            MiniPlayer(onOpenPlayer: () => _goTo(_playerIndex)),
          BottomNav(
            currentIndex: _currentIndex,
            onTap: _goTo,
          ),
        ],
      ),
    );
  }
}
