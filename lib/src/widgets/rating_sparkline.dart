import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/model/arcade_store.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';

/// Clean Glicko-2 rating history sparkline inspired by Lichess rating graphs.
class RatingSparkline extends StatelessWidget {
  const RatingSparkline({
    super.key,
    required this.points,
    this.height = 72,
  });

  final List<RatingPoint> points;
  final double height;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    if (points.length < 2) {
      return Container(
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: palette.surfaceDeep,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: palette.borderSubtle),
        ),
        child: Text(
          points.isEmpty
              ? 'Play a rated AI game to chart your rating.'
              : 'Play one more rated AI game to show trend.',
          style: TextStyle(fontSize: 12, color: palette.textMuted),
        ),
      );
    }

    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: palette.surfaceDeep,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: palette.borderSubtle),
      ),
      child: CustomPaint(
        size: Size.infinite,
        painter: _SparklinePainter(
          points: points,
          lineColor: palette.accent,
          gridColor: palette.borderSubtle,
          dotColor: palette.textStrong,
        ),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  const _SparklinePainter({
    required this.points,
    required this.lineColor,
    required this.gridColor,
    required this.dotColor,
  });

  final List<RatingPoint> points;
  final Color lineColor;
  final Color gridColor;
  final Color dotColor;

  @override
  void paint(Canvas canvas, Size size) {
    var minVal = points.first.rating;
    var maxVal = points.first.rating;
    for (final pt in points) {
      minVal = math.min(minVal, pt.rating);
      maxVal = math.max(maxVal, pt.rating);
    }
    final range = math.max(40.0, maxVal - minVal);
    final paddedMin = minVal - range * 0.1;
    final paddedMax = maxVal + range * 0.1;
    final span = paddedMax - paddedMin;

    // Subtle mid grid line
    final midY = size.height / 2;
    canvas.drawLine(
      Offset(0, midY),
      Offset(size.width, midY),
      Paint()
        ..color = gridColor
        ..strokeWidth = 1,
    );

    final linePath = Path();
    final areaPath = Path();
    Offset? lastOffset;

    for (var i = 0; i < points.length; i++) {
      final x = (i / (points.length - 1)) * size.width;
      final normalized = (points[i].rating - paddedMin) / span;
      final y = size.height - (normalized * size.height);
      final pt = Offset(x, y);
      if (i == 0) {
        linePath.moveTo(x, y);
        areaPath.moveTo(x, size.height);
        areaPath.lineTo(x, y);
      } else {
        linePath.lineTo(x, y);
        areaPath.lineTo(x, y);
      }
      lastOffset = pt;
    }

    areaPath
      ..lineTo(size.width, size.height)
      ..close();

    canvas.drawPath(
      areaPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            lineColor.withValues(alpha: 0.28),
            lineColor.withValues(alpha: 0.02),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    canvas.drawPath(
      linePath,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    if (lastOffset != null) {
      canvas.drawCircle(lastOffset, 4.0, Paint()..color = lineColor);
      canvas.drawCircle(lastOffset, 2.0, Paint()..color = dotColor);
    }
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) {
    return oldDelegate.points != points || oldDelegate.lineColor != lineColor;
  }
}
