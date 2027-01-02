import 'dart:collection';
import 'dart:math' as math;

class GoState {
  GoState({
    this.size = 9,
    List<String?>? board,
    this.turn = 'b',
    this.koPoint,
    this.consecutivePasses = 0,
    this.blackCaptures = 0,
    this.whiteCaptures = 0,
    this.komi = 6.5,
    this.scoring = false,
    this.finished = false,
    this.winner,
    this.resultSummary,
    Set<int>? deadPoints,
    List<String>? history,
  })  : board = board ?? List<String?>.filled(size * size, null),
        deadPoints = deadPoints ?? <int>{},
        history = history ?? <String>[];

  final int size;
  final List<String?> board;
  String turn;
  int? koPoint;
  int consecutivePasses;
  int blackCaptures;
  int whiteCaptures;
  final double komi;
  bool scoring;
  bool finished;
  String? winner;
  String? resultSummary;
  final Set<int> deadPoints;
  final List<String> history;

  bool get isOver => finished;

  GoState clone() => GoState(
        size: size,
        board: List<String?>.from(board),
        turn: turn,
        koPoint: koPoint,
        consecutivePasses: consecutivePasses,
        blackCaptures: blackCaptures,
        whiteCaptures: whiteCaptures,
        komi: komi,
        scoring: scoring,
        finished: finished,
        winner: winner,
        resultSummary: resultSummary,
        deadPoints: Set<int>.from(deadPoints),
        history: List<String>.from(history),
      );

  GoState stateAtPly(int ply) {
    final s = GoState(size: size, komi: komi);
    final clamped = ply.clamp(0, history.length);
    for (var i = 0; i < clamped; i++) {
      final tok = history[i];
      if (tok == 'pass') {
        GoEngine.pass(s, allowScoring: false);
      } else {
        final idx = GoEngine.parseCoord(tok, size);
        if (idx != null) GoEngine.playStone(s, idx);
      }
    }
    return s;
  }
}

class GoScoreResult {
  const GoScoreResult({
    required this.blackTotal,
    required this.whiteTotal,
    required this.blackStones,
    required this.whiteStones,
    required this.blackTerritory,
    required this.whiteTerritory,
  });

  final double blackTotal;
  final double whiteTotal;
  final int blackStones;
  final int whiteStones;
  final int blackTerritory;
  final int whiteTerritory;

  String get winner => blackTotal > whiteTotal ? 'b' : 'w';
  double get margin => (blackTotal - whiteTotal).abs();
}

abstract final class GoEngine {
  static const String _cols = 'ABCDEFGHJKLMNOPQRST';

  static String coord(int idx, int size) {
    final r = idx ~/ size;
    final c = idx % size;
    return '${_cols[c]}${size - r}';
  }

  static int? parseCoord(String token, int size) {
    final s = token.trim().toUpperCase();
    if (s.length < 2) return null;
    final c = _cols.indexOf(s[0]);
    final rank = int.tryParse(s.substring(1));
    if (c < 0 || c >= size || rank == null || rank < 1 || rank > size) {
      return null;
    }
    return (size - rank) * size + c;
  }

  static List<int> neighbors(int idx, int size) {
    final r = idx ~/ size;
    final c = idx % size;
    final out = <int>[];
    if (r > 0) out.add(idx - size);
    if (r < size - 1) out.add(idx + size);
    if (c > 0) out.add(idx - 1);
    if (c < size - 1) out.add(idx + 1);
    return out;
  }

  static ({Set<int> stones, Set<int> liberties}) groupAt(
    List<String?> board,
    int size,
    int start,
  ) {
    final color = board[start];
    final stones = <int>{};
    final liberties = <int>{};
    if (color == null) return (stones: stones, liberties: liberties);
    final q = Queue<int>()..add(start);
    stones.add(start);
    while (q.isNotEmpty) {
      final cur = q.removeFirst();
      for (final n in neighbors(cur, size)) {
        final v = board[n];
        if (v == null) {
          liberties.add(n);
        } else if (v == color && stones.add(n)) {
          q.add(n);
        }
      }
    }
    return (stones: stones, liberties: liberties);
  }

  static bool isLegal(GoState state, int idx) {
    if (state.finished || state.scoring) return false;
    if (idx < 0 || idx >= state.board.length || state.board[idx] != null) {
      return false;
    }
    if (state.koPoint == idx) return false;
    final size = state.size;
    final side = state.turn;
    final opp = side == 'b' ? 'w' : 'b';
    final copy = List<String?>.from(state.board);
    copy[idx] = side;
    var captured = 0;
    for (final n in neighbors(idx, size)) {
      if (copy[n] == opp) {
        final g = groupAt(copy, size, n);
        if (g.liberties.isEmpty) {
          captured += g.stones.length;
        }
      }
    }
    if (captured > 0) return true;
    return groupAt(copy, size, idx).liberties.isNotEmpty;
  }

  static bool playStone(GoState state, int idx) {
    if (!isLegal(state, idx)) return false;
    final size = state.size;
    final side = state.turn;
    final opp = side == 'b' ? 'w' : 'b';
    state.board[idx] = side;
    final capturedList = <int>[];
    for (final n in neighbors(idx, size)) {
      if (state.board[n] == opp) {
        final g = groupAt(state.board, size, n);
        if (g.liberties.isEmpty) {
          for (final s in g.stones) {
            state.board[s] = null;
            capturedList.add(s);
          }
        }
      }
    }
    if (side == 'b') {
      state.blackCaptures += capturedList.length;
    } else {
      state.whiteCaptures += capturedList.length;
    }

    // Simple ko check
    int? nextKo;
    if (capturedList.length == 1) {
      final selfG = groupAt(state.board, size, idx);
      if (selfG.stones.length == 1 && selfG.liberties.length == 1) {
        nextKo = capturedList.first;
      }
    }
    state.koPoint = nextKo;
    state.consecutivePasses = 0;
    state.history.add(coord(idx, size));
    state.turn = opp;
    return true;
  }

  static void pass(GoState state, {bool allowScoring = true}) {
    if (state.finished || state.scoring) return;
    state.koPoint = null;
    state.consecutivePasses += 1;
    state.history.add('pass');
    state.turn = state.turn == 'b' ? 'w' : 'b';
    if (allowScoring && state.consecutivePasses >= 2) {
      state.scoring = true;
    }
  }

  static void toggleDeadGroup(GoState state, int idx) {
    if (!state.scoring || state.board[idx] == null) return;
    final g = groupAt(state.board, state.size, idx);
    final anyDead = g.stones.any(state.deadPoints.contains);
    if (anyDead) {
      state.deadPoints.removeAll(g.stones);
    } else {
      state.deadPoints.addAll(g.stones);
    }
  }

  /// Tromp-Taylor / Chinese area scoring.
  static GoScoreResult score(GoState state) {
    final size = state.size;
    final effective = List<String?>.from(state.board);
    for (final d in state.deadPoints) {
      effective[d] = null;
    }
    var bStones = 0, wStones = 0;
    for (final v in effective) {
      if (v == 'b') bStones++;
      if (v == 'w') wStones++;
    }
    var bTerr = 0, wTerr = 0;
    final visited = List<bool>.filled(size * size, false);
    for (var i = 0; i < effective.length; i++) {
      if (effective[i] != null || visited[i]) continue;
      final q = Queue<int>()..add(i);
      visited[i] = true;
      var area = 0;
      var touchesB = false;
      var touchesW = false;
      while (q.isNotEmpty) {
        final cur = q.removeFirst();
        area++;
        for (final n in neighbors(cur, size)) {
          final v = effective[n];
          if (v == 'b') {
            touchesB = true;
          } else if (v == 'w') {
            touchesW = true;
          } else if (!visited[n]) {
            visited[n] = true;
            q.add(n);
          }
        }
      }
      if (touchesB && !touchesW) bTerr += area;
      if (touchesW && !touchesB) wTerr += area;
    }
    return GoScoreResult(
      blackTotal: (bStones + bTerr).toDouble(),
      whiteTotal: wStones + wTerr + state.komi,
      blackStones: bStones,
      whiteStones: wStones,
      blackTerritory: bTerr,
      whiteTerritory: wTerr,
    );
  }

  static void finalizeScore(GoState state) {
    final sc = score(state);
    state.scoring = false;
    state.finished = true;
    state.winner = sc.winner;
    final name = sc.winner == 'b' ? 'Black' : 'White';
    state.resultSummary =
        '$name +${sc.margin.toStringAsFixed(1)} (B ${sc.blackTotal.toStringAsFixed(1)} – W ${sc.whiteTotal.toStringAsFixed(1)})';
  }

  static String toSgf(GoState state) {
    const sgfCols = 'abcdefghijklmnopqrs';
    final buf = StringBuffer('(;FF[4]GM[1]SZ[${state.size}]KM[${state.komi}]');
    var turn = 'B';
    for (final m in state.history) {
      if (m == 'pass') {
        buf.write(';$turn[]');
      } else {
        final idx = parseCoord(m, state.size);
        if (idx != null) {
          final r = idx ~/ state.size;
          final c = idx % state.size;
          buf.write(';$turn[${sgfCols[c]}${sgfCols[r]}]');
        }
      }
      turn = turn == 'B' ? 'W' : 'B';
    }
    buf.write(')');
    return buf.toString();
  }

  /// Heuristic + tactical rollout AI for Go (runs in an Isolate).
  static int chooseAiMove(GoState state, int level, {int? seed}) {
    final rng = math.Random(seed);
    final size = state.size;
    final side = state.turn;
    final opp = side == 'b' ? 'w' : 'b';
    final candidates = <int>[];
    for (var i = 0; i < size * size; i++) {
      if (isLegal(state, i) && !_isLikelyTrueEye(state, i, side)) {
        candidates.add(i);
      }
    }
    if (candidates.isEmpty) return -1;

    // Pass late when board is mostly filled and opponent passed.
    final emptyRatio =
        state.board.where((v) => v == null).length / (size * size);
    if (state.consecutivePasses >= 1 && emptyRatio < 0.25) {
      final sc = score(state);
      final leading =
          (side == 'b' && sc.blackTotal > sc.whiteTotal) ||
              (side == 'w' && sc.whiteTotal > sc.blackTotal);
      if (leading) return -1;
    }

    final lvl = level.clamp(1, 8);
    if (lvl == 1) {
      return candidates[rng.nextInt(candidates.length)];
    }

    final center = (size - 1) / 2.0;
    final scored = <(int idx, double val)>[];
    for (final idx in candidates) {
      final r = idx ~/ size;
      final c = idx % size;
      var val = 0.0;

      // Capture / atari bonus
      final sim = state.clone();
      final beforeCap = side == 'b' ? sim.blackCaptures : sim.whiteCaptures;
      playStone(sim, idx);
      final afterCap = side == 'b' ? sim.blackCaptures : sim.whiteCaptures;
      final captured = afterCap - beforeCap;
      val += captured * 18.0;

      final selfG = groupAt(sim.board, size, idx);
      if (selfG.liberties.length == 1) {
        val -= 14.0; // avoid self-atari
      } else if (selfG.liberties.length >= 3) {
        val += 2.2;
      }

      // Check neighbor tactics
      for (final n in neighbors(idx, size)) {
        final v = state.board[n];
        if (v == opp) {
          final og = groupAt(state.board, size, n);
          if (og.liberties.length == 1) {
            val += 12.0;
          } else if (og.liberties.length == 2) {
            val += 4.5;
          }
        } else if (v == side) {
          final fg = groupAt(state.board, size, n);
          if (fg.liberties.length == 1) val += 10.0; // save own group
        }
      }

      // Opening star-point / 3rd-4th line preference
      final edgeDist = [r, c, size - 1 - r, size - 1 - c].reduce(math.min);
      if (edgeDist == 0) {
        val -= 3.2;
      } else if (edgeDist == 2 || edgeDist == 3) {
        val += 2.6;
      } else if (edgeDist == 1) {
        val -= 0.8;
      }
      final dc = (r - center).abs() + (c - center).abs();
      val -= dc * 0.12;
      val += rng.nextDouble() * (lvl >= 6 ? 1.2 : (9 - lvl) * 0.85);
      scored.add((idx, val));
    }

    scored.sort((a, b) => b.$2.compareTo(a.$2));

    // Higher levels verify top candidates with Monte Carlo rollouts.
    final rolloutsPerMove = switch (lvl) {
      5 => 4,
      6 => 8,
      7 => 14,
      8 => 22,
      _ => 0,
    };
    if (rolloutsPerMove > 0 && scored.length > 1) {
      final topK = scored.take(math.min(8, scored.length)).toList();
      var bestIdx = topK.first.$1;
      var bestRate = -1.0;
      final maxPlayout = size == 9 ? 28 : 22;
      for (final (idx, baseScore) in topK) {
        var wins = 0;
        for (var k = 0; k < rolloutsPerMove; k++) {
          final sim = state.clone();
          playStone(sim, idx);
          for (var p = 0; p < maxPlayout; p++) {
            final opts = <int>[];
            for (var t = 0; t < 18; t++) {
              final cand = rng.nextInt(size * size);
              if (isLegal(sim, cand) && !_isLikelyTrueEye(sim, cand, sim.turn)) {
                opts.add(cand);
                if (opts.length >= 3) break;
              }
            }
            if (opts.isEmpty) {
              pass(sim, allowScoring: false);
              if (sim.consecutivePasses >= 2) break;
            } else {
              playStone(sim, opts[rng.nextInt(opts.length)]);
            }
          }
          final sc = score(sim);
          if (sc.winner == side) wins++;
        }
        final rate = wins / rolloutsPerMove + baseScore * 0.015;
        if (rate > bestRate) {
          bestRate = rate;
          bestIdx = idx;
        }
      }
      return bestIdx;
    }

    return scored.first.$1;
  }

  static bool _isLikelyTrueEye(GoState state, int idx, String side) {
    final size = state.size;
    for (final n in neighbors(idx, size)) {
      if (state.board[n] != side) return false;
    }
    return true;
  }
}
