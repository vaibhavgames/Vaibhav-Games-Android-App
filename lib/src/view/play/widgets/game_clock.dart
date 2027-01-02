import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/styles/styles.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';

/// Offline Fisher-increment game clock matching `assets/web/clock.js`.
class GameClockController extends ChangeNotifier {
  GameClockController({
    String timeControl = 'off',
    required this.onFlag,
    this.onLowTimeTick,
  }) : _timeControl = _normalize(timeControl) {
    _resetFromControl();
  }

  final void Function(String side) onFlag;
  final void Function()? onLowTimeTick;

  String _timeControl;
  int _incMs = 0;
  int _side1Ms = 0; // white / black(go/othello/shogi) / red(c4) / gold(arimaa)
  int _side2Ms = 0;
  String? _activeSide;
  String _side1Key = 'w';
  String _side2Key = 'b';
  DateTime? _lastTick;
  Timer? _timer;
  bool _flagged = false;
  int _lastLowSec = -1;

  static String _normalize(String? value) {
    const valid = {'off', '3+2', '5+0', '10+5'};
    if (value != null && valid.contains(value)) return value;
    return 'off';
  }

  String get timeControl => _timeControl;
  bool get isEnabled => _timeControl != 'off';
  String? get activeSide => _activeSide;
  bool get isFlagged => _flagged;

  int msFor(String side) => side == _side1Key ? _side1Ms : _side2Ms;

  void configure({
    required String timeControl,
    String side1Key = 'w',
    String side2Key = 'b',
  }) {
    _side1Key = side1Key;
    _side2Key = side2Key;
    _timeControl = _normalize(timeControl);
    _resetFromControl();
    notifyListeners();
  }

  void _resetFromControl() {
    stop();
    _flagged = false;
    _lastLowSec = -1;
    switch (_timeControl) {
      case '3+2':
        _side1Ms = 180000;
        _side2Ms = 180000;
        _incMs = 2000;
      case '5+0':
        _side1Ms = 300000;
        _side2Ms = 300000;
        _incMs = 0;
      case '10+5':
        _side1Ms = 600000;
        _side2Ms = 600000;
        _incMs = 5000;
      default:
        _side1Ms = 0;
        _side2Ms = 0;
        _incMs = 0;
    }
  }

  void startTurn(String side, {bool grantIncrementToPrevious = false}) {
    if (!isEnabled || _flagged) return;
    if (grantIncrementToPrevious && _activeSide != null && _activeSide != side) {
      if (_activeSide == _side1Key) {
        _side1Ms += _incMs;
      } else if (_activeSide == _side2Key) {
        _side2Ms += _incMs;
      }
    }
    _activeSide = side;
    _lastTick = DateTime.now();
    _timer ??= Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
    notifyListeners();
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _activeSide = null;
    _lastTick = null;
  }

  void _tick() {
    if (!isEnabled || _activeSide == null || _flagged) return;
    final now = DateTime.now();
    final elapsed = now.difference(_lastTick ?? now).inMilliseconds;
    _lastTick = now;
    if (elapsed <= 0) return;

    if (_activeSide == _side1Key) {
      _side1Ms = (_side1Ms - elapsed).clamp(0, 86400000);
      _checkLow(_side1Ms);
      if (_side1Ms == 0) {
        _flagged = true;
        final loser = _side1Key;
        stop();
        notifyListeners();
        onFlag(loser);
        return;
      }
    } else {
      _side2Ms = (_side2Ms - elapsed).clamp(0, 86400000);
      _checkLow(_side2Ms);
      if (_side2Ms == 0) {
        _flagged = true;
        final loser = _side2Key;
        stop();
        notifyListeners();
        onFlag(loser);
        return;
      }
    }
    notifyListeners();
  }

  void _checkLow(int ms) {
    if (ms > 0 && ms <= 10000) {
      final sec = (ms / 1000).ceil();
      if (sec != _lastLowSec) {
        _lastLowSec = sec;
        onLowTimeTick?.call();
      }
    }
  }

  Map<String, dynamic> serialize() => {
        'timeControl': _timeControl,
        'side1Key': _side1Key,
        'side2Key': _side2Key,
        'side1Ms': _side1Ms,
        'side2Ms': _side2Ms,
      };

  void restore(Map<String, dynamic>? raw) {
    if (raw == null) return;
    final tc = raw['timeControl']?.toString();
    if (tc != null) _timeControl = _normalize(tc);
    _side1Ms = (raw['side1Ms'] as num?)?.toInt() ?? _side1Ms;
    _side2Ms = (raw['side2Ms'] as num?)?.toInt() ?? _side2Ms;
    notifyListeners();
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}

/// Crisp Lichess-style tabular clock pill.
class GameClockBadge extends StatelessWidget {
  const GameClockBadge({
    super.key,
    required this.ms,
    required this.isActive,
    required this.isEnabled,
  });

  final int ms;
  final bool isActive;
  final bool isEnabled;

  String _format(int totalMs) {
    final safe = totalMs < 0 ? 0 : totalMs;
    final secs = safe ~/ 1000;
    final m = secs ~/ 60;
    final s = secs % 60;
    if (safe < 20000 && isActive) {
      final tenths = (safe % 1000) ~/ 100;
      return '$m:${s.toString().padLeft(2, '0')}.$tenths';
    }
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    if (!isEnabled) return const SizedBox.shrink();
    final palette = context.palette;
    final isLow = ms < 20000;
    final bg = isActive
        ? (isLow ? palette.red : palette.textStrong)
        : palette.surfaceDeep;
    final fg = isActive
        ? (isLow ? Colors.white : palette.bg)
        : (isLow ? palette.red : palette.textMuted);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isActive ? Colors.transparent : palette.borderSubtle,
        ),
      ),
      child: Text(
        _format(ms),
        style: Styles.tabular.copyWith(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: fg,
        ),
      ),
    );
  }
}
