import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Bottom navigation tabs inspired by `lichess-org/mobile/lib/src/tab_navigation.dart`.
enum BottomTab {
  home(
    label: 'Home',
    icon: Icons.home_outlined,
    selectedIcon: Icons.home_rounded,
  ),
  games(
    label: 'Games',
    icon: Icons.grid_view_outlined,
    selectedIcon: Icons.grid_view_rounded,
  ),
  stats(
    label: 'Stats',
    icon: Icons.insights_outlined,
    selectedIcon: Icons.insights_rounded,
  ),
  settings(
    label: 'Settings',
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings_rounded,
  );

  const BottomTab({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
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

/// Shared scroll controllers so re-tapping an active tab smoothly scrolls to top.
final tabScrollControllerProvider =
    Provider.family<ScrollController, BottomTab>((ref, tab) {
  final controller = ScrollController();
  ref.onDispose(controller.dispose);
  return controller;
});
