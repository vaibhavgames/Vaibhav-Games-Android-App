import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/model/arcade_store.dart';
import 'package:vaibhav_games/src/model/glicko2.dart';
import 'package:vaibhav_games/src/styles/styles.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';

/// Interactive Glicko-2 rating history chart inspired by Lichess Mobile v2.
/// Supports scrubbing to inspect exact rating, delta, level, and timestamp.
class RatingSparkline extends StatefulWidget {
  const RatingSparkline({
    super.key,
    required this.points,
    this.height = 110,
    this.interactive = true,
  });

  final List<RatingPoint> points;
  final double height;
  final bool interactive;

  @override
  State<RatingSparkline> createState() => _RatingSparklineState();
}

class _RatingSparklineState extends State<RatingSparkline> {
  int? _selectedIndex;

  void _updateSelection(Offset localPosition, double width) {
    if (!widget.interactive || widget.points.length < 2 || width <= 0) return;
    final ratio = (localPosition.dx / width).clamp(0.0, 1.0);
    final idx = (ratio * (widget.points.length - 1)).round();
    if (idx != _selectedIndex) {
      setState(() => _selectedIndex = idx);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final points = widget.points;

    if (points.length < 2) {
      return Container(
        height: widget.height,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: palette.surfaceDeep,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          points.isEmpty
              ? 'Play a rated AI game to chart your rating.'
              : 'Play one more rated AI game to show your trend.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, color: palette.textMuted),
        ),
      );
    }

    var minVal = points.first.rating;
    var maxVal = points.first.rating;
    for (final pt in points) {
      minVal = math.min(minVal, pt.rating);
      maxVal = math.max(maxVal, pt.rating);
    }
    final activeIdx = _selectedIndex?.clamp(0, points.length - 1);
    final activePt = activeIdx != null ? points[activeIdx] : points.last;
    final activeDelta = Glicko2Helper.formatDelta(activePt.delta);
    final activeDate = activePt.ts > 0
        ? DateFormat('MMM d').format(DateTime.fromMillisecondsSinceEpoch(activePt.ts))
        : '';

    return Container(
      height: widget.height,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: palette.surfaceDeep,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                Glicko2Helper.formatRating(activePt.rating, activePt.rd),
                style: Styles.tabular.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: palette.textStrong,
                ),
              ),
              if (activeDelta.isNotEmpty) ...[
                const SizedBox(width: 6),
                Text(
                  activeDelta,
                  style: Styles.tabular.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: (activePt.delta ?? 0) >= 0
                        ? palette.green
                        : palette.red,
                  ),
                ),
              ],
              if (activePt.diff != null) ...[
                const SizedBox(width: 6),
                Text(
                  'vs L${activePt.diff}',
                  style: TextStyle(fontSize: 11.5, color: palette.textMuted),
                ),
              ],
              const Spacer(),
              Text(
                activeIdx != null && activeDate.isNotEmpty
                    ? activeDate
                    : 'Peak ${maxVal.round()} • Low ${minVal.round()}',
                style: Styles.tabular.copyWith(
                  fontSize: 11,
                  color: palette.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) =>
                      _updateSelection(d.localPosition, constraints.maxWidth),
                  onHorizontalDragUpdate: (d) =>
                      _updateSelection(d.localPosition, constraints.maxWidth),
                  onHorizontalDragEnd: (_) =>
                      setState(() => _selectedIndex = null),
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: _SparklinePainter(
                      points: points,
                      selectedIndex: activeIdx,
                      lineColor: palette.accent,
                      gridColor: palette.borderSubtle,
                      dotColor: palette.surfaceDeep,
                      textMuted: palette.textMuted,
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  const _SparklinePainter({
    required this.points,
    required this.selectedIndex,
    required this.lineColor,
    required this.gridColor,
    required this.dotColor,
    required this.textMuted,
  });

  final List<RatingPoint> points;
  final int? selectedIndex;
  final Color lineColor;
  final Color gridColor;
  final Color dotColor;
  final Color textMuted;

  @override
  void paint(Canvas canvas, Size size) {
    var minVal = points.first.rating;
    var maxVal = points.first.rating;
    for (final pt in points) {
      minVal = math.min(minVal, pt.rating);
      maxVal = math.max(maxVal, pt.rating);
    }
    final range = math.max(40.0, maxVal - minVal);
    final paddedMin = minVal - range * 0.12;
    final paddedMax = maxVal + range * 0.12;
    final span = paddedMax - paddedMin;

    // Subtle horizontal grid lines
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height * 0.5),
      Offset(size.width, size.height * 0.5),
      gridPaint,
    );

    final linePath = Path();
    final areaPath = Path();
    final offsets = <Offset>[];

    for (var i = 0; i < points.length; i++) {
      final x = (i / (points.length - 1)) * size.width;
      final normalized = (points[i].rating - paddedMin) / span;
      final y = size.height - (normalized * size.height);
      final pt = Offset(x, y);
      offsets.add(pt);
      if (i == 0) {
        linePath.moveTo(x, y);
        areaPath.moveTo(x, size.height);
        areaPath.lineTo(x, y);
      } else {
        linePath.lineTo(x, y);
        areaPath.lineTo(x, y);
      }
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
            lineColor.withValues(alpha: 0.30),
            lineColor.withValues(alpha: 0.02),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    canvas.drawPath(
      linePath,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    final focusIndex = selectedIndex ?? (offsets.length - 1);
    final focus = offsets[focusIndex];

    if (selectedIndex != null) {
      canvas.drawLine(
        Offset(focus.dx, 0),
        Offset(focus.dx, size.height),
        Paint()
          ..color = textMuted.withValues(alpha: 0.45)
          ..strokeWidth = 1,
      );
    }

    canvas.drawCircle(focus, 5.0, Paint()..color = lineColor);
    canvas.drawCircle(focus, 2.3, Paint()..color = dotColor);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.lineColor != lineColor;
  }
}
