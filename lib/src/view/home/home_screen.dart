import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/constants.dart';
import 'package:vaibhav_games/src/model/game_launch_config.dart';
import 'package:vaibhav_games/src/model/game_meta.dart';
import 'package:vaibhav_games/src/model/glicko2.dart';
import 'package:vaibhav_games/src/model/home_layout.dart';
import 'package:vaibhav_games/src/service/arcade_repository.dart';
import 'package:vaibhav_games/src/service/settings_repository.dart';
import 'package:vaibhav_games/src/styles/styles.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';
import 'package:vaibhav_games/src/tab_navigation.dart';
import 'package:vaibhav_games/src/view/home/create_game_picker.dart';
import 'package:vaibhav_games/src/view/home/home_layout_sheet.dart';
import 'package:vaibhav_games/src/view/play/game_webview_screen.dart';
import 'package:vaibhav_games/src/widgets/game_icon.dart';
import 'package:vaibhav_games/src/widgets/haptics.dart';
import 'package:vaibhav_games/src/widgets/list_section.dart';
import 'package:vaibhav_games/src/widgets/mini_board_preview.dart';
import 'package:vaibhav_games/src/widgets/quick_launch_sheet.dart';
import 'package:vaibhav_games/src/widgets/rating_badge.dart';
import 'package:vaibhav_games/src/widgets/time_format.dart';

/// Minimalist, customizable Home lobby modeled after `org.lichess.mobileV2`.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final settings = ref.watch(appSettingsProvider);
    final store = ref.watch(arcadeStoreProvider);
    final scrollController = ref.watch(tabScrollControllerProvider(BottomTab.home));
    final activeList = store.activeGames.values.toList(growable: false);
    final isLight = Theme.of(context).brightness == Brightness.light;
    final enabledSections =
        settings.homeLayout.where((s) => s.enabled).toList(growable: false);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: palette.accent.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.extension_rounded, color: palette.accent, size: 17),
            ),
            const SizedBox(width: 10),
            Text.rich(
              TextSpan(
                text: 'vaibhav',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: palette.textStrong,
                  letterSpacing: -0.4,
                ),
                children: [
                  TextSpan(
                    text: '.games',
                    style: TextStyle(
                      fontWeight: FontWeight.w500,
                      color: palette.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Customize home screen',
            icon: const Icon(Icons.dashboard_customize_outlined),
            onPressed: () {
              AppHaptics.selection(ref);
              showHomeLayoutSheet(context);
            },
          ),
          IconButton(
            tooltip: isLight ? 'Switch to dark theme' : 'Switch to light theme',
            icon: Icon(
              isLight ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
            ),
            onPressed: () {
              AppHaptics.selection(ref);
              ref
                  .read(appSettingsProvider.notifier)
                  .setThemeMode(isLight ? ThemeMode.dark : ThemeMode.light);
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Create a game',
        onPressed: () {
          AppHaptics.light(ref);
          showCreateGamePicker(context, ref);
        },
        child: const Icon(Icons.add_rounded, size: 28),
      ),
      body: ListView(
        controller: scrollController,
        padding: const EdgeInsets.only(top: 6, bottom: 92),
        children: [
          if (enabledSections.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Column(
                  children: [
                    Icon(
                      Icons.dashboard_customize_outlined,
                      size: 40,
                      color: palette.textMuted,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'All home sections are hidden',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: palette.textStrong,
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () => showHomeLayoutSheet(context),
                      child: const Text('Customize home screen'),
                    ),
                  ],
                ),
              ),
            )
          else
            for (final section in enabledSections)
              ..._buildSection(
                context,
                ref,
                section.id,
                store: store,
                activeList: activeList,
              ),
          const SizedBox(height: 18),
          Center(
            child: Text(
              '$kAppName • 100% offline • No ads or accounts',
              style: TextStyle(fontSize: 11.5, color: palette.textMuted),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildSection(
    BuildContext context,
    WidgetRef ref,
    HomeSectionId id, {
    required dynamic store,
    required List<dynamic> activeList,
  }) {
    switch (id) {
      case HomeSectionId.ongoing:
        if (activeList.isEmpty) return const [];
        return [
          ListSection(
            header: 'Ongoing games',
            dividerIndent: 64,
            children: [
              for (final active in activeList)
                _OngoingGameTile(
                  game: findGameMeta(active.gameId as String) ?? kAllGames.first,
                  moveCount: active.moveCount as int,
                  mode: active.mode as String,
                  difficulty: active.difficulty as String?,
                  onResume: () {
                    AppHaptics.selection(ref);
                    openGameScreen(
                      context,
                      ref,
                      GameLaunchConfig(
                        gameId: active.gameId as String,
                        resume: true,
                      ),
                    );
                  },
                  onDiscard: () {
                    AppHaptics.light(ref);
                    ref
                        .read(arcadeStoreProvider.notifier)
                        .clearActiveGame(active.gameId as String);
                  },
                ),
            ],
          ),
          const SizedBox(height: 20),
        ];

      case HomeSectionId.quickPairing:
        return [
          const _QuickPairingSection(),
          const SizedBox(height: 22),
        ];

      case HomeSectionId.games:
        return [
          const _AllGamesSection(),
          const SizedBox(height: 22),
        ];

      case HomeSectionId.recentActivity:
        final recent = ref.watch(arcadeStoreProvider).history.take(4).toList();
        if (recent.isEmpty) return const [];
        return [
          ListSection(
            header: 'Recent games',
            headerTrailing: TextButton(
              onPressed: () {
                AppHaptics.selection(ref);
                ref
                    .read(currentBottomTabProvider.notifier)
                    .select(BottomTab.stats);
              },
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              ),
              child: const Text('See all'),
            ),
            dividerIndent: 62,
            children: [
              for (final entry in recent)
                _RecentGameTile(
                  game: findGameMeta(entry.gameId) ?? kAllGames.first,
                  outcome: entry.outcomeForUser,
                  mode: entry.mode,
                  difficulty: entry.difficulty,
                  moveCount: entry.moveCount,
                  endedAt: entry.endedAt,
                  ratingDelta: entry.ratingDelta,
                  onTap: () {
                    AppHaptics.selection(ref);
                    openGameScreen(
                      context,
                      ref,
                      GameLaunchConfig(
                        gameId: entry.gameId,
                        replayId: entry.id,
                      ),
                    );
                  },
                ),
            ],
          ),
          const SizedBox(height: 22),
        ];

      case HomeSectionId.boardTheme:
        return [
          const _BoardThemeStripSection(),
          const SizedBox(height: 8),
        ];
    }
  }
}

class _QuickPairingSection extends ConsumerWidget {
  const _QuickPairingSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final settings = ref.watch(appSettingsProvider);
    final game = findGameMeta(settings.quickPairGameId) ?? kAllGames.first;
    final store = ref.watch(arcadeStoreProvider);

    final presets = game.hasClock
        ? [
            _PoolPreset('3+2', 'Blitz • L4', palette.amber, 'ai', '3+2', '4'),
            _PoolPreset('5+0', 'Blitz • L4', palette.amber, 'ai', '5+0', '4'),
            _PoolPreset('10+5', 'Rapid • L5', palette.green, 'ai', '10+5', '5'),
            _PoolPreset(
              'Unlimited',
              'AI • L4',
              palette.accent,
              'ai',
              'off',
              '4',
            ),
            _PoolPreset('Max AI', 'Level 8', palette.red, 'ai', 'off', '8'),
            _PoolPreset('OTB', '10+5 • 2P', palette.green, 'pvp', '10+5', null),
          ]
        : [
            _PoolPreset('L2', 'Novice', palette.green, 'ai', null, '2'),
            _PoolPreset('L4', 'Club', palette.accent, 'ai', null, '4'),
            _PoolPreset('L5', 'Intermed.', palette.amber, 'ai', null, '5'),
            _PoolPreset('L6', 'Strong', palette.amber, 'ai', null, '6'),
            _PoolPreset('Max AI', 'Level 8', palette.red, 'ai', null, '8'),
            _PoolPreset('OTB', '2 Players', palette.green, 'pvp', null, null),
          ];

    return Padding(
      padding: Styles.horizontalBodyPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 0, 8),
            child: Row(
              children: [
                Text(
                  'Quick pairing',
                  style: Styles.sectionHeader.copyWith(color: palette.textMuted),
                ),
                const SizedBox(width: 8),
                PopupMenuButton<String>(
                  tooltip: 'Change quick pairing game',
                  onSelected: (id) {
                    AppHaptics.selection(ref);
                    ref.read(appSettingsProvider.notifier).setQuickPairGame(id);
                  },
                  itemBuilder: (_) => [
                    for (final g in kAllGames)
                      PopupMenuItem(
                        value: g.id,
                        child: Row(
                          children: [
                            GameIcon(game: g, size: 24),
                            const SizedBox(width: 10),
                            Text(
                              g.name,
                              style: TextStyle(
                                fontWeight: g.id == game.id
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                            if (g.id == game.id) ...[
                              const Spacer(),
                              Icon(
                                Icons.check_rounded,
                                size: 17,
                                color: palette.accent,
                              ),
                            ],
                          ],
                        ),
                      ),
                  ],
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          game.shortName,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: palette.accent,
                          ),
                        ),
                        Icon(
                          Icons.arrow_drop_down_rounded,
                          size: 16,
                          color: palette.accent,
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  game.engineName,
                  style: TextStyle(fontSize: 11.5, color: palette.textMuted),
                ),
              ],
            ),
          ),
          GridView.count(
            crossAxisCount: 3,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.24,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (final preset in presets)
                _QuickPoolTile(
                  title: preset.title,
                  subtitle: preset.subtitle,
                  accent: preset.accent,
                  onTap: () {
                    AppHaptics.light(ref);
                    openGameScreen(
                      context,
                      ref,
                      GameLaunchConfig(
                        gameId: game.id,
                        mode: preset.mode,
                        timeControl: preset.clock,
                        difficulty: preset.difficulty,
                      ),
                    );
                  },
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () {
                    AppHaptics.light(ref);
                    openGameScreen(
                      context,
                      ref,
                      GameLaunchConfig(gameId: game.id, mode: 'ai'),
                    );
                  },
                  icon: const Icon(Icons.play_arrow_rounded, size: 20),
                  label: const Text('vs Computer'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    AppHaptics.selection(ref);
                    final config = await showQuickLaunchSheet(
                      context,
                      game: game,
                      store: store,
                    );
                    if (config != null && context.mounted) {
                      await openGameScreen(context, ref, config);
                    }
                  },
                  icon: const Icon(Icons.tune_rounded, size: 18),
                  label: const Text('Custom game'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PoolPreset {
  const _PoolPreset(
    this.title,
    this.subtitle,
    this.accent,
    this.mode,
    this.clock,
    this.difficulty,
  );

  final String title;
  final String subtitle;
  final Color accent;
  final String mode;
  final String? clock;
  final String? difficulty;
}

class _AllGamesSection extends ConsumerWidget {
  const _AllGamesSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final store = ref.watch(arcadeStoreProvider);
    final isWide = MediaQuery.sizeOf(context).width >= 600;

    return Padding(
      padding: Styles.horizontalBodyPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 0, 8),
            child: Row(
              children: [
                Text(
                  'All 8 games',
                  style: Styles.sectionHeader.copyWith(color: palette.textMuted),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () {
                    AppHaptics.selection(ref);
                    ref
                        .read(currentBottomTabProvider.notifier)
                        .select(BottomTab.games);
                  },
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  ),
                  child: const Text('Catalog'),
                ),
              ],
            ),
          ),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: isWide ? 4 : 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: isWide ? 1.0 : 1.08,
            ),
            itemCount: kAllGames.length,
            itemBuilder: (context, index) {
              final game = kAllGames[index];
              final gs = store.statsFor(game.id);
              final hasActive = store.activeGames.containsKey(game.id);
              return _GameLobbyCard(
                game: game,
                rating: gs.rating.rating,
                rd: gs.rating.rd,
                played: gs.gamesPlayed,
                hasActive: hasActive,
                onTap: () {
                  AppHaptics.selection(ref);
                  openGameScreen(
                    context,
                    ref,
                    GameLaunchConfig(gameId: game.id),
                  );
                },
                onConfigure: () async {
                  AppHaptics.light(ref);
                  final config = await showQuickLaunchSheet(
                    context,
                    game: game,
                    store: store,
                  );
                  if (config != null && context.mounted) {
                    await openGameScreen(context, ref, config);
                  }
                },
              );
            },
          ),
        ],
      ),
    );
  }
}

class _BoardThemeStripSection extends ConsumerWidget {
  const _BoardThemeStripSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final settings = ref.watch(appSettingsProvider);

    return ListSection(
      header: 'Board theme',
      headerTrailing: Text(
        settings.boardTheme.label,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: palette.accent,
        ),
      ),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              for (var i = 0; i < VaibhavBoardTheme.values.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Builder(
                  builder: (context) {
                    final theme = VaibhavBoardTheme.values[i];
                    final selected = settings.boardTheme == theme;
                    return InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () {
                        AppHaptics.selection(ref);
                        ref
                            .read(appSettingsProvider.notifier)
                            .setBoardTheme(theme);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          color: selected
                              ? palette.accent.withValues(alpha: 0.16)
                              : palette.surfaceDeep,
                          border: Border.all(
                            color:
                                selected ? palette.accent : Colors.transparent,
                            width: 1.8,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            MiniBoardPreview(
                              boardTheme: theme,
                              size: 46,
                              showHighlight: selected,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              theme.label,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: selected
                                    ? palette.accent
                                    : palette.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _QuickPoolTile extends StatelessWidget {
  const _QuickPoolTile({
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(kTileRadius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                title,
                style: Styles.tabular.copyWith(
                  fontSize: 17.5,
                  fontWeight: FontWeight.w800,
                  color: palette.textStrong,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: accent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GameLobbyCard extends StatelessWidget {
  const _GameLobbyCard({
    required this.game,
    required this.rating,
    required this.rd,
    required this.played,
    required this.hasActive,
    required this.onTap,
    required this.onConfigure,
  });

  final GameMeta game;
  final double rating;
  final double rd;
  final int played;
  final bool hasActive;
  final VoidCallback onTap;
  final VoidCallback onConfigure;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(kCardRadius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onConfigure,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: hasActive
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(kCardRadius),
                  border: Border.all(
                    color: palette.accent.withValues(alpha: 0.75),
                    width: 1.4,
                  ),
                )
              : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  GameIcon(game: game, size: 38),
                  const Spacer(),
                  if (hasActive)
                    Container(
                      margin: const EdgeInsets.only(right: 2),
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: palette.accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                  IconButton(
                    tooltip: 'Configure ${game.name}',
                    icon: Icon(
                      Icons.tune_rounded,
                      size: 18,
                      color: palette.textMuted,
                    ),
                    visualDensity: VisualDensity.compact,
                    onPressed: onConfigure,
                  ),
                ],
              ),
              const Spacer(),
              Text(
                game.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: palette.textStrong,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                game.engineName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: palette.textMuted),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  RatingBadge(rating: rating, rd: rd, compact: true),
                  const Spacer(),
                  Text(
                    hasActive
                        ? 'Resume'
                        : (played == 0 ? game.engineBadge : '$played'),
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: hasActive ? palette.accent : palette.textMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OngoingGameTile extends StatelessWidget {
  const _OngoingGameTile({
    required this.game,
    required this.moveCount,
    required this.mode,
    required this.difficulty,
    required this.onResume,
    required this.onDiscard,
  });

  final GameMeta game;
  final int moveCount;
  final String mode;
  final String? difficulty;
  final VoidCallback onResume;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final modeLabel =
        mode == 'pvp' ? 'Over the Board' : 'vs AI L${difficulty ?? "4"}';
    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
      leading: GameIcon(game: game, size: 40),
      title: Text(
        game.name,
        style: TextStyle(
          fontSize: 15.5,
          fontWeight: FontWeight.w700,
          color: palette.textStrong,
        ),
      ),
      subtitle: Text(
        '$modeLabel • $moveCount move${moveCount == 1 ? '' : 's'}',
        style: TextStyle(fontSize: 12.5, color: palette.textMuted),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Discard saved game',
            icon: Icon(Icons.close_rounded, size: 19, color: palette.textMuted),
            onPressed: onDiscard,
          ),
          FilledButton(
            onPressed: onResume,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              minimumSize: Size.zero,
              textStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('Resume'),
          ),
        ],
      ),
      onTap: onResume,
    );
  }
}

class _RecentGameTile extends StatelessWidget {
  const _RecentGameTile({
    required this.game,
    required this.outcome,
    required this.mode,
    required this.difficulty,
    required this.moveCount,
    required this.endedAt,
    required this.ratingDelta,
    required this.onTap,
  });

  final GameMeta game;
  final String outcome;
  final String mode;
  final String? difficulty;
  final int moveCount;
  final int endedAt;
  final int? ratingDelta;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final (badge, color) = switch (outcome) {
      'win' || 'p1_win' => ('W', palette.green),
      'loss' || 'p2_win' => ('L', palette.red),
      _ => ('D', palette.amber),
    };
    final relTime = formatRelativeTime(endedAt);
    final opp = mode == 'pvp' ? 'OTB' : 'AI L${difficulty ?? "4"}';

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      leading: GameIcon(game: game, size: 36),
      title: Row(
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              badge,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${game.name} • $opp',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: palette.textStrong,
              ),
            ),
          ),
        ],
      ),
      subtitle: Text(
        '$moveCount moves${relTime.isNotEmpty ? ' • $relTime' : ''}',
        style: TextStyle(fontSize: 12, color: palette.textMuted),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (ratingDelta != null)
            Text(
              Glicko2Helper.formatDelta(ratingDelta),
              style: Styles.tabular.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: ratingDelta! >= 0 ? palette.green : palette.red,
              ),
            ),
          const SizedBox(width: 4),
          Icon(Icons.chevron_right_rounded, size: 20, color: palette.textMuted),
        ],
      ),
      onTap: onTap,
    );
  }
}
