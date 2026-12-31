import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

/// Provides initial state injected synchronously into every HTML page before
/// `theme.js` and `storage.js` run, preventing theme flash and keeping
/// WebView localStorage synchronized with Flutter's durable app storage.
typedef WebSeedProvider = Map<String, Object?> Function();

/// Lightweight in-process loopback HTTP server serving the bundled offline
/// games (`assets/web/`), including single-threaded WASM engines
/// (Stockfish 19 lite, Arimaa Sharp, Draughts Scan 3.1) and Web Workers.
///
/// Android WebView blocks `fetch(*.wasm)` and `new Worker(...)` from `file://`
/// URLs; serving over `http://127.0.0.1:<port>/` with proper MIME types
/// (`application/wasm`, `application/javascript`) makes every game work
/// 100% offline with identical engine strength and behavior to the website.
class LocalAssetServer {
  LocalAssetServer({required this.seedProvider});

  static const int _preferredPort = 17321;
  static const String _assetRoot = 'assets/web';

  final WebSeedProvider seedProvider;
  HttpServer? _server;
  int? _port;

  int get port {
    final value = _port;
    if (value == null) {
      throw StateError('LocalAssetServer has not been started yet.');
    }
    return value;
  }

  Uri get baseUri => Uri.parse('http://127.0.0.1:$port/');

  bool get isRunning => _server != null;

  Uri gameUri(String gameId, {String? query}) {
    final normalizedQuery = (query == null || query.isEmpty)
        ? ''
        : (query.startsWith('?') ? query : '?$query');
    return Uri.parse('http://127.0.0.1:$port/$gameId/$normalizedQuery');
  }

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
      final path = request.uri.path;
      final relativePath = _resolveAssetPath(path);
      if (relativePath == null) {
        request.response.statusCode = HttpStatus.forbidden;
        await request.response.close();
        return;
      }

      final assetKey = '$_assetRoot/$relativePath';
      final contentType = _mimeTypeFor(relativePath);

      if (relativePath.endsWith('.html')) {
        final rawHtml = await rootBundle.loadString(assetKey);
        final injected = _injectBridge(rawHtml);
        request.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType('text', 'html', charset: 'utf-8')
          ..headers.set('Cache-Control', 'no-store')
          ..write(injected);
        await request.response.close();
        return;
      }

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
    if (trimmed.isEmpty) {
      trimmed = 'index.html';
    } else if (trimmed.endsWith('/')) {
      trimmed = '${trimmed}index.html';
    } else if (!p.basename(trimmed).contains('.')) {
      trimmed = '$trimmed/index.html';
    }

    final normalized = p.posix.normalize(trimmed);
    if (normalized.startsWith('..') || normalized.startsWith('/')) return null;
    return normalized;
  }

  String _injectBridge(String html) {
    final seedJson = jsonEncode(seedProvider()).replaceAll('</', '<\\/');
    final snippet = '''
<link rel="stylesheet" href="/android-polish.css">
<script>window.__VAIBHAV_SEED__ = $seedJson;</script>
<script src="/android-bridge.js"></script>
''';
    final headMatch = RegExp(r'<head[^>]*>', caseSensitive: false).firstMatch(html);
    if (headMatch != null) {
      final insertAt = headMatch.end;
      return html.replaceRange(insertAt, insertAt, '\n$snippet');
    }
    return '$snippet\n$html';
  }

  ContentType _mimeTypeFor(String path) {
    final ext = p.extension(path).toLowerCase();
    return switch (ext) {
      '.html' => ContentType('text', 'html', charset: 'utf-8'),
      '.css' => ContentType('text', 'css', charset: 'utf-8'),
      '.js' || '.mjs' => ContentType('application', 'javascript', charset: 'utf-8'),
      '.json' || '.webmanifest' => ContentType('application', 'json', charset: 'utf-8'),
      '.wasm' => ContentType('application', 'wasm'),
      '.svg' => ContentType('image', 'svg+xml', charset: 'utf-8'),
      '.png' => ContentType('image', 'png'),
      '.jpg' || '.jpeg' => ContentType('image', 'jpeg'),
      '.ico' => ContentType('image', 'x-icon'),
      '.webp' => ContentType('image', 'webp'),
      '.woff2' => ContentType('font', 'woff2'),
      _ => ContentType.binary,
    };
  }
}
