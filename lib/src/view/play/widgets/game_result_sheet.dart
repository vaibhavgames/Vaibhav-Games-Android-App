import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/model/glicko2.dart';
import 'package:vaibhav_games/src/styles/styles.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';

/// Sleek Lichess Mobile v2-inspired game-over sheet with rating delta & actions.
Future<void> showGameResultSheet(
  BuildContext context, {
  required String title,
  required String subtitle,
  required String outcome, // 'win' | 'loss' | 'draw' | 'p1_win' | 'p2_win'
  Map<String, dynamic>? ratingChange,
  int moveCount = 0,
  String? extraSummary,
  required VoidCallback onRematch,
  required VoidCallback onReview,
  VoidCallback? onExport,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      final palette = ctx.palette;
      final accent = switch (outcome) {
        'win' || 'p1_win' => palette.green,
        'loss' || 'p2_win' => palette.red,
        _ => palette.accent,
      };
      final icon = switch (outcome) {
        'win' || 'p1_win' => Icons.emoji_events_rounded,
        'loss' || 'p2_win' => Icons.sentiment_dissatisfied_rounded,
        _ => Icons.handshake_rounded,
      };

      final delta = (ratingChange?['playerDelta'] as num?)?.round();
      final after = (ratingChange?['playerAfter'] as num?)?.round();
      final before = (ratingChange?['playerBefore'] as num?)?.round();

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(icon, color: accent, size: 28),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: palette.textStrong,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: palette.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (after != null && before != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: palette.surfaceDeep,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Rating update',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: palette.textMuted,
                        ),
                      ),
                      Row(
                        children: [
                          Text(
                            '$before → $after',
                            style: Styles.tabular.copyWith(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: palette.textStrong,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            Glicko2Helper.formatDelta(delta),
                            style: Styles.tabular.copyWith(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: (delta ?? 0) >= 0
                                  ? palette.green
                                  : palette.red,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              if (moveCount > 0 || extraSummary != null) ...[
                const SizedBox(height: 10),
                Text(
                  [
                    if (moveCount > 0) '$moveCount moves',
                    ?extraSummary,
                  ].join(' • '),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: palette.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  onRematch();
                },
                icon: const Icon(Icons.replay_rounded),
                label: const Text('New Game'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        onReview();
                      },
                      icon: const Icon(Icons.history_rounded, size: 18),
                      label: const Text('Review'),
                    ),
                  ),
                  if (onExport != null) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          onExport();
                        },
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        label: const Text('Export'),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}
