import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/service/local_server_provider.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Headless RPC bridge to the 3 optional WASM game engines:
/// Stockfish 19 (Chess), `bot_sharp` (Arimaa), and Scan 3.1 (Draughts).
///
/// Every call has a strict timeout and safely returns `null` when unavailable
/// (e.g., in tests or while loading) so each game seamlessly falls back to its
/// native Dart AI engine.
class WasmAiService {
  WasmAiService(this._ref);

  final Ref _ref;
  WebViewController? _controller;
  final ValueNotifier<WebViewController?> controllerNotifier =
      ValueNotifier<WebViewController?>(null);
  Completer<void>? _readyCompleter;
  bool _initialized = false;
  bool _disposed = false;
  int _seq = 0;
  final Map<int, Completer<Object?>> _pending = {};

  Future<void> _ensureBoot() async {
    if (_disposed) throw StateError('WasmAiService disposed');
    if (_readyCompleter != null && _readyCompleter!.isCompleted) return;
    if (_initialized) {
      await _readyCompleter?.future.timeout(const Duration(seconds: 6));
      return;
    }
    _initialized = true;
    _readyCompleter = Completer<void>();

    try {
      final server = await _ref.read(localServerReadyProvider.future);
      if (_disposed) return;
      final controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.transparent)
        ..addJavaScriptChannel(
          'VaibhavAi',
          onMessageReceived: _onMessage,
        )
        ..setNavigationDelegate(
          NavigationDelegate(
            onWebResourceError: (err) {
              if (err.isForMainFrame == true &&
                  _readyCompleter != null &&
                  !_readyCompleter!.isCompleted) {
                _readyCompleter!.completeError(StateError(err.description));
              }
            },
          ),
        );
      _controller = controller;
      controllerNotifier.value = controller;
      await controller.loadRequest(server.hostUri);
      await _readyCompleter!.future.timeout(const Duration(seconds: 8));
    } catch (err) {
      if (_readyCompleter != null && !_readyCompleter!.isCompleted) {
        _readyCompleter!.completeError(err);
      }
      _initialized = false;
      rethrow;
    }
  }

  void _onMessage(JavaScriptMessage message) {
    try {
      final decoded = jsonDecode(message.message);
      if (decoded is! Map<String, dynamic>) return;
      if (decoded['ready'] == true) {
        if (_readyCompleter != null && !_readyCompleter!.isCompleted) {
          _readyCompleter!.complete();
        }
        return;
      }
      final id = (decoded['id'] as num?)?.toInt();
      if (id == null) return;
      final completer = _pending.remove(id);
      if (completer == null || completer.isCompleted) return;
      if (decoded['ok'] == true) {
        completer.complete(decoded['result']);
      } else {
        completer.completeError(
          StateError(decoded['error']?.toString() ?? 'WASM AI error'),
        );
      }
    } catch (_) {}
  }

  Future<Object?> _call(
    String engine,
    String cmd,
    Map<String, Object?> payload, {
    Duration timeout = const Duration(seconds: 10),
  }) async {
    try {
      await _ensureBoot();
      final controller = _controller;
      if (controller == null) return null;
      final id = ++_seq;
      final completer = Completer<Object?>();
      _pending[id] = completer;
      final js =
          'window.__vaibhavAi && window.__vaibhavAi.call($id, ${jsonEncode(engine)}, ${jsonEncode(cmd)}, ${jsonEncode(payload)});';
      await controller.runJavaScript(js);
      return await completer.future.timeout(timeout);
    } catch (_) {
      return null;
    }
  }

  Future<String?> chessBestMove(String fen, int level) async {
    final res = await _call(
      'chess',
      'bestmove',
      {'fen': fen, 'level': level},
      timeout: const Duration(seconds: 12),
    );
    return res is String && res.isNotEmpty ? res : null;
  }

  Future<String?> arimaaSetup(
    String boardStr,
    int pla,
    int mode,
    int seed,
  ) async {
    final res = await _call(
      'arimaa',
      'setup',
      {'boardStr': boardStr, 'pla': pla, 'mode': mode, 'seed': seed},
      timeout: const Duration(seconds: 8),
    );
    return res is String && res.isNotEmpty ? res : null;
  }

  Future<String?> arimaaSearch({
    required String boardStr,
    required int pla,
    required int turnNumber,
    required int maxDepth,
    required double maxTime,
    required int randDelta,
    required int seed,
  }) async {
    final res = await _call(
      'arimaa',
      'search',
      {
        'boardStr': boardStr,
        'pla': pla,
        'turnNumber': turnNumber,
        'maxDepth': maxDepth,
        'maxTime': maxTime,
        'randDelta': randDelta,
        'seed': seed,
      },
      timeout: const Duration(seconds: 12),
    );
    return res is String && res.isNotEmpty ? res : null;
  }

  Future<String?> draughtsSearch({
    required String hubPos,
    required int depth,
    required double time,
  }) async {
    final res = await _call(
      'draughts',
      'search',
      {'hubPos': hubPos, 'depth': depth, 'time': time},
      timeout: const Duration(seconds: 10),
    );
    return res is String && res.isNotEmpty ? res : null;
  }

  void dispose() {
    _disposed = true;
    for (final c in _pending.values) {
      if (!c.isCompleted) c.complete(null);
    }
    _pending.clear();
    controllerNotifier.dispose();
  }
}

final wasmAiServiceProvider = Provider<WasmAiService>((ref) {
  final service = WasmAiService(ref);
  ref.onDispose(service.dispose);
  return service;
});
