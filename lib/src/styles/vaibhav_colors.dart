import 'package:material_ui/material_ui.dart';

/// Authentic Lichess (lila) dark & light palette matching `vaibhavgames.github.io/site.css`.
abstract final class VaibhavColors {
  // Dark theme
  static const darkBg = Color(0xFF161512);
  static const darkBgTop = Color(0xFF262421);
  static const darkSurface = Color(0xFF262421);
  static const darkSurfaceElevated = Color(0xFF302E2C);
  static const darkSurfaceHover = Color(0xFF3C3934);
  static const darkSurfaceDeep = Color(0xFF1D1B19);
  static const darkBorder = Color(0xFF403D39);
  static const darkBorderSubtle = Color(0x14FFFFFF);
  static const darkText = Color(0xFFBABABA);
  static const darkTextStrong = Color(0xFFE6E3DF);
  static const darkTextMuted = Color(0xFF8C8984);
  static const darkTextDim = Color(0xFF6E6B66);

  // Light theme
  static const lightBg = Color(0xFFEDEBE9);
  static const lightBgTop = Color(0xFFFFFFFF);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightSurfaceElevated = Color(0xFFF5F3F0);
  static const lightSurfaceHover = Color(0xFFE7E4E0);
  static const lightSurfaceDeep = Color(0xFFF0EEEB);
  static const lightBorder = Color(0xFFD5D2CE);
  static const lightBorderSubtle = Color(0x14000000);
  static const lightText = Color(0xFF4D4D4D);
  static const lightTextStrong = Color(0xFF1F1F1F);
  static const lightTextMuted = Color(0xFF757575);
  static const lightTextDim = Color(0xFF969696);

  // Shared Lichess accents
  static const accentBlue = Color(0xFF3692E7);
  static const accentBlueLight = Color(0xFF1B78D0);
  static const green = Color(0xFF629924);
  static const greenLight = Color(0xFF53841D);
  static const amber = Color(0xFFBF811D);
  static const red = Color(0xFFCC3333);
}

/// Classic Lichess board themes matching `vaibhavgames.github.io/theme.js`.
enum VaibhavBoardTheme {
  brown(
    id: 'brown',
    label: 'Brown',
    light: Color(0xFFF0D9B5),
    dark: Color(0xFFB58863),
    lastMove: Color(0x699BC700),
  ),
  green(
    id: 'green',
    label: 'Green',
    light: Color(0xFFEEEED2),
    dark: Color(0xFF769656),
    lastMove: Color(0x8FF6F669),
  ),
  blue(
    id: 'blue',
    label: 'Blue',
    light: Color(0xFFDEE3E6),
    dark: Color(0xFF8CA2AD),
    lastMove: Color(0x699BC700),
  ),
  purple(
    id: 'purple',
    label: 'Purple',
    light: Color(0xFFE7E2F1),
    dark: Color(0xFF937FA6),
    lastMove: Color(0x699BC700),
  ),
  slate(
    id: 'slate',
    label: 'Slate',
    light: Color(0xFFCED5DC),
    dark: Color(0xFF6C7A89),
    lastMove: Color(0x61FACC15),
  );

  const VaibhavBoardTheme({
    required this.id,
    required this.label,
    required this.light,
    required this.dark,
    required this.lastMove,
  });

  final String id;
  final String label;
  final Color light;
  final Color dark;
  final Color lastMove;

  static VaibhavBoardTheme fromId(String? id) {
    for (final theme in values) {
      if (theme.id == id) return theme;
    }
    return VaibhavBoardTheme.brown;
  }
}

/// Theme extension carrying semantic Lichess surface & status tokens.
@immutable
class VaibhavPalette extends ThemeExtension<VaibhavPalette> {
  const VaibhavPalette({
    required this.bg,
    required this.surface,
    required this.surfaceElevated,
    required this.surfaceDeep,
    required this.border,
    required this.borderSubtle,
    required this.text,
    required this.textStrong,
    required this.textMuted,
    required this.accent,
    required this.green,
    required this.amber,
    required this.red,
  });

  final Color bg;
  final Color surface;
  final Color surfaceElevated;
  final Color surfaceDeep;
  final Color border;
  final Color borderSubtle;
  final Color text;
  final Color textStrong;
  final Color textMuted;
  final Color accent;
  final Color green;
  final Color amber;
  final Color red;

  static const dark = VaibhavPalette(
    bg: VaibhavColors.darkBg,
    surface: VaibhavColors.darkSurface,
    surfaceElevated: VaibhavColors.darkSurfaceElevated,
    surfaceDeep: VaibhavColors.darkSurfaceDeep,
    border: VaibhavColors.darkBorder,
    borderSubtle: VaibhavColors.darkBorderSubtle,
    text: VaibhavColors.darkText,
    textStrong: VaibhavColors.darkTextStrong,
    textMuted: VaibhavColors.darkTextMuted,
    accent: VaibhavColors.accentBlue,
    green: VaibhavColors.green,
    amber: VaibhavColors.amber,
    red: VaibhavColors.red,
  );

  static const light = VaibhavPalette(
    bg: VaibhavColors.lightBg,
    surface: VaibhavColors.lightSurface,
    surfaceElevated: VaibhavColors.lightSurfaceElevated,
    surfaceDeep: VaibhavColors.lightSurfaceDeep,
    border: VaibhavColors.lightBorder,
    borderSubtle: VaibhavColors.lightBorderSubtle,
    text: VaibhavColors.lightText,
    textStrong: VaibhavColors.lightTextStrong,
    textMuted: VaibhavColors.lightTextMuted,
    accent: VaibhavColors.accentBlueLight,
    green: VaibhavColors.greenLight,
    amber: VaibhavColors.amber,
    red: VaibhavColors.red,
  );

  @override
  VaibhavPalette copyWith({
    Color? bg,
    Color? surface,
    Color? surfaceElevated,
    Color? surfaceDeep,
    Color? border,
    Color? borderSubtle,
    Color? text,
    Color? textStrong,
    Color? textMuted,
    Color? accent,
    Color? green,
    Color? amber,
    Color? red,
  }) {
    return VaibhavPalette(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfaceDeep: surfaceDeep ?? this.surfaceDeep,
      border: border ?? this.border,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      text: text ?? this.text,
      textStrong: textStrong ?? this.textStrong,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      green: green ?? this.green,
      amber: amber ?? this.amber,
      red: red ?? this.red,
    );
  }

  @override
  VaibhavPalette lerp(ThemeExtension<VaibhavPalette>? other, double t) {
    if (other is! VaibhavPalette) return this;
    return VaibhavPalette(
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      surfaceDeep: Color.lerp(surfaceDeep, other.surfaceDeep, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      text: Color.lerp(text, other.text, t)!,
      textStrong: Color.lerp(textStrong, other.textStrong, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      green: Color.lerp(green, other.green, t)!,
      amber: Color.lerp(amber, other.amber, t)!,
      red: Color.lerp(red, other.red, t)!,
    );
  }
}

extension VaibhavThemeContext on BuildContext {
  VaibhavPalette get palette =>
      Theme.of(this).extension<VaibhavPalette>() ?? VaibhavPalette.dark;
}
