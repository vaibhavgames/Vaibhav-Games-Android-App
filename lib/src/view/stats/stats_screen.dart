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
import 'package:vaibhav_games/src/view/play/game_webview_screen.dart';
import 'package:vaibhav_games/src/widgets/game_icon.dart';
import 'package:vaibhav_games/src/widgets/rating_badge.dart';
import 'package:vaibhav_games/src/widgets/rating_sparkline.dart';

/// Complete Arcade Stats Hub: KPIs, Glicko-2 rating sparklines, engine ratings
/// ladder, filterable game history with replay/delete, and JSON backup import/export.
class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key});

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  String _historyFilter = 'all';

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

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final store = ref.watch(arcadeStoreProvider);
    final agg = store.aggregate;
    final filteredHistory = _historyFilter == 'all'
        ? store.history
        : store.history
            .where((h) => h.gameId == _historyFilter)
            .toList(growable: false);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Stats & History'),
        actions: [
          IconButton(
            tooltip: 'Export JSON backup',
            icon: const Icon(Icons.upload_file_rounded),
            onPressed: _exportBackup,
          ),
          IconButton(
            tooltip: 'Import JSON backup',
            icon: const Icon(Icons.download_rounded),
            onPressed: _importBackup,
          ),
        ],
      ),
      body: ListView(
        padding: Styles.bodyPadding,
        children: [
          GridView.count(
            crossAxisCount: 2,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 2.15,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              _KpiCard(
                label: 'GAMES PLAYED',
                value: '${agg.gamesPlayed}',
                accent: palette.accent,
              ),
              _KpiCard(
                label: 'AI WIN RATE',
                value: agg.winRatePercent != null
                    ? '${agg.winRatePercent}%'
                    : '—',
                accent: palette.green,
              ),
              _KpiCard(
                label: 'TOTAL MOVES',
                value: '${agg.totalMoves}',
                accent: palette.amber,
              ),
              _KpiCard(
                label: 'TIME PLAYED',
                value: _formatDuration(agg.totalDurationMs),
                accent: palette.textStrong,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _exportBackup,
                  icon: const Icon(Icons.share_rounded, size: 17),
                  label: const Text('Export Backup'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _importBackup,
                  icon: const Icon(Icons.file_open_outlined, size: 17),
                  label: const Text('Import Backup'),
                ),
              ),
            ],
          ),
          Styles.sectionSpacing,
          Text(
            'RATINGS & PROGRESS',
            style: Styles.sectionTitle.copyWith(color: palette.textMuted),
          ),
          const SizedBox(height: 8),
          for (final game in kAllGames) ...[
            _GameRatingCard(game: game, stats: store.statsFor(game.id)),
            const SizedBox(height: 8),
          ],
          Styles.sectionSpacing,
          Row(
            children: [
              Text(
                'MATCH HISTORY (${filteredHistory.length})',
                style: Styles.sectionTitle.copyWith(color: palette.textMuted),
              ),
              const Spacer(),
              if (agg.gamesPlayed > 0 || store.history.isNotEmpty)
                TextButton(
                  onPressed: _confirmResetAll,
                  child: Text(
                    'Reset All',
                    style: TextStyle(color: palette.red, fontSize: 12.5),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _FilterChip(
                  label: 'All',
                  selected: _historyFilter == 'all',
                  onTap: () => setState(() => _historyFilter = 'all'),
                ),
                for (final game in kAllGames) ...[
                  const SizedBox(width: 6),
                  _FilterChip(
                    label: game.shortName,
                    selected: _historyFilter == game.id,
                    onTap: () => setState(() => _historyFilter = game.id),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (filteredHistory.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    'No finished games recorded yet. Play any game to build your history and rating chart!',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: palette.textMuted, fontSize: 13),
                  ),
                ),
              ),
            )
          else
            for (final entry in filteredHistory.take(50)) ...[
              _HistoryCard(
                entry: entry,
                game: findGameMeta(entry.gameId) ?? kAllGames.first,
                onReplay: () => openGameScreen(
                  context,
                  ref,
                  GameLaunchConfig(gameId: entry.gameId, replayId: entry.id),
                ),
                onDelete: () => ref
                    .read(arcadeStoreProvider.notifier)
                    .deleteHistoryEntry(entry.gameId, entry.id),
              ),
              const SizedBox(height: 8),
            ],
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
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
              style: Styles.tabular.copyWith(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                color: accent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GameRatingCard extends StatelessWidget {
  const _GameRatingCard({required this.game, required this.stats});

  final GameMeta game;
  final GameStats stats;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        leading: GameIcon(game: game, size: 36),
        title: Text(
          game.name,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: palette.textStrong,
          ),
        ),
        subtitle: Text(
          '${stats.gamesPlayed} played • ${stats.wins}W / ${stats.draws}D / ${stats.losses}L • Peak ${stats.rating.peakRating.round()}',
          style: Styles.tabular.copyWith(
            fontSize: 11.5,
            color: palette.textMuted,
          ),
        ),
        trailing: RatingBadge(
          rating: stats.rating.rating,
          rd: stats.rating.rd,
          delta: stats.rating.lastDelta,
        ),
        children: [
          RatingSparkline(points: stats.ratingHistory),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'ENGINE RATINGS (LEVELS 1–8)',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: palette.textMuted,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final level in kDifficultyLevels)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surfaceDeep,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: palette.borderSubtle),
                  ),
                  child: Text(
                    'L$level: ${Glicko2Helper.formatRating(stats.engineRatings[level]?.rating ?? Glicko2Helper.initialEngineRating(game.id, level).toDouble(), stats.engineRatings[level]?.rd ?? kDefaultEngineRd)}',
                    style: Styles.tabular.copyWith(
                      fontSize: 11.5,
                      color: palette.textStrong,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({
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
      'win' || 'p1_win' => ('WIN', palette.green),
      'loss' || 'p2_win' => ('LOSS', palette.red),
      _ => ('DRAW', palette.amber),
    };
    final dateText = entry.endedAt > 0
        ? DateFormat('MMM d, HH:mm')
            .format(DateTime.fromMillisecondsSinceEpoch(entry.endedAt))
        : '';
    final modeText = entry.mode == 'pvp'
        ? 'OTB'
        : 'AI L${entry.difficulty ?? "4"}';

    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: GameIcon(game: game, size: 36),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text(
                badgeText,
                style: TextStyle(
                  fontSize: 10,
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
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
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
          '${entry.resultLabel} • ${entry.moveCount} moves${dateText.isNotEmpty ? ' • $dateText' : ''}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11.5, color: palette.textMuted),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Replay on board',
              icon: Icon(Icons.replay_rounded, color: palette.accent, size: 20),
              onPressed: onReplay,
            ),
            IconButton(
              tooltip: 'Delete entry',
              icon: Icon(
                Icons.delete_outline_rounded,
                color: palette.textMuted,
                size: 19,
              ),
              onPressed: onDelete,
            ),
          ],
        ),
        onTap: onReplay,
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        color: selected ? palette.accent : palette.text,
      ),
      selectedColor: palette.accent.withValues(alpha: 0.16),
      backgroundColor: palette.surface,
      side: BorderSide(color: selected ? palette.accent : palette.border),
      visualDensity: VisualDensity.compact,
    );
  }
}

String _formatDuration(int ms) {
  if (ms <= 0) return '0m';
  final totalMinutes = (ms / 60000).floor();
  if (totalMinutes < 1) return '<1m';
  final hours = totalMinutes ~/ 60;
  final mins = totalMinutes % 60;
  if (hours == 0) return '${mins}m';
  return '${hours}h ${mins}m';
}
