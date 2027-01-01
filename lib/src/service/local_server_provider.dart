import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vaibhav_games/src/service/arcade_repository.dart';
import 'package:vaibhav_games/src/service/local_asset_server.dart';
import 'package:vaibhav_games/src/service/settings_repository.dart';

/// Shared loopback HTTP server serving bundled offline games & WASM engines.
final localAssetServerProvider = Provider<LocalAssetServer>((ref) {
  final server = LocalAssetServer(
    seedProvider: () {
      final settings = ref.read(appSettingsProvider);
      final store = ref.read(arcadeStoreProvider);
      final brightness =
          PlatformDispatcher.instance.platformBrightness;
      return <String, Object?>{
        'storeJson': store.rawJson,
        'uiTheme': settings.webUiThemeFor(brightness),
        'boardTheme': settings.boardTheme.id,
        'soundPack': settings.soundPack.id,
        'pieceThemes': settings.pieceThemes,
        'compactChrome': settings.compactWebChrome,
      };
    },
  );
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
