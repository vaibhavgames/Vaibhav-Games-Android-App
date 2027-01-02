import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

/// Lightweight in-process loopback HTTP server serving ONLY the headless WASM
/// AI engines (`assets/ai_host/`): Stockfish 19 lite, Arimaa `bot_sharp`, and
/// Draughts Scan 3.1.
///
/// All app UI, boards, rules, clocks, replays, themes, and 5 of the 8 AI engines
/// are 100% native Flutter/Dart.
class LocalAssetServer {
  LocalAssetServer();

  static const int _preferredPort = 17321;
  static const String _assetRoot = 'assets/ai_host';

  HttpServer? _server;
  int? _port;

  int get port {
    final value = _port;
    if (value == null) {
      throw StateError('LocalAssetServer has not been started yet.');
    }
    return value;
  }

  Uri get hostUri => Uri.parse('http://127.0.0.1:$port/');

  bool get isRunning => _server != null;

  Future<void> start() async {
    if (_server != null) return;
    try {
      _server = await HttpServer.bind(
        InternetAddress.loopbackIPv4,
        _preferredPort,
      );
    } on SocketException {
      _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    }
    _port = _server!.port;
    _server!.listen(_handleRequest, onError: (Object error) {
      debugPrint('LocalAssetServer error: $error');
    });
  }

  Future<void> stop() async {
    final server = _server;
    _server = null;
    _port = null;
    await server?.close(force: true);
  }

  Future<void> _handleRequest(HttpRequest request) async {
    try {
      final relativePath = _resolveAssetPath(request.uri.path);
      if (relativePath == null) {
        request.response.statusCode = HttpStatus.forbidden;
        await request.response.close();
        return;
      }

      final assetKey = '$_assetRoot/$relativePath';
      final contentType = _mimeTypeFor(relativePath);
      final data = await rootBundle.load(assetKey);
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );

      request.response
        ..statusCode = HttpStatus.ok
        ..headers.contentType = contentType
        ..headers.set('Access-Control-Allow-Origin', 'http://127.0.0.1:$port')
        ..headers.set(
          'Cache-Control',
          relativePath.endsWith('.wasm')
              ? 'public, max-age=86400'
              : 'no-cache',
        )
        ..add(bytes);
      await request.response.close();
    } on FlutterError {
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
    } catch (error) {
      debugPrint('LocalAssetServer failed for ${request.uri}: $error');
      request.response.statusCode = HttpStatus.internalServerError;
      await request.response.close();
    }
  }

  String? _resolveAssetPath(String urlPath) {
    final decoded = Uri.decodeComponent(urlPath);
    if (decoded.contains('..')) return null;

    var trimmed = decoded.startsWith('/') ? decoded.substring(1) : decoded;
    if (trimmed.isEmpty || trimmed.endsWith('/')) {
      trimmed = '${trimmed}index.html';
    }
    final normalized = p.posix.normalize(trimmed);
    if (normalized.startsWith('..') || normalized.startsWith('/')) return null;
    return normalized;
  }

  ContentType _mimeTypeFor(String path) {
    final ext = p.extension(path).toLowerCase();
    return switch (ext) {
      '.html' => ContentType('text', 'html', charset: 'utf-8'),
      '.js' || '.mjs' =>
        ContentType('application', 'javascript', charset: 'utf-8'),
      '.wasm' => ContentType('application', 'wasm'),
      _ => ContentType.binary,
    };
  }
}
