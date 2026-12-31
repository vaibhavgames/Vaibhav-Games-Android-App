import 'package:material_ui/material_ui.dart';

/// Shared typography and spacing helpers inspired by `lichess-org/mobile/lib/src/styles/styles.dart`.
abstract final class Styles {
  static const bodyPadding = EdgeInsets.symmetric(horizontal: 14, vertical: 12);
  static const horizontalBodyPadding = EdgeInsets.symmetric(horizontal: 14);
  static const sectionSpacing = SizedBox(height: 16);
  static const itemSpacing = SizedBox(height: 10);

  static const sectionTitle = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.7,
  );

  static const tabular = TextStyle(
    fontFeatures: [FontFeature.tabularFigures()],
  );
}
