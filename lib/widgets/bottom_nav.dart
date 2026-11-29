import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class BottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const BottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        border: Border(
          top: BorderSide(color: AppTheme.cyan.withOpacity(0.2)),
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.cyan.withOpacity(0.08),
            blurRadius: 16,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: Colors.transparent,
          indicatorColor: AppTheme.cyan.withOpacity(0.18),
          height: 68,
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? AppTheme.cyan : AppTheme.textSecondary,
            );
          }),
          iconTheme: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return IconThemeData(
              color: selected ? AppTheme.cyan : AppTheme.textSecondary,
              size: 26,
            );
          }),
        ),
        child: NavigationBar(
          selectedIndex: currentIndex,
          onDestinationSelected: onTap,
          elevation: 0,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_rounded),
              label: 'Início',
            ),
            NavigationDestination(
              icon: Icon(Icons.ondemand_video_rounded),
              label: 'YouTube',
            ),
            NavigationDestination(
              icon: Icon(Icons.download_rounded),
              label: 'Downloads',
            ),
            NavigationDestination(
              key: const ValueKey('nav-playlists'),
              icon: Icon(Icons.queue_music_rounded),
              label: 'Playlists',
            ),
            NavigationDestination(
              icon: Icon(Icons.play_circle_fill_rounded),
              label: 'Player',
            ),
          ],
        ),
      ),
    );
  }
}
