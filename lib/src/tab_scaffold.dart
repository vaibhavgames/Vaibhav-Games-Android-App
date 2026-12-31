import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/tab_navigation.dart';
import 'package:vaibhav_games/src/view/games/games_screen.dart';
import 'package:vaibhav_games/src/view/home/home_screen.dart';
import 'package:vaibhav_games/src/view/settings/settings_screen.dart';
import 'package:vaibhav_games/src/view/stats/stats_screen.dart';

/// Root tab scaffold inspired by `lichess-org/mobile/lib/src/tab_scaffold.dart`.
/// Preserves tab state with an [IndexedStack] and returns to Home on back press
/// from non-Home tabs.
class MainTabScaffold extends ConsumerWidget {
  const MainTabScaffold({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentTab = ref.watch(currentBottomTabProvider);

    return PopScope(
      canPop: currentTab == BottomTab.home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && currentTab != BottomTab.home) {
          ref.read(currentBottomTabProvider.notifier).select(BottomTab.home);
        }
      },
      child: Scaffold(
        body: IndexedStack(
          index: currentTab.index,
          children: const [
            HomeScreen(),
            GamesScreen(),
            StatsScreen(),
            SettingsScreen(),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: currentTab.index,
          onDestinationSelected: (index) {
            ref
                .read(currentBottomTabProvider.notifier)
                .select(BottomTab.values[index]);
          },
          destinations: [
            for (final tab in BottomTab.values)
              NavigationDestination(
                icon: Icon(tab.icon),
                label: tab.label,
              ),
          ],
        ),
      ),
    );
  }
}
