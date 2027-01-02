import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vaibhav_games/src/service/local_asset_server.dart';

/// Shared loopback HTTP server serving only the 3 headless WASM AI engines.
final localAssetServerProvider = Provider<LocalAssetServer>((ref) {
  final server = LocalAssetServer();
  ref.onDispose(() {
    server.stop();
  });
  return server;
});

final localServerReadyProvider = FutureProvider<LocalAssetServer>((ref) async {
  final server = ref.watch(localAssetServerProvider);
  await server.start();
  return server;
});
