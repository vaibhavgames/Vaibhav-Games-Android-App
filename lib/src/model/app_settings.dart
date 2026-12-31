import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';

@immutable
class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.dark,
    this.boardTheme = VaibhavBoardTheme.brown,
    this.soundEnabled = true,
    this.hapticsEnabled = true,
    this.keepScreenOn = true,
    this.compactWebChrome = true,
  });

  final ThemeMode themeMode;
  final VaibhavBoardTheme boardTheme;
  final bool soundEnabled;
  final bool hapticsEnabled;
  final bool keepScreenOn;
  final bool compactWebChrome;

  String webUiThemeFor(Brightness platformBrightness) {
    return switch (themeMode) {
      ThemeMode.dark => 'dark',
      ThemeMode.light => 'light',
      ThemeMode.system =>
        platformBrightness == Brightness.light ? 'light' : 'dark',
    };
  }

  AppSettings copyWith({
    ThemeMode? themeMode,
    VaibhavBoardTheme? boardTheme,
    bool? soundEnabled,
    bool? hapticsEnabled,
    bool? keepScreenOn,
    bool? compactWebChrome,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      boardTheme: boardTheme ?? this.boardTheme,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      keepScreenOn: keepScreenOn ?? this.keepScreenOn,
      compactWebChrome: compactWebChrome ?? this.compactWebChrome,
    );
  }
}
