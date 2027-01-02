import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/constants.dart';
import 'package:vaibhav_games/src/model/game_launch_config.dart';
import 'package:vaibhav_games/src/model/game_meta.dart';
import 'package:vaibhav_games/src/model/glicko2.dart';
import 'package:vaibhav_games/src/service/arcade_repository.dart';
import 'package:vaibhav_games/src/styles/styles.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';
import 'package:vaibhav_games/src/view/play/game_webview_screen.dart';
import 'package:vaibhav_games/src/widgets/game_icon.dart';
import 'package:vaibhav_games/src/widgets/haptics.dart';
import 'package:vaibhav_games/src/widgets/list_section.dart';
import 'package:vaibhav_games/src/widgets/rating_sparkline.dart';
import 'package:vaibhav_games/src/widgets/time_format.dart';
import 'package:vaibhav_games/src/widgets/wdl_bar.dart';

/// Dedicated per-game rating & performance screen modeled after Lichess's
/// `PerfStatsScreen`, with interactive chart and one-tap engine challenges.
class GameStatsScreen extends ConsumerWidget {
  const GameStatsScreen({super.key, required this.game});

  final GameMeta game;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final store = ref.watch(arcadeStoreProvider);
    final stats = store.statsFor(game.id);
    final gameHistory = store.history
        .where((h) => h.gameId == game.id)
        .take(20)
        .toList(growable: false);
    final deltaText = Glicko2Helper.formatDelta(stats.rating.lastDelta);
    final deltaColor = (stats.rating.lastDelta ?? 0) >= 0
        ? palette.green
        : palette.red;
    final avgMoves = stats.gamesPlayed > 0
        ? (stats.totalMoves / stats.gamesPlayed).toStringAsFixed(1)
        : '—';

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            GameIcon(game: game, size: 28),
            const SizedBox(width: 10),
            Text('${game.name} Stats'),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: TextButton.icon(
              onPressed: () {
                AppHaptics.light(ref);
                openGameScreen(
                  context,
                  ref,
                  GameLaunchConfig(gameId: game.id),
                );
              },
              icon: const Icon(Icons.play_arrow_rounded, size: 18),
              label: const Text('Play'),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(top: 6, bottom: 28),
        children: [
          // Rating hero + interactive sparkline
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
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          stats.rating.formatted,
                          style: Styles.tabular.copyWith(
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.8,
                            color: palette.textStrong,
                          ),
                        ),
                        if (deltaText.isNotEmpty) ...[
                          const SizedBox(width: 10),
                          Text(
                            deltaText,
                            style: Styles.tabular.copyWith(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: deltaColor,
                            ),
                          ),
                        ],
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: palette.surfaceDeep,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'RD ${stats.rating.rd.round()}${stats.rating.isProvisional ? ' • Provisional' : ''}',
                            style: Styles.tabular.copyWith(
                              fontSize: 11.5,
                              color: palette.textMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    RatingSparkline(points: stats.ratingHistory, height: 138),
                    if (stats.gamesPlayed > 0) ...[
                      const SizedBox(height: 14),
                      WdlBar(
                        wins: stats.wins,
                        draws: stats.draws,
                        losses: stats.losses,
                        height: 8,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${stats.wins} Wins',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: palette.green,
                            ),
                          ),
                          Text(
                            '${stats.draws} Draws',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: palette.textMuted,
                            ),
                          ),
                          Text(
                            '${stats.losses} Losses',
                            style: TextStyle(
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

          ListSection(
            header: 'Performance',
            children: [
              _StatRow(
                label: 'Games played',
                value: '${stats.gamesPlayed}',
              ),
              _StatRow(
                label: 'Win rate',
                value: stats.winRatePercent != null
                    ? '${stats.winRatePercent}%'
                    : '—',
                valueColor: palette.green,
              ),
              _StatRow(
                label: 'Peak rating',
                value: '${stats.rating.peakRating.round()}',
                valueColor: palette.accent,
              ),
              _StatRow(
                label: 'Current / best streak',
                value: '${stats.currentStreak} / ${stats.bestStreak}',
              ),
              _StatRow(
                label: 'Average moves per game',
                value: avgMoves,
              ),
              _StatRow(
                label: 'Total time played',
                value: formatPlayDuration(stats.totalDurationMs),
              ),
            ],
          ),
          const SizedBox(height: 20),

          ListSection(
            header: '${game.engineName} ladder (Levels 1–8)',
            children: [
              for (final level in kDifficultyLevels)
                ListTile(
                  dense: true,
                  contentPadding: const EdgeInsets.fromLTRB(16, 2, 10, 2),
                  title: Text(
                    'Level $level • ${kDifficultyLabels[level] ?? 'AI'}',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: palette.textStrong,
                    ),
                  ),
                  subtitle: Text(
                    'Rating ${Glicko2Helper.formatRating(stats.engineRatings[level]?.rating ?? Glicko2Helper.initialEngineRating(game.id, level).toDouble(), stats.engineRatings[level]?.rd ?? kDefaultEngineRd)}',
                    style: Styles.tabular.copyWith(
                      fontSize: 12.5,
                      color: palette.textMuted,
                    ),
                  ),
                  trailing: OutlinedButton(
                    onPressed: () {
                      AppHaptics.light(ref);
                      openGameScreen(
                        context,
                        ref,
                        GameLaunchConfig(
                          gameId: game.id,
                          mode: 'ai',
                          difficulty: level,
                        ),
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      minimumSize: Size.zero,
                      textStyle: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: const Text('Play'),
                  ),
                ),
            ],
          ),

          if (gameHistory.isNotEmpty) ...[
            const SizedBox(height: 20),
            ListSection(
              header: 'Recent ${game.shortName} games',
              children: [
                for (final entry in gameHistory)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 2,
                    ),
                    leading: _OutcomeDot(outcome: entry.outcomeForUser),
                    title: Text(
                      '${entry.mode == 'pvp' ? 'Over the Board' : 'vs AI L${entry.difficulty ?? "4"}'} • ${entry.resultLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: palette.textStrong,
                      ),
                    ),
                    subtitle: Text(
                      '${entry.moveCount} moves${entry.endedAt > 0 ? ' • ${DateFormat('MMM d, HH:mm').format(DateTime.fromMillisecondsSinceEpoch(entry.endedAt))}' : ''}',
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textMuted,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (entry.ratingDelta != null)
                          Text(
                            Glicko2Helper.formatDelta(entry.ratingDelta),
                            style: Styles.tabular.copyWith(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: entry.ratingDelta! >= 0
                                  ? palette.green
                                  : palette.red,
                            ),
                          ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.replay_rounded,
                          size: 18,
                          color: palette.accent,
                        ),
                      ],
                    ),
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
          ],
        ],
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 14.5, color: palette.text),
          ),
          const Spacer(),
          Text(
            value,
            style: Styles.tabular.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: valueColor ?? palette.textStrong,
            ),
          ),
        ],
      ),
    );
  }
}

class _OutcomeDot extends StatelessWidget {
  const _OutcomeDot({required this.outcome});

  final String outcome;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final (label, color) = switch (outcome) {
      'win' || 'p1_win' => ('W', palette.green),
      'loss' || 'p2_win' => ('L', palette.red),
      _ => ('D', palette.amber),
    };
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}
