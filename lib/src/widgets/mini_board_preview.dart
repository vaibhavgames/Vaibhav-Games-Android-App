import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';

/// Crisp 8×8 board preview showing the selected Lichess board theme.
class MiniBoardPreview extends StatelessWidget {
  const MiniBoardPreview({
    super.key,
    required this.boardTheme,
    this.size = 96,
    this.showHighlight = true,
  });

  final VaibhavBoardTheme boardTheme;
  final double size;
  final bool showHighlight;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: palette.border, width: 1.2),
      ),
      clipBehavior: Clip.antiAlias,
      child: CustomPaint(
        painter: _MiniBoardPainter(
          boardTheme: boardTheme,
          showHighlight: showHighlight,
        ),
      ),
    );
  }
}

class _MiniBoardPainter extends CustomPainter {
  const _MiniBoardPainter({
    required this.boardTheme,
    required this.showHighlight,
  });

  final VaibhavBoardTheme boardTheme;
  final bool showHighlight;

  @override
  void paint(Canvas canvas, Size size) {
    final sq = size.width / 8;
    final lightPaint = Paint()..color = boardTheme.light;
    final darkPaint = Paint()..color = boardTheme.dark;
    final hiPaint = Paint()..color = boardTheme.lastMove;

    for (var r = 0; r < 8; r++) {
      for (var c = 0; c < 8; c++) {
        final rect = Rect.fromLTWH(c * sq, r * sq, sq + 0.3, sq + 0.3);
        canvas.drawRect(rect, (r + c).isOdd ? darkPaint : lightPaint);
        if (showHighlight && ((r == 6 && c == 4) || (r == 4 && c == 4))) {
          canvas.drawRect(rect, hiPaint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MiniBoardPainter oldDelegate) {
    return oldDelegate.boardTheme != boardTheme ||
        oldDelegate.showHighlight != showHighlight;
  }
}
