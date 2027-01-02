import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/model/game_meta.dart';
import 'package:vaibhav_games/src/model/home_layout.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';

@immutable
class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.dark,
    this.pureBlackDark = false,
    this.boardTheme = VaibhavBoardTheme.brown,
    this.soundPack = VaibhavSoundPack.standard,
    this.pieceThemes = const {},
    this.soundEnabled = true,
    this.hapticsEnabled = true,
    this.keepScreenOn = true,
    this.compactWebChrome = true,
    this.gamesGridView = false,
    this.quickPairGameId = 'chess',
    this.homeLayout = HomeSectionPref.defaults,
  });

  final ThemeMode themeMode;
  final bool pureBlackDark;
  final VaibhavBoardTheme boardTheme;
  final VaibhavSoundPack soundPack;
  final Map<String, String> pieceThemes;
  final bool soundEnabled;
  final bool hapticsEnabled;
  final bool keepScreenOn;
  final bool compactWebChrome;
  final bool gamesGridView;
  final String quickPairGameId;
  final List<HomeSectionPref> homeLayout;

  String webUiThemeFor(Brightness platformBrightness) {
    return switch (themeMode) {
      ThemeMode.dark => 'dark',
      ThemeMode.light => 'light',
      ThemeMode.system =>
        platformBrightness == Brightness.light ? 'light' : 'dark',
    };
  }

  String pieceThemeFor(String gameId) {
    final meta = findGameMeta(gameId);
    final saved = pieceThemes[gameId];
    if (meta != null &&
        saved != null &&
        meta.pieceThemes.any((t) => t.value == saved)) {
      return saved;
    }
    return meta?.defaultPieceTheme ?? 'classic';
  }

  String get pieceThemesJson => jsonEncode(pieceThemes);

  AppSettings copyWith({
    ThemeMode? themeMode,
    bool? pureBlackDark,
    VaibhavBoardTheme? boardTheme,
    VaibhavSoundPack? soundPack,
    Map<String, String>? pieceThemes,
    bool? soundEnabled,
    bool? hapticsEnabled,
    bool? keepScreenOn,
    bool? compactWebChrome,
    bool? gamesGridView,
    String? quickPairGameId,
    List<HomeSectionPref>? homeLayout,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      pureBlackDark: pureBlackDark ?? this.pureBlackDark,
      boardTheme: boardTheme ?? this.boardTheme,
      soundPack: soundPack ?? this.soundPack,
      pieceThemes: pieceThemes ?? this.pieceThemes,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      keepScreenOn: keepScreenOn ?? this.keepScreenOn,
      compactWebChrome: compactWebChrome ?? this.compactWebChrome,
      gamesGridView: gamesGridView ?? this.gamesGridView,
      quickPairGameId: quickPairGameId ?? this.quickPairGameId,
      homeLayout: homeLayout ?? this.homeLayout,
    );
  }
}
