import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/model/game_meta.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';

/// Displays the game's crisp vector icon inside a soft Lichess v2 badge.
class GameIcon extends StatelessWidget {
  const GameIcon({
    super.key,
    required this.game,
    this.size = 38,
    this.framed = true,
  });

  final GameMeta game;
  final double size;
  final bool framed;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final svg = SvgPicture.string(
      game.svgIcon,
      width: framed ? size * 0.66 : size,
      height: framed ? size * 0.66 : size,
    );

    if (!framed) return svg;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(size * 0.24),
      ),
      alignment: Alignment.center,
      child: svg,
    );
  }
}
