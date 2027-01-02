import 'package:material_ui/material_ui.dart';

/// Authentic Lichess (lila) dark & light palette matching `vaibhavgames.github.io/site.css`.
abstract final class VaibhavColors {
  // Dark theme (warm Lichess v2 obsidian)
  static const darkBg = Color(0xFF161512);
  static const darkBgTop = Color(0xFF211F1C);
  static const darkSurface = Color(0xFF211F1C);
  static const darkSurfaceElevated = Color(0xFF2C2A26);
  static const darkSurfaceHover = Color(0xFF383530);
  static const darkSurfaceDeep = Color(0xFF191714);
  static const darkBorder = Color(0xFF35322D);
  static const darkBorderSubtle = Color(0x17FFFFFF);
  static const darkText = Color(0xFFBABABA);
  static const darkTextStrong = Color(0xFFECEAE6);
  static const darkTextMuted = Color(0xFF918E88);
  static const darkTextDim = Color(0xFF6E6B66);

  // True Black (AMOLED) dark theme matching Lichess v2
  static const amoledBg = Color(0xFF000000);
  static const amoledSurface = Color(0xFF12110F);
  static const amoledSurfaceElevated = Color(0xFF1B1A17);
  static const amoledSurfaceDeep = Color(0xFF080807);
  static const amoledBorder = Color(0xFF262421);
  static const amoledBorderSubtle = Color(0x14FFFFFF);

  // Light theme (clean soft Lichess v2 paper)
  static const lightBg = Color(0xFFEFEDEA);
  static const lightBgTop = Color(0xFFFFFFFF);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightSurfaceElevated = Color(0xFFF6F5F2);
  static const lightSurfaceHover = Color(0xFFE8E5E1);
  static const lightSurfaceDeep = Color(0xFFF2F0EC);
  static const lightBorder = Color(0xFFDCD9D4);
  static const lightBorderSubtle = Color(0x12000000);
  static const lightText = Color(0xFF4A4A4A);
  static const lightTextStrong = Color(0xFF1B1B1B);
  static const lightTextMuted = Color(0xFF6E6D6A);
  static const lightTextDim = Color(0xFF94938F);

  // Shared Lichess accents
  static const accentBlue = Color(0xFF3692E7);
  static const accentBlueLight = Color(0xFF1B78D0);
  static const green = Color(0xFF629924);
  static const greenLight = Color(0xFF53841D);
  static const amber = Color(0xFFD59120);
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
  ),
  wood(
    id: 'wood',
    label: 'Wood',
    light: Color(0xFFD9B88A),
    dark: Color(0xFF8C5A32),
    lastMove: Color(0x75F2D156),
  ),
  maple(
    id: 'maple',
    label: 'Maple',
    light: Color(0xFFF6E6C5),
    dark: Color(0xFFD1A266),
    lastMove: Color(0x6172B300),
  ),
  ocean(
    id: 'ocean',
    label: 'Ocean',
    light: Color(0xFFC9E2E6),
    dark: Color(0xFF3A7D8C),
    lastMove: Color(0x70FAD643),
  ),
  newspaper(
    id: 'newspaper',
    label: 'Print',
    light: Color(0xFFF4F4F2),
    dark: Color(0xFFB4B4B0),
    lastMove: Color(0x85FFE033),
  ),
  obsidian(
    id: 'obsidian',
    label: 'Obsidian',
    light: Color(0xFF5C636C),
    dark: Color(0xFF2F343B),
    lastMove: Color(0x5C9BC700),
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

/// Selectable offline Web Audio sound packs matching `vaibhavgames.github.io/sounds.js`.
enum VaibhavSoundPack {
  standard(id: 'standard', label: 'Standard'),
  wood(id: 'wood', label: 'Wood'),
  minimal(id: 'minimal', label: 'Minimal');

  const VaibhavSoundPack({required this.id, required this.label});

  final String id;
  final String label;

  static VaibhavSoundPack fromId(String? id) {
    for (final pack in values) {
      if (pack.id == id) return pack;
    }
    return VaibhavSoundPack.standard;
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

  static const amoled = VaibhavPalette(
    bg: VaibhavColors.amoledBg,
    surface: VaibhavColors.amoledSurface,
    surfaceElevated: VaibhavColors.amoledSurfaceElevated,
    surfaceDeep: VaibhavColors.amoledSurfaceDeep,
    border: VaibhavColors.amoledBorder,
    borderSubtle: VaibhavColors.amoledBorderSubtle,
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
