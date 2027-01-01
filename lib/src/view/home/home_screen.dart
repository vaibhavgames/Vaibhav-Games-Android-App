import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/constants.dart';
import 'package:vaibhav_games/src/model/game_launch_config.dart';
import 'package:vaibhav_games/src/model/game_meta.dart';
import 'package:vaibhav_games/src/service/arcade_repository.dart';
import 'package:vaibhav_games/src/service/settings_repository.dart';
import 'package:vaibhav_games/src/styles/styles.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';
import 'package:vaibhav_games/src/tab_navigation.dart';
import 'package:vaibhav_games/src/view/play/game_webview_screen.dart';
import 'package:vaibhav_games/src/widgets/game_icon.dart';
import 'package:vaibhav_games/src/widgets/mini_board_preview.dart';
import 'package:vaibhav_games/src/widgets/quick_launch_sheet.dart';
import 'package:vaibhav_games/src/widgets/rating_badge.dart';

/// Lichess-inspired mobile lobby home screen mirroring `vaibhavgames.github.io`.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final settings = ref.watch(appSettingsProvider);
    final store = ref.watch(arcadeStoreProvider);
    final activeList = store.activeGames.values.toList(growable: false);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.extension_rounded, color: palette.accent, size: 22),
            const SizedBox(width: 8),
            Text.rich(
              TextSpan(
                text: 'vaibhav',
                style: TextStyle(
                  fontSize: 19,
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
            tooltip: Theme.of(context).brightness == Brightness.light
                ? 'Switch to dark theme'
                : 'Switch to light theme',
            icon: Icon(
              Theme.of(context).brightness == Brightness.light
                  ? Icons.dark_mode_outlined
                  : Icons.light_mode_outlined,
            ),
            onPressed: () {
              final next = Theme.of(context).brightness == Brightness.light
                  ? ThemeMode.dark
                  : ThemeMode.light;
              ref.read(appSettingsProvider.notifier).setThemeMode(next);
            },
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => ref
                .read(currentBottomTabProvider.notifier)
                .select(BottomTab.settings),
          ),
        ],
      ),
      body: ListView(
        padding: Styles.bodyPadding,
        children: [
          if (activeList.isNotEmpty) ...[
            _SectionHeader(title: 'RESUME IN PROGRESS'),
            const SizedBox(height: 8),
            for (final active in activeList) ...[
              _ResumeBannerCard(
                game: findGameMeta(active.gameId) ?? kAllGames.first,
                moveCount: active.moveCount,
                mode: active.mode,
                difficulty: active.difficulty,
                onResume: () => openGameScreen(
                  context,
                  ref,
                  GameLaunchConfig(gameId: active.gameId, resume: true),
                ),
                onDiscard: () => ref
                    .read(arcadeStoreProvider.notifier)
                    .clearActiveGame(active.gameId),
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 10),
          ],
          _SectionHeader(
            title: 'QUICK PAIRING • CHESS',
            trailing: 'Stockfish 19',
          ),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 3,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.28,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              _QuickPoolTile(
                title: '3+2',
                subtitle: 'Blitz • L4',
                accent: palette.amber,
                onTap: () => openGameScreen(
                  context,
                  ref,
                  const GameLaunchConfig(
                    gameId: 'chess',
                    mode: 'ai',
                    timeControl: '3+2',
                    difficulty: '4',
                  ),
                ),
              ),
              _QuickPoolTile(
                title: '5+0',
                subtitle: 'Blitz • L4',
                accent: palette.amber,
                onTap: () => openGameScreen(
                  context,
                  ref,
                  const GameLaunchConfig(
                    gameId: 'chess',
                    mode: 'ai',
                    timeControl: '5+0',
                    difficulty: '4',
                  ),
                ),
              ),
              _QuickPoolTile(
                title: '10+5',
                subtitle: 'Rapid • L5',
                accent: palette.green,
                onTap: () => openGameScreen(
                  context,
                  ref,
                  const GameLaunchConfig(
                    gameId: 'chess',
                    mode: 'ai',
                    timeControl: '10+5',
                    difficulty: '5',
                  ),
                ),
              ),
              _QuickPoolTile(
                title: 'Unlimited',
                subtitle: 'AI • L4',
                accent: palette.accent,
                onTap: () => openGameScreen(
                  context,
                  ref,
                  const GameLaunchConfig(
                    gameId: 'chess',
                    mode: 'ai',
                    timeControl: 'off',
                    difficulty: '4',
                  ),
                ),
              ),
              _QuickPoolTile(
                title: 'Max AI',
                subtitle: 'Level 8',
                accent: palette.red,
                onTap: () => openGameScreen(
                  context,
                  ref,
                  const GameLaunchConfig(
                    gameId: 'chess',
                    mode: 'ai',
                    timeControl: 'off',
                    difficulty: '8',
                  ),
                ),
              ),
              _QuickPoolTile(
                title: 'OTB',
                subtitle: '10+5 • 2P',
                accent: palette.green,
                onTap: () => openGameScreen(
                  context,
                  ref,
                  const GameLaunchConfig(
                    gameId: 'chess',
                    mode: 'pvp',
                    timeControl: '10+5',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => openGameScreen(
                    context,
                    ref,
                    const GameLaunchConfig(gameId: 'chess', mode: 'ai'),
                  ),
                  icon: const Icon(Icons.memory_rounded, size: 18),
                  label: const Text('vs Computer'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => openGameScreen(
                    context,
                    ref,
                    const GameLaunchConfig(gameId: 'chess', mode: 'pvp'),
                  ),
                  icon: const Icon(Icons.people_outline_rounded, size: 18),
                  label: const Text('Over the Board'),
                ),
              ),
            ],
          ),
          Styles.sectionSpacing,
          _SectionHeader(
            title: 'ALL 8 OFFLINE GAMES',
            trailing: 'Tap to play',
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.06,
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
                onTap: () => openGameScreen(
                  context,
                  ref,
                  GameLaunchConfig(gameId: game.id),
                ),
                onConfigure: () async {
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
          Styles.sectionSpacing,
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  MiniBoardPreview(
                    boardTheme: settings.boardTheme,
                    size: 72,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Board Theme: ${settings.boardTheme.label}',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: palette.textStrong,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '10 board palettes, piece themes & sound packs synced across every game. All engines run 100% offline.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: palette.textMuted,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final theme in VaibhavBoardTheme.values)
                              InkWell(
                                onTap: () => ref
                                    .read(appSettingsProvider.notifier)
                                    .setBoardTheme(theme),
                                borderRadius: BorderRadius.circular(4),
                                child: Container(
                                  width: 26,
                                  height: 26,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(
                                      color: settings.boardTheme == theme
                                          ? palette.accent
                                          : palette.border,
                                      width: settings.boardTheme == theme
                                          ? 2.2
                                          : 1,
                                    ),
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      stops: const [0.5, 0.5],
                                      colors: [theme.light, theme.dark],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              '$kAppName • 100% offline-first • No ads or accounts',
              style: TextStyle(fontSize: 11.5, color: palette.textMuted),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.trailing});

  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      children: [
        Text(
          title,
          style: Styles.sectionTitle.copyWith(color: palette.textMuted),
        ),
        if (trailing != null) ...[
          const Spacer(),
          Text(
            trailing!,
            style: TextStyle(fontSize: 11.5, color: palette.textMuted),
          ),
        ],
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
      borderRadius: BorderRadius.circular(kCardRadius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(kCardRadius),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(kCardRadius),
            border: Border.all(color: palette.border),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                title,
                style: Styles.tabular.copyWith(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: palette.textStrong,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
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
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(kCardRadius),
        child: Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(kCardRadius),
            border: Border.all(
              color: hasActive ? palette.accent : palette.border,
              width: hasActive ? 1.4 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  GameIcon(game: game, size: 36),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Configure ${game.name}',
                    icon: const Icon(Icons.tune_rounded, size: 18),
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
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: palette.textStrong,
                ),
              ),
              const SizedBox(height: 2),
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
                  if (hasActive)
                    Text(
                      'Resume',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: palette.accent,
                      ),
                    )
                  else
                    Text(
                      played == 0 ? game.engineBadge : '$played played',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: palette.textMuted,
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

class _ResumeBannerCard extends StatelessWidget {
  const _ResumeBannerCard({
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
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kCardRadius),
        side: BorderSide(color: palette.accent),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        leading: GameIcon(game: game, size: 38),
        title: Text(
          'Resume ${game.name}',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: palette.textStrong,
          ),
        ),
        subtitle: Text(
          '$modeLabel • $moveCount move${moveCount == 1 ? '' : 's'}',
          style: TextStyle(fontSize: 12, color: palette.textMuted),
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                minimumSize: Size.zero,
              ),
              child: const Text('Resume'),
            ),
          ],
        ),
        onTap: onResume,
      ),
    );
  }
}
