import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/constants.dart';
import 'package:vaibhav_games/src/service/local_server_provider.dart';
import 'package:vaibhav_games/src/service/settings_repository.dart';
import 'package:vaibhav_games/src/service/wasm_ai_service.dart';
import 'package:vaibhav_games/src/tab_scaffold.dart';
import 'package:vaibhav_games/src/theme.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Top-level app widget modeled after `lichess-org/mobile/lib/src/app.dart`.
class VaibhavGamesApp extends ConsumerStatefulWidget {
  const VaibhavGamesApp({super.key});

  @override
  ConsumerState<VaibhavGamesApp> createState() => _VaibhavGamesAppState();
}

class _VaibhavGamesAppState extends ConsumerState<VaibhavGamesApp> {
  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    // Warm up the headless loopback server serving only WASM AI engines.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(localServerReadyProvider);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appSettingsProvider);
    final aiService = ref.watch(wasmAiServiceProvider);

    return MaterialApp(
      title: kAppName,
      debugShowCheckedModeBanner: false,
      theme: VaibhavTheme.light(),
      darkTheme: VaibhavTheme.dark(pureBlack: settings.pureBlackDark),
      themeMode: settings.themeMode,
      builder: (context, child) {
        return Stack(
          children: [
            ?child,
            // Headless 1x1 WebView host mounted only when a WASM engine is requested.
            Positioned(
              left: 0,
              top: 0,
              width: 1,
              height: 1,
              child: IgnorePointer(
                child: Opacity(
                  opacity: 0.001,
                  child: ValueListenableBuilder<WebViewController?>(
                    valueListenable: aiService.controllerNotifier,
                    builder: (_, controller, _) {
                      if (controller == null) return const SizedBox.shrink();
                      return WebViewWidget(controller: controller);
                    },
                  ),
                ),
              ),
            ),
          ],
        );
      },
      home: const MainTabScaffold(),
    );
  }
}
