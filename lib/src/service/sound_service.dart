import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vaibhav_games/src/service/settings_repository.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';

enum GameSoundType {
  move,
  capture,
  check,
  castle,
  drop,
  promote,
  start,
  win,
  loss,
  draw,
  lowTime,
  tap,
}

/// Offline PCM sound synthesizer matching `vaibhavgames.github.io/sounds.js`
/// with Standard, Wood, and Minimal packs. Zero audio asset files or third-party
/// plugin dependencies required.
class SoundService {
  SoundService();

  static const _channel = MethodChannel('vaibhav_games/audio');
  static const int _sampleRate = 22050;
  final Map<String, Uint8List> _cache = {};

  Future<void> play(
    GameSoundType type, {
    required VaibhavSoundPack pack,
    required bool enabled,
  }) async {
    if (!enabled) return;
    final key = '${pack.id}:${type.name}';
    final pcm = _cache.putIfAbsent(key, () => _synthesize(type, pack));
    try {
      await _channel.invokeMethod<void>('playPcm', {
        'pcm': pcm,
        'sampleRate': _sampleRate,
      });
    } catch (_) {
      // Ignore in widget tests or platforms without audio channel.
    }
  }

  Uint8List _synthesize(GameSoundType type, VaibhavSoundPack pack) {
    final minimal = pack == VaibhavSoundPack.minimal;
    final wood = pack == VaibhavSoundPack.wood;
    final vol = minimal ? 0.28 : (wood ? 0.55 : 0.45);
    final bodyBase = wood ? 155.0 : (minimal ? 320.0 : 210.0);

    switch (type) {
      case GameSoundType.move:
      case GameSoundType.drop:
        return _mix([
          _tap(0, minimal ? 0.04 : 0.055, bodyBase, bodyBase * 0.44, vol,
              minimal: minimal, noiseAmt: wood ? 0.55 : 0.35),
        ], 0.08);
      case GameSoundType.tap:
        return _mix([
          _tone(0, 0.032, 420, 260, vol * 0.45),
        ], 0.05);
      case GameSoundType.capture:
        return _mix([
          _tap(0, 0.075, bodyBase * 0.85, bodyBase * 0.32, vol * 1.15,
              minimal: minimal, noiseAmt: wood ? 0.72 : 0.52),
          _tone(0.018, 0.06, 130, 58, vol * 0.4),
        ], 0.11);
      case GameSoundType.castle:
        return _mix([
          _tap(0, 0.05, bodyBase, bodyBase * 0.45, vol * 0.9,
              minimal: minimal, noiseAmt: 0.35),
          _tap(0.085, 0.055, bodyBase * 1.08, bodyBase * 0.42, vol,
              minimal: minimal, noiseAmt: 0.38),
        ], 0.17);
      case GameSoundType.check:
        return _mix([
          _tap(0, 0.045, bodyBase, bodyBase * 0.5, vol * 0.7,
              minimal: minimal, noiseAmt: 0.25),
          _tone(0.01, 0.14, minimal ? 680 : 880, minimal ? 520 : 660, vol * 0.45),
        ], 0.18);
      case GameSoundType.promote:
        return _mix([
          _tone(0, 0.08, 440, 554, vol * 0.42),
          _tone(0.07, 0.12, 587, 880, vol * 0.48),
        ], 0.22);
      case GameSoundType.start:
        return _mix([
          _tone(0, 0.09, 392, 392, vol * 0.35),
          _tone(0.07, 0.14, 523.25, 523.25, vol * 0.4),
        ], 0.24);
      case GameSoundType.win:
        return _mix([
          _tone(0, 0.11, 523.25, 523.25, vol * 0.42),
          _tone(0.09, 0.11, 659.25, 659.25, vol * 0.44),
          _tone(0.18, 0.22, 783.99, 783.99, vol * 0.48),
        ], 0.44);
      case GameSoundType.loss:
        return _mix([
          _tone(0, 0.14, 392, 349.23, vol * 0.4),
          _tone(0.12, 0.24, 329.63, 246.94, vol * 0.42),
        ], 0.40);
      case GameSoundType.draw:
        return _mix([
          _tone(0, 0.12, 440, 440, vol * 0.36),
          _tone(0.11, 0.18, 440, 440, vol * 0.32),
        ], 0.32);
      case GameSoundType.lowTime:
        return _mix([
          _tone(0, 0.055, 920, 740, vol * 0.32),
        ], 0.07);
    }
  }

  _Segment _tone(
    double start,
    double dur,
    double f0,
    double f1,
    double amp,
  ) {
    return _Segment(
      start: start,
      dur: dur,
      sample: (t, prog) {
        final freq = f0 * math.pow(math.max(0.05, f1 / f0), prog);
        final env = math.min(1.0, prog / 0.08) * math.exp(-prog * 4.2);
        return math.sin(2 * math.pi * freq * t) * env * amp;
      },
    );
  }

  _Segment _tap(
    double start,
    double dur,
    double f0,
    double f1,
    double amp, {
    required bool minimal,
    required double noiseAmt,
  }) {
    var seed = 0x13579bdf;
    return _Segment(
      start: start,
      dur: dur,
      sample: (t, prog) {
        final freq = f0 * math.pow(math.max(0.1, f1 / f0), prog);
        final env = math.min(1.0, prog / 0.06) * math.exp(-prog * 6.0);
        final body = math.sin(2 * math.pi * freq * t) * env;
        if (minimal) return body * amp;
        seed = (seed * 1664525 + 1013904223) & 0xffffffff;
        final white = (seed / 0xffffffff) * 2.0 - 1.0;
        final clickEnv = math.exp(-prog * 14.0);
        return (body * (1.0 - noiseAmt * 0.45) + white * clickEnv * noiseAmt) *
            amp;
      },
    );
  }

  Uint8List _mix(List<_Segment> segments, double totalSec) {
    final count = (_sampleRate * totalSec).round();
    final bytes = ByteData(count * 2);
    for (var i = 0; i < count; i++) {
      final t = i / _sampleRate;
      var sum = 0.0;
      for (final seg in segments) {
        final dt = t - seg.start;
        if (dt >= 0 && dt < seg.dur) {
          sum += seg.sample(dt, dt / seg.dur);
        }
      }
      final clamped = sum.clamp(-1.0, 1.0);
      bytes.setInt16(i * 2, (clamped * 32767).round(), Endian.little);
    }
    return bytes.buffer.asUint8List();
  }
}

class _Segment {
  const _Segment({
    required this.start,
    required this.dur,
    required this.sample,
  });

  final double start;
  final double dur;
  final double Function(double t, double progress) sample;
}

final soundServiceProvider = Provider<SoundService>((ref) => SoundService());

extension SoundRefX on WidgetRef {
  void playGameSound(GameSoundType type) {
    final settings = read(appSettingsProvider);
    read(soundServiceProvider).play(
      type,
      pack: settings.soundPack,
      enabled: settings.soundEnabled,
    );
  }
}
