import 'package:vaibhav_games/src/constants.dart';

/// Glicko-2 initial engine ratings & formatting helpers matching
/// `vaibhavgames.github.io/glicko2.js`.
abstract final class Glicko2Helper {
  static const Map<String, Map<String, int>> engineInitialRatings = {
    'chess': {
      '1': 700,
      '2': 1000,
      '3': 1300,
      '4': 1550,
      '5': 1850,
      '6': 2200,
      '7': 2600,
      '8': 3190,
    },
    'arimaa': {
      '1': 750,
      '2': 1000,
      '3': 1250,
      '4': 1500,
      '5': 1750,
      '6': 2000,
      '7': 2250,
      '8': 2550,
    },
    'draughts': {
      '1': 750,
      '2': 1000,
      '3': 1250,
      '4': 1500,
      '5': 1800,
      '6': 2100,
      '7': 2400,
      '8': 2750,
    },
    'tic-tac-toe': {
      '1': 600,
      '2': 850,
      '3': 1100,
      '4': 1350,
      '5': 1600,
      '6': 1850,
      '7': 2100,
      '8': 2400,
    },
    'othello': {
      '1': 750,
      '2': 1000,
      '3': 1250,
      '4': 1500,
      '5': 1750,
      '6': 2000,
      '7': 2250,
      '8': 2500,
    },
    'connect-four': {
      '1': 650,
      '2': 900,
      '3': 1150,
      '4': 1400,
      '5': 1650,
      '6': 1900,
      '7': 2150,
      '8': 2450,
    },
    'shogi': {
      '1': 750,
      '2': 1000,
      '3': 1250,
      '4': 1500,
      '5': 1750,
      '6': 2000,
      '7': 2250,
      '8': 2500,
    },
    'go': {
      '1': 700,
      '2': 950,
      '3': 1200,
      '4': 1450,
      '5': 1700,
      '6': 1950,
      '7': 2200,
      '8': 2450,
    },
  };

  static int initialEngineRating(String gameId, String difficulty) {
    return engineInitialRatings[gameId]?[difficulty] ?? kDefaultRating.round();
  }

  static String formatRating(double rating, double rd) {
    final rounded = rating.round();
    return rd > kProvisionalRd ? '$rounded?' : '$rounded';
  }

  static String formatDelta(int? delta) {
    if (delta == null) return '';
    return delta > 0 ? '+$delta' : '$delta';
  }
}
