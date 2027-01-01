import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaibhav_games/src/constants.dart';
import 'package:vaibhav_games/src/model/app_settings.dart';
import 'package:vaibhav_games/src/model/game_meta.dart';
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
    final soundPack = VaibhavSoundPack.fromId(
      prefs.getString(kSoundPackKey),
    );
    final pieceThemes = _parsePieceThemes(prefs.getString(kPieceThemesKey));
    return AppSettings(
      themeMode: themeMode,
      boardTheme: boardTheme,
      soundPack: soundPack,
      pieceThemes: pieceThemes,
      soundEnabled: prefs.getBool(kSoundEnabledKey) ?? true,
      hapticsEnabled: prefs.getBool(kHapticsEnabledKey) ?? true,
      keepScreenOn: prefs.getBool(kKeepScreenOnKey) ?? true,
      compactWebChrome: prefs.getBool(kCompactChromeKey) ?? true,
    );
  }

  Map<String, String> _parsePieceThemes(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};
      final result = <String, String>{};
      for (final entry in decoded.entries) {
        final gameId = entry.key.toString();
        final themeId = entry.value?.toString();
        final meta = findGameMeta(gameId);
        if (meta != null &&
            themeId != null &&
            meta.pieceThemes.any((t) => t.value == themeId)) {
          result[gameId] = themeId;
        }
      }
      return Map.unmodifiable(result);
    } catch (_) {
      return const {};
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    final raw = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
      ThemeMode.dark => 'dark',
    };
    await _prefs.setString(kThemeModeKey, raw);
    final effectiveBrightness = PlatformDispatcher.instance.platformBrightness;
    await _prefs.setString(
      kUiThemeKey,
      state.webUiThemeFor(effectiveBrightness),
    );
  }

  Future<void> setBoardTheme(VaibhavBoardTheme theme) async {
    state = state.copyWith(boardTheme: theme);
    await _prefs.setString(kBoardThemeKey, theme.id);
  }

  Future<void> setSoundPack(VaibhavSoundPack pack) async {
    state = state.copyWith(soundPack: pack);
    await _prefs.setString(kSoundPackKey, pack.id);
  }

  Future<void> setPieceTheme(String gameId, String themeId) async {
    final meta = findGameMeta(gameId);
    if (meta == null || !meta.pieceThemes.any((t) => t.value == themeId)) {
      return;
    }
    final nextMap = Map<String, String>.from(state.pieceThemes)
      ..[gameId] = themeId;
    state = state.copyWith(pieceThemes: Map.unmodifiable(nextMap));
    await _prefs.setString(kPieceThemesKey, jsonEncode(nextMap));
  }

  Future<void> syncThemeFromWeb(
    String? uiTheme,
    String? boardThemeId, {
    String? soundPackId,
    String? pieceThemesJson,
  }) async {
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
    if (soundPackId != null && soundPackId.isNotEmpty) {
      final pack = VaibhavSoundPack.fromId(soundPackId);
      next = next.copyWith(soundPack: pack);
      await _prefs.setString(kSoundPackKey, pack.id);
    }
    if (pieceThemesJson != null && pieceThemesJson.isNotEmpty) {
      final parsed = _parsePieceThemes(pieceThemesJson);
      next = next.copyWith(pieceThemes: parsed);
      await _prefs.setString(kPieceThemesKey, jsonEncode(parsed));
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
