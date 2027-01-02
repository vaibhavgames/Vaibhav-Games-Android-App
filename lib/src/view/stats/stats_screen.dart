import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/constants.dart';
import 'package:vaibhav_games/src/model/arcade_store.dart';
import 'package:vaibhav_games/src/model/game_launch_config.dart';
import 'package:vaibhav_games/src/model/game_meta.dart';
import 'package:vaibhav_games/src/model/glicko2.dart';
import 'package:vaibhav_games/src/service/arcade_repository.dart';
import 'package:vaibhav_games/src/service/share_service.dart';
import 'package:vaibhav_games/src/styles/styles.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';
import 'package:vaibhav_games/src/tab_navigation.dart';
import 'package:vaibhav_games/src/view/play/game_webview_screen.dart';
import 'package:vaibhav_games/src/view/stats/game_stats_screen.dart';
import 'package:vaibhav_games/src/widgets/game_icon.dart';
import 'package:vaibhav_games/src/widgets/haptics.dart';
import 'package:vaibhav_games/src/widgets/list_section.dart';
import 'package:vaibhav_games/src/widgets/rating_badge.dart';
import 'package:vaibhav_games/src/widgets/time_format.dart';
import 'package:vaibhav_games/src/widgets/wdl_bar.dart';

enum _ResultFilter {
  all('All'),
  win('Wins'),
  draw('Draws'),
  loss('Losses');

  const _ResultFilter(this.label);
  final String label;
}

/// Lichess Mobile v2 style Profile / Stats hub with W/D/L overview,
/// inset rating ladder, drill-down GameStatsScreen, and swipeable history.
class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key});

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  String _historyFilter = 'all';
  _ResultFilter _resultFilter = _ResultFilter.all;

  Future<void> _exportBackup() async {
    final store = ref.read(arcadeStoreProvider);
    final dateStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    await ShareService.shareJsonFile(
      filename: 'vaibhav-games-backup-$dateStr.json',
      content: store.toBackupExportJson(),
      subject: 'Vaibhav Games Backup ($dateStr)',
    );
  }

  Future<void> _importBackup() async {
    final raw = await ShareService.pickJsonBackupText();
    if (raw == null || !mounted) return;
    final res = await ref.read(arcadeStoreProvider.notifier).importBackup(raw);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          res.ok
              ? 'Imported backup (${res.totalGames} game${res.totalGames == 1 ? '' : 's'}).'
              : (res.error ?? 'Import failed.'),
        ),
      ),
    );
  }

  Future<void> _confirmResetAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear all game data?'),
        content: const Text(
          'This removes all ratings, match history, saved games, and preferences from this device. Consider exporting a JSON backup first.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: VaibhavColors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(arcadeStoreProvider.notifier).clearAllData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('All local stats and history cleared.')),
        );
      }
    }
  }

  bool _matchesResult(HistoryEntry entry) {
    return switch (_resultFilter) {
      _ResultFilter.all => true,
      _ResultFilter.win =>
        entry.outcomeForUser == 'win' || entry.outcomeForUser == 'p1_win',
      _ResultFilter.loss =>
        entry.outcomeForUser == 'loss' || entry.outcomeForUser == 'p2_win',
      _ResultFilter.draw =>
        entry.outcomeForUser != 'win' &&
            entry.outcomeForUser != 'p1_win' &&
            entry.outcomeForUser != 'loss' &&
            entry.outcomeForUser != 'p2_win',
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final store = ref.watch(arcadeStoreProvider);
    final agg = store.aggregate;
    final scrollController =
        ref.watch(tabScrollControllerProvider(BottomTab.stats));

    final filteredHistory = store.history
        .where((h) => _historyFilter == 'all' || h.gameId == _historyFilter)
        .where(_matchesResult)
        .toList(growable: false);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Stats & History'),
        actions: [
          IconButton(
            tooltip: 'Export JSON backup',
            icon: const Icon(Icons.upload_file_outlined),
            onPressed: _exportBackup,
          ),
          IconButton(
            tooltip: 'Import JSON backup',
            icon: const Icon(Icons.download_outlined),
            onPressed: _importBackup,
          ),
        ],
      ),
      body: ListView(
        controller: scrollController,
        padding: const EdgeInsets.only(top: 6, bottom: 28),
        children: [
          // Overview KPI card with proportional W/D/L bar
          Padding(
            padding: Styles.horizontalBodyPadding,
            child: Material(
              color: palette.surface,
              borderRadius: BorderRadius.circular(kCardRadius),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _KpiItem(
                            label: 'GAMES PLAYED',
                            value: '${agg.gamesPlayed}',
                            color: palette.accent,
                          ),
                        ),
                        Expanded(
                          child: _KpiItem(
                            label: 'AI WIN RATE',
                            value: agg.winRatePercent != null
                                ? '${agg.winRatePercent}%'
                                : '—',
                            color: palette.green,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _KpiItem(
                            label: 'TOTAL MOVES',
                            value: '${agg.totalMoves}',
                            color: palette.amber,
                          ),
                        ),
                        Expanded(
                          child: _KpiItem(
                            label: 'TIME PLAYED',
                            value: formatPlayDuration(agg.totalDurationMs),
                            color: palette.textStrong,
                          ),
                        ),
                      ],
                    ),
                    if (agg.wins + agg.draws + agg.losses > 0) ...[
                      const SizedBox(height: 16),
                      WdlBar(
                        wins: agg.wins,
                        draws: agg.draws,
                        losses: agg.losses,
                        height: 8,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${agg.wins} wins',
                            style: Styles.tabular.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: palette.green,
                            ),
                          ),
                          Text(
                            '${agg.draws} draws',
                            style: Styles.tabular.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: palette.textMuted,
                            ),
                          ),
                          Text(
                            '${agg.losses} losses',
                            style: Styles.tabular.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: palette.red,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Inset Ratings Ladder (tap any game to open GameStatsScreen)
          ListSection(
            header: 'Ratings',
            headerTrailing: Text(
              'Tap for chart',
              style: TextStyle(fontSize: 12, color: palette.textMuted),
            ),
            dividerIndent: 64,
            children: [
              for (final game in kAllGames)
                _RatingLadderRow(
                  game: game,
                  stats: store.statsFor(game.id),
                  onTap: () {
                    AppHaptics.selection(ref);
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => GameStatsScreen(game: game),
                      ),
                    );
                  },
                ),
            ],
          ),
          const SizedBox(height: 22),

          // Match History filters + grouped list
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 12, 6),
            child: Row(
              children: [
                Text(
                  'Match history (${filteredHistory.length})',
                  style: Styles.sectionHeader.copyWith(color: palette.textMuted),
                ),
                const Spacer(),
                if (agg.gamesPlayed > 0 || store.history.isNotEmpty)
                  TextButton(
                    onPressed: _confirmResetAll,
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    child: Text(
                      'Reset all',
                      style: TextStyle(color: palette.red, fontSize: 12.5),
                    ),
                  ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: Styles.horizontalBodyPadding,
            child: Row(
              children: [
                for (final rf in _ResultFilter.values) ...[
                  ChoiceChip(
                    label: Text(rf.label),
                    selected: _resultFilter == rf,
                    onSelected: (_) {
                      AppHaptics.selection(ref);
                      setState(() => _resultFilter = rf);
                    },
                    visualDensity: VisualDensity.compact,
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: Styles.horizontalBodyPadding,
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('All games'),
                  selected: _historyFilter == 'all',
                  onSelected: (_) {
                    AppHaptics.selection(ref);
                    setState(() => _historyFilter = 'all');
                  },
                  visualDensity: VisualDensity.compact,
                ),
                for (final game in kAllGames) ...[
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: Text(game.shortName),
                    selected: _historyFilter == game.id,
                    onSelected: (_) {
                      AppHaptics.selection(ref);
                      setState(() => _historyFilter = game.id);
                    },
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (filteredHistory.isEmpty)
            Padding(
              padding: Styles.horizontalBodyPadding,
              child: Material(
                color: palette.surface,
                borderRadius: BorderRadius.circular(kCardRadius),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Icon(
                        Icons.history_rounded,
                        size: 36,
                        color: palette.textMuted,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        store.history.isEmpty
                            ? 'No finished games recorded yet'
                            : 'No games match these filters',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: palette.textStrong,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        store.history.isEmpty
                            ? 'Play any game to build your history and rating chart.'
                            : 'Try switching the game or result filter.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: palette.textMuted,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            ListSection(
              dividerIndent: 62,
              children: [
                for (final entry in filteredHistory.take(60))
                  Dismissible(
                    key: ValueKey('${entry.gameId}_${entry.id}'),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 20),
                      color: palette.red,
                      child: const Icon(
                        Icons.delete_outline_rounded,
                        color: Colors.white,
                      ),
                    ),
                    onDismissed: (_) {
                      AppHaptics.light(ref);
                      ref
                          .read(arcadeStoreProvider.notifier)
                          .deleteHistoryEntry(entry.gameId, entry.id);
                    },
                    child: _HistoryRow(
                      entry: entry,
                      game: findGameMeta(entry.gameId) ?? kAllGames.first,
                      onReplay: () {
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
                      onDelete: () {
                        AppHaptics.light(ref);
                        ref
                            .read(arcadeStoreProvider.notifier)
                            .deleteHistoryEntry(entry.gameId, entry.id);
                      },
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _KpiItem extends StatelessWidget {
  const _KpiItem({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            color: palette.textMuted,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: Styles.kpiValue.copyWith(color: color),
        ),
      ],
    );
  }
}

class _RatingLadderRow extends StatelessWidget {
  const _RatingLadderRow({
    required this.game,
    required this.stats,
    required this.onTap,
  });

  final GameMeta game;
  final GameStats stats;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final sub = stats.gamesPlayed > 0
        ? '${stats.gamesPlayed} games • ${stats.wins}W / ${stats.draws}D / ${stats.losses}L • Peak ${stats.rating.peakRating.round()}'
        : '${game.engineName} • No games yet';

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      leading: GameIcon(game: game, size: 38),
      title: Text(
        game.name,
        style: TextStyle(
          fontSize: 15.5,
          fontWeight: FontWeight.w700,
          color: palette.textStrong,
        ),
      ),
      subtitle: Text(
        sub,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Styles.tabular.copyWith(
          fontSize: 12,
          color: palette.textMuted,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RatingBadge(
            rating: stats.rating.rating,
            rd: stats.rating.rd,
            delta: stats.rating.lastDelta,
            compact: true,
          ),
          const SizedBox(width: 4),
          Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: palette.textMuted,
          ),
        ],
      ),
      onTap: onTap,
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.entry,
    required this.game,
    required this.onReplay,
    required this.onDelete,
  });

  final HistoryEntry entry;
  final GameMeta game;
  final VoidCallback onReplay;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final (badgeText, badgeColor) = switch (entry.outcomeForUser) {
      'win' || 'p1_win' => ('W', palette.green),
      'loss' || 'p2_win' => ('L', palette.red),
      _ => ('D', palette.amber),
    };
    final relTime = formatRelativeTime(entry.endedAt);
    final modeText = entry.mode == 'pvp'
        ? 'OTB'
        : 'AI L${entry.difficulty ?? "4"}';

    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(12, 2, 6, 2),
      leading: GameIcon(game: game, size: 36),
      title: Row(
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              badgeText,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: badgeColor,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${game.name} • $modeText',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: palette.textStrong,
              ),
            ),
          ),
          if (entry.ratingDelta != null)
            Text(
              Glicko2Helper.formatDelta(entry.ratingDelta),
              style: Styles.tabular.copyWith(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: entry.ratingDelta! >= 0 ? palette.green : palette.red,
              ),
            ),
        ],
      ),
      subtitle: Text(
        '${entry.resultLabel} • ${entry.moveCount} moves${relTime.isNotEmpty ? ' • $relTime' : ''}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 12, color: palette.textMuted),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Replay on board',
            icon: Icon(Icons.replay_rounded, color: palette.accent, size: 20),
            visualDensity: VisualDensity.compact,
            onPressed: onReplay,
          ),
          IconButton(
            tooltip: 'Delete entry',
            icon: Icon(
              Icons.delete_outline_rounded,
              color: palette.textMuted,
              size: 19,
            ),
            visualDensity: VisualDensity.compact,
            onPressed: onDelete,
          ),
        ],
      ),
      onTap: onReplay,
    );
  }
}
