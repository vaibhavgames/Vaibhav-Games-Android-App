import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaibhav_games/src/constants.dart';
import 'package:vaibhav_games/src/model/app_settings.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError(
    'sharedPreferencesProvider must be overridden in ProviderScope.',
  ),
);

final appSettingsProvider =
    NotifierProvider<AppSettingsNotifier, AppSettings>(AppSettingsNotifier.new);

class AppSettingsNotifier extends Notifier<AppSettings> {
  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  AppSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final themeModeRaw = prefs.getString(kThemeModeKey);
    final themeMode = switch (themeModeRaw) {
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark,
    };
    final boardTheme = VaibhavBoardTheme.fromId(
      prefs.getString(kBoardThemeKey),
    );
    return AppSettings(
      themeMode: themeMode,
      boardTheme: boardTheme,
      soundEnabled: prefs.getBool(kSoundEnabledKey) ?? true,
      hapticsEnabled: prefs.getBool(kHapticsEnabledKey) ?? true,
      keepScreenOn: prefs.getBool(kKeepScreenOnKey) ?? true,
      compactWebChrome: prefs.getBool(kCompactChromeKey) ?? true,
    );
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    final raw = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
      ThemeMode.dark => 'dark',
    };
    await _prefs.setString(kThemeModeKey, raw);
    await _prefs.setString(
      kUiThemeKey,
      mode == ThemeMode.light ? 'light' : 'dark',
    );
  }

  Future<void> setBoardTheme(VaibhavBoardTheme theme) async {
    state = state.copyWith(boardTheme: theme);
    await _prefs.setString(kBoardThemeKey, theme.id);
  }

  Future<void> syncThemeFromWeb(String? uiTheme, String? boardThemeId) async {
    var next = state;
    if (uiTheme == 'dark' || uiTheme == 'light') {
      final mode = uiTheme == 'light' ? ThemeMode.light : ThemeMode.dark;
      next = next.copyWith(themeMode: mode);
      await _prefs.setString(kThemeModeKey, uiTheme!);
      await _prefs.setString(kUiThemeKey, uiTheme);
    }
    if (boardThemeId != null && boardThemeId.isNotEmpty) {
      final theme = VaibhavBoardTheme.fromId(boardThemeId);
      next = next.copyWith(boardTheme: theme);
      await _prefs.setString(kBoardThemeKey, theme.id);
    }
    state = next;
  }

  Future<void> setSoundEnabled(bool enabled) async {
    state = state.copyWith(soundEnabled: enabled);
    await _prefs.setBool(kSoundEnabledKey, enabled);
  }

  Future<void> setHapticsEnabled(bool enabled) async {
    state = state.copyWith(hapticsEnabled: enabled);
    await _prefs.setBool(kHapticsEnabledKey, enabled);
  }

  Future<void> setKeepScreenOn(bool enabled) async {
    state = state.copyWith(keepScreenOn: enabled);
    await _prefs.setBool(kKeepScreenOnKey, enabled);
  }

  Future<void> setCompactWebChrome(bool enabled) async {
    state = state.copyWith(compactWebChrome: enabled);
    await _prefs.setBool(kCompactChromeKey, enabled);
  }
}
