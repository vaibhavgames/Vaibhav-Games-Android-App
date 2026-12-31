import 'package:flutter/foundation.dart';

/// Configuration passed when launching any of the 8 games from the native UI.
@immutable
class GameLaunchConfig {
  const GameLaunchConfig({
    required this.gameId,
    this.mode,
    this.difficulty,
    this.timeControl,
    this.color,
    this.variant,
    this.pieceSet,
    this.replayId,
    this.resume = false,
  });

  final String gameId;
  final String? mode;
  final String? difficulty;
  final String? timeControl;
  final String? color;
  final String? variant;
  final String? pieceSet;
  final String? replayId;
  final bool resume;

  bool get hasPreferenceOverrides =>
      !resume &&
      replayId == null &&
      (mode != null ||
          difficulty != null ||
          timeControl != null ||
          color != null ||
          variant != null ||
          pieceSet != null);

  /// Query string consumed directly by games supporting quick-launch params
  /// (`chess`, `arimaa`, `draughts`, and `?replay=<id>` across all 8 games).
  String? toQueryString() {
    final params = <String, String>{};
    if (replayId != null && replayId!.isNotEmpty) {
      params['replay'] = replayId!;
    } else if (!resume) {
      if (gameId == 'chess' || gameId == 'arimaa' || gameId == 'draughts') {
        if (mode != null) params['mode'] = mode!;
        if (difficulty != null) params['level'] = difficulty!;
        if (color != null) params['color'] = color!;
        if (timeControl != null && gameId != 'arimaa') {
          params['clock'] = timeControl!;
        }
      }
    }
    if (params.isEmpty) return null;
    return Uri(queryParameters: params).query;
  }
}
