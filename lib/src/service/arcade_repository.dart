import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vaibhav_games/src/constants.dart';
import 'package:vaibhav_games/src/model/arcade_store.dart';
import 'package:vaibhav_games/src/model/game_launch_config.dart';
import 'package:vaibhav_games/src/service/settings_repository.dart';

final arcadeStoreProvider =
    NotifierProvider<ArcadeStoreNotifier, ArcadeStore>(ArcadeStoreNotifier.new);

class ArcadeStoreNotifier extends Notifier<ArcadeStore> {
  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  ArcadeStore build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final raw = prefs.getString(kStorageKey);
    return ArcadeStore.fromRawJson(raw);
  }

  Future<void> replaceFromWeb(String storeJson) async {
    if (storeJson == state.rawJson) return;
    state = ArcadeStore.fromRawJson(storeJson);
    await _prefs.setString(kStorageKey, storeJson);

    // Sync global sound toggle if changed inside a game page.
    final anyGamePrefs = state.preferences.values.firstOrNull;
    final webSound = anyGamePrefs?['soundEnabled'];
    if (webSound is bool) {
      final current = ref.read(appSettingsProvider).soundEnabled;
      if (webSound != current) {
        await ref.read(appSettingsProvider.notifier).setSoundEnabled(webSound);
      }
    }
  }

  Future<void> applyLaunchConfig(GameLaunchConfig config) async {
    if (!config.hasPreferenceOverrides) return;
    final updatedJson = state.applyLaunchConfigJson(config);
    state = ArcadeStore.fromRawJson(updatedJson);
    await _prefs.setString(kStorageKey, updatedJson);
    if (config.pieceSet != null && config.pieceSet!.isNotEmpty) {
      await ref
          .read(appSettingsProvider.notifier)
          .setPieceTheme(config.gameId, config.pieceSet!);
    }
  }

  Future<void> setSoundEnabled(bool enabled) async {
    await ref.read(appSettingsProvider.notifier).setSoundEnabled(enabled);
    final updatedJson = state.applySoundEnabledJson(enabled);
    state = ArcadeStore.fromRawJson(updatedJson);
    await _prefs.setString(kStorageKey, updatedJson);
  }

  Future<void> deleteHistoryEntry(String gameId, String entryId) async {
    final updatedJson = state.deleteHistoryEntryJson(gameId, entryId);
    state = ArcadeStore.fromRawJson(updatedJson);
    await _prefs.setString(kStorageKey, updatedJson);
  }

  Future<void> clearActiveGame(String gameId) async {
    final updatedJson = state.clearActiveGameJson(gameId);
    state = ArcadeStore.fromRawJson(updatedJson);
    await _prefs.setString(kStorageKey, updatedJson);
  }

  Future<void> saveActiveGame(
    String gameId,
    Map<String, dynamic>? activeState,
  ) async {
    final updatedJson = state.saveActiveGameJson(gameId, activeState);
    state = ArcadeStore.fromRawJson(updatedJson);
    await _prefs.setString(kStorageKey, updatedJson);
  }

  Future<void> saveGamePreferences(
    String gameId,
    Map<String, dynamic> prefsPatch,
  ) async {
    final updatedJson = state.saveGamePreferencesJson(gameId, prefsPatch);
    state = ArcadeStore.fromRawJson(updatedJson);
    await _prefs.setString(kStorageKey, updatedJson);
  }

  Future<void> setScoreboard(
    String gameId, {
    required int x,
    required int o,
    required int draw,
  }) async {
    final updatedJson = state.setScoreboardJson(gameId, x: x, o: o, draw: draw);
    state = ArcadeStore.fromRawJson(updatedJson);
    await _prefs.setString(kStorageKey, updatedJson);
  }

  Future<Map<String, dynamic>?> recordCompletedGame(
    String gameId, {
    required String mode,
    String? difficulty,
    String? variant,
    String? humanSide,
    String? winnerSide,
    required String outcomeForUser,
    required String endReason,
    required String resultLabel,
    required int moveCount,
    required List<String> moves,
    Object? initialBoard,
    Object? finalBoard,
    required int startedAt,
    int? endedAt,
  }) async {
    final res = state.recordCompletedGameJson(
      gameId,
      mode: mode,
      difficulty: difficulty,
      variant: variant,
      humanSide: humanSide,
      winnerSide: winnerSide,
      outcomeForUser: outcomeForUser,
      endReason: endReason,
      resultLabel: resultLabel,
      moveCount: moveCount,
      moves: moves,
      initialBoard: initialBoard,
      finalBoard: finalBoard,
      startedAt: startedAt,
      endedAt: endedAt,
    );
    state = ArcadeStore.fromRawJson(res.storeJson);
    await _prefs.setString(kStorageKey, res.storeJson);
    return res.ratingChange;
  }

  Future<({bool ok, int totalGames, String? error})> importBackup(
    String rawText,
  ) async {
    final result = ArcadeStore.parseBackupImport(rawText);
    if (!result.ok || result.storeJson == null) {
      return (ok: false, totalGames: 0, error: result.error);
    }
    state = ArcadeStore.fromRawJson(result.storeJson);
    await _prefs.setString(kStorageKey, result.storeJson!);
    return (ok: true, totalGames: result.totalGames, error: null);
  }

  Future<void> clearAllData() async {
    state = ArcadeStore.empty();
    await _prefs.remove(kStorageKey);
  }
}
