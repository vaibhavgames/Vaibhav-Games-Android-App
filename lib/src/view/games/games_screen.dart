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
import 'package:vaibhav_games/src/widgets/haptics.dart';
import 'package:vaibhav_games/src/widgets/quick_launch_sheet.dart';
import 'package:vaibhav_games/src/widgets/rating_badge.dart';
import 'package:vaibhav_games/src/widgets/wdl_bar.dart';

enum _GameFilter {
  all('All'),
  active('In progress'),
  wasm('WASM'),
  clocked('Clocked'),
  js('Fast JS');

  const _GameFilter(this.label);
  final String label;
}

/// Searchable, filterable catalog of all 8 offline strategy games with List/Grid view.
class GamesScreen extends ConsumerStatefulWidget {
  const GamesScreen({super.key});

  @override
  ConsumerState<GamesScreen> createState() => _GamesScreenState();
}

class _GamesScreenState extends ConsumerState<GamesScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  _GameFilter _filter = _GameFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<GameMeta> _filterGames(Set<String> activeIds) {
    final q = _query.trim().toLowerCase();
    return kAllGames.where((game) {
      final matchesFilter = switch (_filter) {
        _GameFilter.all => true,
        _GameFilter.active => activeIds.contains(game.id),
        _GameFilter.wasm => game.engineBadge.toUpperCase() == 'WASM',
        _GameFilter.clocked => game.hasClock,
        _GameFilter.js => game.engineBadge.toUpperCase() == 'JS',
      };
      if (!matchesFilter) return false;
      if (q.isEmpty) return true;
      return game.name.toLowerCase().contains(q) ||
          game.engineName.toLowerCase().contains(q) ||
          game.description.toLowerCase().contains(q) ||
          game.tags.any((t) => t.toLowerCase().contains(q));
    }).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final store = ref.watch(arcadeStoreProvider);
    final settings = ref.watch(appSettingsProvider);
    final scrollController =
        ref.watch(tabScrollControllerProvider(BottomTab.games));
    final games = _filterGames(store.activeGames.keys.toSet());
    final gridView = settings.gamesGridView;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Games'),
        actions: [
          IconButton(
            tooltip: gridView ? 'Switch to list view' : 'Switch to grid view',
            icon: Icon(
              gridView ? Icons.view_agenda_outlined : Icons.grid_view_outlined,
            ),
            onPressed: () {
              AppHaptics.selection(ref);
              ref
                  .read(appSettingsProvider.notifier)
                  .setGamesGridView(!gridView);
            },
          ),
        ],
      ),
      body: CustomScrollView(
        controller: scrollController,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            sliver: SliverToBoxAdapter(
              child: TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => _query = v),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Search games or engines...',
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: palette.textMuted,
                    size: 20,
                  ),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
              child: Row(
                children: [
                  for (final f in _GameFilter.values) ...[
                    ChoiceChip(
                      label: Text(
                        f == _GameFilter.active && store.activeGames.isNotEmpty
                            ? '${f.label} (${store.activeGames.length})'
                            : f.label,
                      ),
                      selected: _filter == f,
                      onSelected: (_) {
                        AppHaptics.selection(ref);
                        setState(() => _filter = f);
                      },
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
          ),
          if (games.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.search_off_rounded,
                        size: 40,
                        color: palette.textMuted,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _filter == _GameFilter.active
                            ? 'No games currently in progress'
                            : 'No matching games found',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: palette.textStrong,
                        ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() {
                            _query = '';
                            _filter = _GameFilter.all;
                          });
                        },
                        child: const Text('Show all games'),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else if (gridView)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: MediaQuery.sizeOf(context).width >= 600 ? 3 : 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.92,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final game = games[index];
                    final stats = store.statsFor(game.id);
                    final hasActive = store.activeGames.containsKey(game.id);
                    return _CatalogGridTile(
                      game: game,
                      rating: stats.rating.rating,
                      rd: stats.rating.rd,
                      delta: stats.rating.lastDelta,
                      wins: stats.wins,
                      draws: stats.draws,
                      losses: stats.losses,
                      hasActive: hasActive,
                      onPlay: () {
                        AppHaptics.light(ref);
                        openGameScreen(
                          context,
                          ref,
                          GameLaunchConfig(
                            gameId: game.id,
                            resume: hasActive,
                          ),
                        );
                      },
                      onSetup: () async {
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
                    );
                  },
                  childCount: games.length,
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              sliver: SliverList.separated(
                itemCount: games.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final game = games[index];
                  final stats = store.statsFor(game.id);
                  final hasActive = store.activeGames.containsKey(game.id);

                  return _CatalogListCard(
                    game: game,
                    stats: stats,
                    hasActive: hasActive,
                    onPlay: () {
                      AppHaptics.light(ref);
                      openGameScreen(
                        context,
                        ref,
                        GameLaunchConfig(
                          gameId: game.id,
                          resume: hasActive,
                        ),
                      );
                    },
                    onSetup: () async {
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
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _CatalogListCard extends StatelessWidget {
  const _CatalogListCard({
    required this.game,
    required this.stats,
    required this.hasActive,
    required this.onPlay,
    required this.onSetup,
  });

  final GameMeta game;
  final dynamic stats;
  final bool hasActive;
  final VoidCallback onPlay;
  final VoidCallback onSetup;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final gamesPlayed = stats.gamesPlayed as int;
    final wins = stats.wins as int;
    final draws = stats.draws as int;
    final losses = stats.losses as int;

    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(kCardRadius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onSetup,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GameIcon(game: game, size: 46),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                game.name,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: palette.textStrong,
                                  letterSpacing: -0.2,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: palette.accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                game.engineBadge,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: palette.accent,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          game.engineName,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: palette.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  RatingBadge(
                    rating: stats.rating.rating as double,
                    rd: stats.rating.rd as double,
                    delta: stats.rating.lastDelta as int?,
                    compact: true,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                game.description,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.38,
                  color: palette.text,
                ),
              ),
              if (gamesPlayed > 0) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: WdlBar(wins: wins, draws: draws, losses: losses),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '${wins}W / ${draws}D / ${losses}L',
                      style: Styles.tabular.copyWith(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: palette.textMuted,
                      ),
                    ),
                  ],
                ),
              ] else ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final tag in game.tags)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: palette.surfaceDeep,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          tag,
                          style: TextStyle(
                            fontSize: 11,
                            color: palette.textMuted,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: onPlay,
                      icon: const Icon(Icons.play_arrow_rounded, size: 19),
                      label: Text(
                        hasActive ? 'Resume Game' : 'Play ${game.shortName}',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: onSetup,
                    icon: const Icon(Icons.tune_rounded, size: 17),
                    label: const Text('Setup'),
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

class _CatalogGridTile extends StatelessWidget {
  const _CatalogGridTile({
    required this.game,
    required this.rating,
    required this.rd,
    required this.delta,
    required this.wins,
    required this.draws,
    required this.losses,
    required this.hasActive,
    required this.onPlay,
    required this.onSetup,
  });

  final GameMeta game;
  final double rating;
  final double rd;
  final int? delta;
  final int wins;
  final int draws;
  final int losses;
  final bool hasActive;
  final VoidCallback onPlay;
  final VoidCallback onSetup;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final played = wins + draws + losses;

    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(kCardRadius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPlay,
        onLongPress: onSetup,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  GameIcon(game: game, size: 42),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Setup ${game.name}',
                    icon: Icon(
                      Icons.tune_rounded,
                      size: 18,
                      color: palette.textMuted,
                    ),
                    visualDensity: VisualDensity.compact,
                    onPressed: onSetup,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                game.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: palette.textStrong,
                ),
              ),
              Text(
                game.engineName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: palette.textMuted),
              ),
              const Spacer(),
              if (played > 0) ...[
                WdlBar(wins: wins, draws: draws, losses: losses, height: 5),
                const SizedBox(height: 8),
              ],
              Row(
                children: [
                  RatingBadge(
                    rating: rating,
                    rd: rd,
                    delta: delta,
                    compact: true,
                  ),
                  const Spacer(),
                  if (hasActive)
                    Text(
                      'Resume',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: palette.accent,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: onPlay,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    minimumSize: Size.zero,
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: Text(hasActive ? 'Resume' : 'Play'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
