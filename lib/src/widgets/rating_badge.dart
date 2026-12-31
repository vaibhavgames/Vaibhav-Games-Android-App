import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/model/glicko2.dart';
import 'package:vaibhav_games/src/styles/styles.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';

/// Compact tabular Glicko-2 rating chip with optional delta indicator.
class RatingBadge extends StatelessWidget {
  const RatingBadge({
    super.key,
    required this.rating,
    required this.rd,
    this.delta,
    this.compact = false,
  });

  final double rating;
  final double rd;
  final int? delta;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Glicko2Helper.formatRating(rating, rd);
    final deltaText = Glicko2Helper.formatDelta(delta);

    final Color? deltaColor = delta == null || delta == 0
        ? null
        : (delta! > 0 ? palette.green : palette.red);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 8,
        vertical: compact ? 2 : 4,
      ),
      decoration: BoxDecoration(
        color: palette.surfaceDeep,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: palette.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            style: Styles.tabular.copyWith(
              fontSize: compact ? 11.5 : 13,
              fontWeight: FontWeight.w700,
              color: palette.textStrong,
            ),
          ),
          if (deltaText.isNotEmpty) ...[
            const SizedBox(width: 4),
            Text(
              deltaText,
              style: Styles.tabular.copyWith(
                fontSize: compact ? 10.5 : 11.5,
                fontWeight: FontWeight.w700,
                color: deltaColor ?? palette.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
