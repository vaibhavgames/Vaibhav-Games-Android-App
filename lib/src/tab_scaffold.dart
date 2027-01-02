import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';
import 'package:vaibhav_games/src/tab_navigation.dart';
import 'package:vaibhav_games/src/view/games/games_screen.dart';
import 'package:vaibhav_games/src/view/home/home_screen.dart';
import 'package:vaibhav_games/src/view/settings/settings_screen.dart';
import 'package:vaibhav_games/src/view/stats/stats_screen.dart';
import 'package:vaibhav_games/src/widgets/haptics.dart';

/// Root tab scaffold modeled after `lichess-org/mobile/lib/src/tab_scaffold.dart`.
/// Preserves tab state with an [IndexedStack], scrolls to top on re-tap, adapts
/// to a [NavigationRail] on wide/landscape layouts, and returns to Home on back.
class MainTabScaffold extends ConsumerWidget {
  const MainTabScaffold({super.key});

  void _onSelectTab(WidgetRef ref, BottomTab current, int index) {
    final target = BottomTab.values[index];
    AppHaptics.selection(ref);
    if (target == current) {
      final controller = ref.read(tabScrollControllerProvider(target));
      if (controller.hasClients && controller.offset > 0) {
        controller.animateTo(
          0,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        );
      }
      return;
    }
    ref.read(currentBottomTabProvider.notifier).select(target);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentTab = ref.watch(currentBottomTabProvider);
    final palette = context.palette;
    final useRail = MediaQuery.sizeOf(context).width >= 720;

    final body = IndexedStack(
      index: currentTab.index,
      children: const [
        HomeScreen(),
        GamesScreen(),
        StatsScreen(),
        SettingsScreen(),
      ],
    );

    return PopScope(
      canPop: currentTab == BottomTab.home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && currentTab != BottomTab.home) {
          ref.read(currentBottomTabProvider.notifier).select(BottomTab.home);
        }
      },
      child: useRail
          ? Scaffold(
              body: Row(
                children: [
                  SafeArea(
                    right: false,
                    child: NavigationRail(
                      selectedIndex: currentTab.index,
                      labelType: NavigationRailLabelType.all,
                      onDestinationSelected: (idx) =>
                          _onSelectTab(ref, currentTab, idx),
                      destinations: [
                        for (final tab in BottomTab.values)
                          NavigationRailDestination(
                            icon: Icon(tab.icon),
                            selectedIcon: Icon(tab.selectedIcon),
                            label: Text(tab.label),
                          ),
                      ],
                    ),
                  ),
                  VerticalDivider(
                    width: 0.75,
                    thickness: 0.75,
                    color: palette.borderSubtle,
                  ),
                  Expanded(child: body),
                ],
              ),
            )
          : Scaffold(
              body: body,
              bottomNavigationBar: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.surface,
                  border: Border(
                    top: BorderSide(color: palette.borderSubtle, width: 0.75),
                  ),
                ),
                child: NavigationBar(
                  selectedIndex: currentTab.index,
                  onDestinationSelected: (idx) =>
                      _onSelectTab(ref, currentTab, idx),
                  destinations: [
                    for (final tab in BottomTab.values)
                      NavigationDestination(
                        icon: Icon(tab.icon),
                        selectedIcon: Icon(tab.selectedIcon),
                        label: tab.label,
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}
