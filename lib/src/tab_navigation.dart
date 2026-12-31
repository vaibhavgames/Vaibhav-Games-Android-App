import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Bottom navigation tabs inspired by `lichess-org/mobile/lib/src/tab_navigation.dart`.
enum BottomTab {
  home(label: 'Home', icon: Icons.home_rounded),
  games(label: 'Games', icon: Icons.grid_view_rounded),
  stats(label: 'Stats', icon: Icons.insights_rounded),
  settings(label: 'Settings', icon: Icons.settings_rounded);

  const BottomTab({required this.label, required this.icon});

  final String label;
  final IconData icon;
}

final currentBottomTabProvider =
    NotifierProvider<CurrentBottomTabNotifier, BottomTab>(
  CurrentBottomTabNotifier.new,
);

class CurrentBottomTabNotifier extends Notifier<BottomTab> {
  @override
  BottomTab build() => BottomTab.home;

  void select(BottomTab tab) {
    state = tab;
  }
}
