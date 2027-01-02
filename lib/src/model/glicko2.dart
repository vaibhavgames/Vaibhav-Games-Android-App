import 'dart:math' as math;

import 'package:vaibhav_games/src/constants.dart';

/// Glicko-2 rating math, initial engine ratings & formatting helpers matching
/// `vaibhavgames.github.io/glicko2.js`.
abstract final class Glicko2Helper {
  static const double scale = 173.7178;
  static const double tau = 0.75;
  static const double minRd = 45;
  static const double maxRd = 500;
  static const double minRating = 400;
  static const double epsilon = 0.000001;
  static const int maxIterations = 100;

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

  static double _clamp(double v, double lo, double hi) =>
      v < lo ? lo : (v > hi ? hi : v);

  static double _round2(double v) => (v * 100).roundToDouble() / 100;

  static double _g(double phi) =>
      1.0 / math.sqrt(1.0 + (3.0 * phi * phi) / (math.pi * math.pi));

  static double _expected(double mu, double muJ, double phiJ) {
    final exp = _clamp(-_g(phiJ) * (mu - muJ), -40, 40);
    return 1.0 / (1.0 + math.exp(exp));
  }

  static double _computeNewVol(double phi, double v, double delta, double sigma) {
    final a = math.log(sigma * sigma);
    final phiSq = phi * phi;
    final deltaSq = delta * delta;
    final tauSq = tau * tau;

    double f(double x) {
      final ex = math.exp(_clamp(x, -40, 40));
      final denom = phiSq + v + ex;
      return (ex * (deltaSq - phiSq - v - ex)) / (2 * denom * denom) -
          (x - a) / tauSq;
    }

    var capitalA = a;
    double capitalB;
    if (deltaSq > phiSq + v) {
      capitalB = math.log(deltaSq - phiSq - v);
    } else {
      var k = 1;
      while (k < maxIterations && f(a - k * tau) < 0) {
        k++;
      }
      capitalB = a - k * tau;
    }

    var fA = f(capitalA);
    var fB = f(capitalB);
    var iter = 0;
    while ((capitalB - capitalA).abs() > epsilon && iter < maxIterations) {
      final diff = fB - fA;
      if (!diff.isFinite || diff.abs() < 1e-18) break;
      final capitalC = capitalA + ((capitalA - capitalB) * fA) / diff;
      if (!capitalC.isFinite) break;
      final fC = f(capitalC);
      if (fC * fB <= 0) {
        capitalA = capitalB;
        fA = fB;
      } else {
        fA /= 2;
      }
      capitalB = capitalC;
      fB = fC;
      iter++;
    }

    final nextVol = math.exp(_clamp(capitalA / 2, -20, 2));
    return nextVol.isFinite && nextVol > 0 ? _clamp(nextVol, 0.01, 0.2) : sigma;
  }

  static ({double rating, double rd, double vol}) updateOne({
    required double rating,
    required double rd,
    required double vol,
    required double opponentRating,
    required double opponentRd,
    required double score,
  }) {
    final s = _clamp(score, 0, 1);
    final mu = (rating - kDefaultRating) / scale;
    final phi = _clamp(rd, minRd, maxRd) / scale;
    final sigma = vol > 0 ? _clamp(vol, 0.01, 0.2) : kDefaultVolatility;

    final muJ = (opponentRating - kDefaultRating) / scale;
    final phiJ = _clamp(opponentRd, minRd, maxRd) / scale;

    final gJ = _g(phiJ);
    final e = _expected(mu, muJ, phiJ);
    final v = 1.0 / math.max(gJ * gJ * e * (1.0 - e), 1e-12);
    final delta = v * gJ * (s - e);

    final sigmaPrime = _computeNewVol(phi, v, delta, sigma);
    final phiStar = math.sqrt(phi * phi + sigmaPrime * sigmaPrime);
    final phiPrime = 1.0 / math.sqrt(1.0 / (phiStar * phiStar) + 1.0 / v);
    final muPrime = mu + phiPrime * phiPrime * gJ * (s - e);

    final newRating =
        _round2(math.max(minRating, kDefaultRating + scale * muPrime));
    final newRd = _round2(_clamp(scale * phiPrime, minRd, maxRd));
    final newVol = (sigmaPrime * 1000000).roundToDouble() / 1000000;

    return (rating: newRating, rd: newRd, vol: newVol);
  }

  /// Simultaneously updates player and engine Glicko-2 ratings and returns
  /// serialized JSON maps matching `storage.js` / `glicko2.js`.
  static ({
    Map<String, dynamic> player,
    Map<String, dynamic> engine,
    Map<String, dynamic> ratingChange,
  }) updatePair({
    required Map<String, dynamic> playerRating,
    required Map<String, dynamic> engineRating,
    required double playerScore,
    int? timestamp,
  }) {
    final ts = timestamp ?? DateTime.now().millisecondsSinceEpoch;
    final pR = math.max(
        minRating, (playerRating['rating'] as num?)?.toDouble() ?? kDefaultRating);
    final pRd = _clamp(
        (playerRating['rd'] as num?)?.toDouble() ?? kDefaultRd, minRd, maxRd);
    final pVol = _clamp(
        (playerRating['vol'] as num?)?.toDouble() ?? kDefaultVolatility,
        0.01,
        0.2);
    final pGames = (playerRating['games'] as num?)?.toInt() ?? 0;
    final pPeak =
        (playerRating['peakRating'] as num?)?.toDouble() ?? pR;

    final eR = math.max(
        minRating, (engineRating['rating'] as num?)?.toDouble() ?? kDefaultRating);
    final eRd = _clamp(
        (engineRating['rd'] as num?)?.toDouble() ?? kDefaultEngineRd,
        minRd,
        maxRd);
    final eVol = _clamp(
        (engineRating['vol'] as num?)?.toDouble() ?? kDefaultVolatility,
        0.01,
        0.2);
    final eGames = (engineRating['games'] as num?)?.toInt() ?? 0;

    final nextPlayer = updateOne(
      rating: pR,
      rd: pRd,
      vol: pVol,
      opponentRating: eR,
      opponentRd: eRd,
      score: playerScore,
    );
    final nextEngine = updateOne(
      rating: eR,
      rd: eRd,
      vol: eVol,
      opponentRating: pR,
      opponentRd: pRd,
      score: 1.0 - playerScore,
    );

    final playerBefore = pR.round();
    final playerAfter = nextPlayer.rating.round();
    final playerDelta = playerAfter - playerBefore;

    final engineBefore = eR.round();
    final engineAfter = nextEngine.rating.round();
    final engineDelta = engineAfter - engineBefore;

    return (
      player: {
        'rating': nextPlayer.rating,
        'rd': nextPlayer.rd,
        'vol': nextPlayer.vol,
        'games': pGames + 1,
        'peakRating': math.max(pPeak, nextPlayer.rating),
        'lastDelta': playerDelta,
        'updatedAt': ts,
      },
      engine: {
        'rating': nextEngine.rating,
        'rd': nextEngine.rd,
        'vol': nextEngine.vol,
        'games': eGames + 1,
        'lastDelta': engineDelta,
        'updatedAt': ts,
      },
      ratingChange: {
        'playerBefore': playerBefore,
        'playerAfter': playerAfter,
        'playerDelta': playerDelta,
        'playerRdAfter': nextPlayer.rd.round(),
        'engineBefore': engineBefore,
        'engineAfter': engineAfter,
        'engineDelta': engineDelta,
        'engineRdAfter': nextEngine.rd.round(),
      },
    );
  }
}
