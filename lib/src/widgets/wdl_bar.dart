import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';

/// Proportional Win / Draw / Loss horizontal stacked bar inspired by Lichess profiles.
class WdlBar extends StatelessWidget {
  const WdlBar({
    super.key,
    required this.wins,
    required this.draws,
    required this.losses,
    this.height = 6,
    this.borderRadius = 4,
  });

  final int wins;
  final int draws;
  final int losses;
  final double height;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final total = wins + draws + losses;
    if (total <= 0) {
      return Container(
        height: height,
        decoration: BoxDecoration(
          color: palette.surfaceDeep,
          borderRadius: BorderRadius.circular(borderRadius),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            if (wins > 0)
              Expanded(
                flex: wins,
                child: ColoredBox(color: palette.green),
              ),
            if (draws > 0)
              Expanded(
                flex: draws,
                child: ColoredBox(color: palette.textMuted.withValues(alpha: 0.65)),
              ),
            if (losses > 0)
              Expanded(
                flex: losses,
                child: ColoredBox(color: palette.red),
              ),
          ],
        ),
      ),
    );
  }
}
