import 'package:material_ui/material_ui.dart';

/// Shared typography and spacing helpers modeled after `lichess-org/mobile`.
abstract final class Styles {
  static const bodyPadding = EdgeInsets.symmetric(horizontal: 16, vertical: 12);
  static const horizontalBodyPadding = EdgeInsets.symmetric(horizontal: 16);
  static const sectionSpacing = SizedBox(height: 20);
  static const itemSpacing = SizedBox(height: 10);

  static const sectionTitle = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.4,
  );

  static const sectionHeader = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.1,
  );

  static const listTitle = TextStyle(
    fontSize: 15.5,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
  );

  static const listSubtitle = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w400,
  );

  static const kpiValue = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.4,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const tabular = TextStyle(
    fontFeatures: [FontFeature.tabularFigures()],
  );
}
