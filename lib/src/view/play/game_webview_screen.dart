import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/model/app_settings.dart';
import 'package:vaibhav_games/src/model/game_launch_config.dart';
import 'package:vaibhav_games/src/model/game_meta.dart';
import 'package:vaibhav_games/src/service/arcade_repository.dart';
import 'package:vaibhav_games/src/service/local_server_provider.dart';
import 'package:vaibhav_games/src/service/settings_repository.dart';
import 'package:vaibhav_games/src/service/share_service.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';
import 'package:vaibhav_games/src/widgets/game_icon.dart';
import 'package:vaibhav_games/src/widgets/haptics.dart';
import 'package:vaibhav_games/src/widgets/mini_board_preview.dart';
import 'package:vaibhav_games/src/widgets/quick_launch_sheet.dart';
import 'package:vaibhav_games/src/widgets/rating_badge.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

/// Opens a game full-screen using the bundled offline engine host.
Future<void> openGameScreen(
  BuildContext context,
  WidgetRef ref,
  GameLaunchConfig config,
) async {
  if (config.hasPreferenceOverrides) {
    await ref.read(arcadeStoreProvider.notifier).applyLaunchConfig(config);
  }
  if (!context.mounted) return;
  await Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute(
      builder: (_) => GameWebViewScreen(initialConfig: config),
    ),
  );
}

class GameWebViewScreen extends ConsumerStatefulWidget {
  const GameWebViewScreen({super.key, required this.initialConfig});

  final GameLaunchConfig initialConfig;

  @override
  ConsumerState<GameWebViewScreen> createState() => _GameWebViewScreenState();
}

class _GameWebViewScreenState extends ConsumerState<GameWebViewScreen> {
  WebViewController? _controller;
  late String _currentGameId;
  bool _isLoading = true;
  double _progress = 0;
  String? _errorMessage;
  bool _wakelockActive = false;
  bool _zenMode = false;

  GameMeta get _game => findGameMeta(_currentGameId) ?? kAllGames.first;

  @override
  void initState() {
    super.initState();
    _currentGameId = widget.initialConfig.gameId;
    _applyWakelock(ref.read(appSettingsProvider).keepScreenOn);
    _initServerAndWebView(widget.initialConfig);
  }

  @override
  void dispose() {
    if (_wakelockActive) {
      WakelockPlus.disable();
    }
    if (_zenMode) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    super.dispose();
  }

  void _toggleZenMode() {
    AppHaptics.selection(ref);
    setState(() => _zenMode = !_zenMode);
    if (_zenMode) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  Future<void> _applyWakelock(bool enabled) async {
    try {
      if (enabled) {
        await WakelockPlus.enable();
        _wakelockActive = true;
      } else if (_wakelockActive) {
        await WakelockPlus.disable();
        _wakelockActive = false;
      }
    } catch (_) {
      // Ignore wakelock platform errors in tests or unsupported environments.
    }
  }

  Future<void> _initServerAndWebView(GameLaunchConfig config) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _progress = 0;
    });

    try {
      final server = await ref.read(localServerReadyProvider.future);
      final targetUri = server.gameUri(
        config.gameId,
        query: config.toQueryString(),
      );

      final settings = ref.read(appSettingsProvider);
      final isLight = mounted
          ? settings.webUiThemeFor(MediaQuery.platformBrightnessOf(context)) ==
              'light'
          : settings.themeMode == ThemeMode.light;
      final bg = isLight
          ? VaibhavColors.lightBg
          : (settings.pureBlackDark
              ? VaibhavColors.amoledBg
              : VaibhavColors.darkBg);

      final controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(bg)
        ..addJavaScriptChannel(
          'VaibhavAndroid',
          onMessageReceived: _handleBridgeMessage,
        )
        ..setNavigationDelegate(
          NavigationDelegate(
            onProgress: (p) {
              if (!mounted) return;
              setState(() => _progress = p / 100.0);
            },
            onPageStarted: (_) {
              if (!mounted) return;
              setState(() {
                _isLoading = true;
                _errorMessage = null;
              });
            },
            onPageFinished: (_) {
              if (!mounted) return;
              setState(() => _isLoading = false);
              _pushSettingsToWebView(ref.read(appSettingsProvider));
            },
            onWebResourceError: (error) {
              if (error.isForMainFrame == true && mounted) {
                setState(() {
                  _isLoading = false;
                  _errorMessage =
                      'Failed to load ${_game.name}: ${error.description}';
                });
              }
            },
            onNavigationRequest: (request) {
              final uri = Uri.tryParse(request.url);
              if (uri == null) return NavigationDecision.prevent;
              if (uri.host == '127.0.0.1' && uri.port == server.port) {
                return NavigationDecision.navigate;
              }
              if (uri.scheme == 'http' || uri.scheme == 'https') {
                ShareService.openExternalUrl(request.url);
                return NavigationDecision.prevent;
              }
              return NavigationDecision.navigate;
            },
          ),
        );

      final platform = controller.platform;
      if (platform is AndroidWebViewController) {
        await platform.setMediaPlaybackRequiresUserGesture(false);
        await platform.setOnShowFileSelector(_handleAndroidFileSelector);
      }

      if (!mounted) return;
      _controller = controller;
      await controller.loadRequest(targetUri);
      if (mounted) setState(() {});
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Could not start offline game engine: $error';
      });
    }
  }

  Future<List<String>> _handleAndroidFileSelector(
    FileSelectorParams params,
  ) async {
    try {
      final files = await FilePicker.pickFiles(
        dialogTitle: 'Select Vaibhav Games backup JSON',
        type: FileType.custom,
        allowedExtensions: const ['json'],
      );
      if (files.isEmpty) return const [];
      final path = files.first.path;
      if (path != null && File(path).existsSync()) {
        return [Uri.file(path).toString()];
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  Future<void> _handleBridgeMessage(JavaScriptMessage message) async {
    Map<String, dynamic> payload;
    try {
      final decoded = jsonDecode(message.message);
      if (decoded is! Map<String, dynamic>) return;
      payload = decoded;
    } catch (_) {
      return;
    }

    final type = payload['type']?.toString();
    switch (type) {
      case 'store_updated':
        final storeJson = payload['storeJson']?.toString();
        if (storeJson != null && storeJson.isNotEmpty) {
          await ref.read(arcadeStoreProvider.notifier).replaceFromWeb(storeJson);
        }
      case 'theme_updated':
        await ref.read(appSettingsProvider.notifier).syncThemeFromWeb(
              payload['uiTheme']?.toString(),
              payload['boardTheme']?.toString(),
              soundPackId: payload['soundPack']?.toString(),
              pieceThemesJson: payload['pieceThemesJson']?.toString(),
            );
      case 'copy_text':
        final text = payload['text']?.toString() ?? '';
        if (mounted) {
          await ShareService.copyText(
            context,
            text,
            message: 'Copied to clipboard',
            haptics: ref.read(appSettingsProvider).hapticsEnabled,
          );
        }
      case 'download_file':
        final filename = payload['filename']?.toString() ??
            'vaibhav-games-backup.json';
        final content = payload['content']?.toString() ?? '';
        if (content.isNotEmpty) {
          await ShareService.shareJsonFile(
            filename: filename,
            content: content,
            subject: 'Vaibhav Games Backup',
          );
        }
      case 'open_url':
        final url = payload['url']?.toString();
        if (url != null && url.isNotEmpty) {
          await ShareService.openExternalUrl(url);
        }
      case 'go_home':
        if (mounted) {
          Navigator.of(context).maybePop();
        }
      case 'open_game':
        final targetId = payload['gameId']?.toString();
        final query = payload['query']?.toString();
        if (targetId != null && findGameMeta(targetId) != null) {
          await _navigateToGame(targetId, query: query);
        }
      case 'haptic':
        if (ref.read(appSettingsProvider).hapticsEnabled) {
          HapticFeedback.selectionClick();
        }
      case 'page_ready':
        if (mounted) {
          setState(() => _isLoading = false);
          _pushSettingsToWebView(ref.read(appSettingsProvider));
        }
    }
  }

  Future<void> _navigateToGame(String gameId, {String? query}) async {
    final controller = _controller;
    if (controller == null) return;
    final server = await ref.read(localServerReadyProvider.future);
    final uri = server.gameUri(gameId, query: query);
    if (mounted) {
      setState(() {
        _currentGameId = gameId;
        _isLoading = true;
        _errorMessage = null;
      });
    }
    await controller.loadRequest(uri);
  }

  Future<void> _launchNewConfiguredGame() async {
    final store = ref.read(arcadeStoreProvider);
    final config = await showQuickLaunchSheet(
      context,
      game: _game,
      store: store,
    );
    if (config == null || !mounted) return;
    if (config.hasPreferenceOverrides) {
      await ref.read(arcadeStoreProvider.notifier).applyLaunchConfig(config);
    }
    await _navigateToGame(config.gameId, query: config.toQueryString());
  }

  void _pushSettingsToWebView(AppSettings next) {
    final controller = _controller;
    if (controller == null || !mounted) return;
    final brightness = MediaQuery.platformBrightnessOf(context);
    final uiTheme = next.webUiThemeFor(brightness);
    final isLight = uiTheme == 'light';
    final bg = isLight
        ? VaibhavColors.lightBg
        : (next.pureBlackDark ? VaibhavColors.amoledBg : VaibhavColors.darkBg);
    controller.setBackgroundColor(bg);
    final js = '''
if (window.__vaibhavAndroid) {
  window.__vaibhavAndroid.applyTheme(${jsonEncode(uiTheme)}, ${jsonEncode(next.boardTheme.id)});
  window.__vaibhavAndroid.applySound(${next.soundEnabled});
  window.__vaibhavAndroid.applySoundPack(${jsonEncode(next.soundPack.id)});
  window.__vaibhavAndroid.applyPieceThemes(${jsonEncode(next.pieceThemes)});
  window.__vaibhavAndroid.setCompactChrome(${next.compactWebChrome});
}
''';
    controller.runJavaScript(js);
    _applyWakelock(next.keepScreenOn);
  }

  Future<void> _showGameSwitcherSheet() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return Consumer(
          builder: (context, ref, _) {
            final palette = context.palette;
            final store = ref.watch(arcadeStoreProvider);
            return SafeArea(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.72,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                      child: Text(
                        'Switch game',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: palette.textStrong,
                        ),
                      ),
                    ),
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                        itemCount: kAllGames.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (context, index) {
                          final g = kAllGames[index];
                          final selected = g.id == _currentGameId;
                          final stats = store.statsFor(g.id);
                          final hasActive = store.activeGames.containsKey(g.id);
                          return Material(
                            color: selected
                                ? palette.accent.withValues(alpha: 0.14)
                                : palette.surfaceElevated,
                            borderRadius: BorderRadius.circular(12),
                            clipBehavior: Clip.antiAlias,
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 2,
                              ),
                              leading: GameIcon(game: g, size: 36),
                              title: Row(
                                children: [
                                  Text(
                                    g.name,
                                    style: TextStyle(
                                      fontWeight: selected
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color: palette.textStrong,
                                    ),
                                  ),
                                  if (hasActive && !selected) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      width: 7,
                                      height: 7,
                                      decoration: BoxDecoration(
                                        color: palette.accent,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              subtitle: Text(
                                g.engineName,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: palette.textMuted,
                                ),
                              ),
                              trailing: selected
                                  ? Icon(
                                      Icons.check_rounded,
                                      color: palette.accent,
                                    )
                                  : RatingBadge(
                                      rating: stats.rating.rating,
                                      rd: stats.rating.rd,
                                      compact: true,
                                    ),
                              onTap: () {
                                AppHaptics.selection(ref);
                                Navigator.of(context).pop(g.id);
                              },
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    if (picked != null && picked != _currentGameId) {
      await _navigateToGame(picked);
    }
  }

  Future<void> _showGameMenuSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return Consumer(
          builder: (context, ref, _) {
            final palette = context.palette;
            final settings = ref.watch(appSettingsProvider);
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ListTile(
                      leading: const Icon(Icons.add_circle_outline_rounded),
                      title: Text('New ${_game.shortName} game'),
                      subtitle: const Text('Configure mode, AI level & clock'),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _launchNewConfiguredGame();
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.swap_horiz_rounded),
                      title: const Text('Switch game'),
                      subtitle: const Text('Jump to any of the 8 offline games'),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _showGameSwitcherSheet();
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.palette_outlined),
                      title: const Text('Appearance & board'),
                      subtitle: Text(
                        '${settings.boardTheme.label} board • ${settings.soundPack.label} sounds',
                      ),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _showQuickThemeSheet();
                      },
                    ),
                    ListTile(
                      leading: Icon(
                        _zenMode
                            ? Icons.fullscreen_exit_rounded
                            : Icons.fullscreen_rounded,
                      ),
                      title: Text(
                        _zenMode ? 'Exit focus mode' : 'Focus mode',
                      ),
                      subtitle: const Text('Hide app bar for maximum board space'),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _toggleZenMode();
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.refresh_rounded),
                      title: const Text('Reload board'),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _controller?.reload();
                      },
                    ),
                    Divider(color: palette.borderSubtle),
                    ListTile(
                      leading: const Icon(Icons.arrow_back_rounded),
                      title: const Text('Back to lobby'),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        Navigator.of(context).maybePop();
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showQuickThemeSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return Consumer(
          builder: (context, ref, _) {
            final current = ref.watch(appSettingsProvider);
            final palette = context.palette;
            final gameMeta = _game;
            final activePieceTheme = current.pieceThemeFor(gameMeta.id);

            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Appearance',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: palette.textStrong,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<ThemeMode>(
                      segments: const [
                        ButtonSegment(
                          value: ThemeMode.dark,
                          icon: Icon(Icons.dark_mode_rounded, size: 17),
                          label: Text('Dark'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.light,
                          icon: Icon(Icons.light_mode_rounded, size: 17),
                          label: Text('Light'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.system,
                          icon: Icon(Icons.brightness_auto_rounded, size: 17),
                          label: Text('System'),
                        ),
                      ],
                      selected: {current.themeMode},
                      onSelectionChanged: (val) {
                        AppHaptics.selection(ref);
                        ref
                            .read(appSettingsProvider.notifier)
                            .setThemeMode(val.first);
                      },
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Sound pack',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: palette.textMuted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<VaibhavSoundPack>(
                      segments: [
                        for (final pack in VaibhavSoundPack.values)
                          ButtonSegment(
                            value: pack,
                            label: Text(pack.label),
                          ),
                      ],
                      selected: {current.soundPack},
                      onSelectionChanged: (val) {
                        AppHaptics.selection(ref);
                        ref
                            .read(appSettingsProvider.notifier)
                            .setSoundPack(val.first);
                      },
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Board theme',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: palette.textMuted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final theme in VaibhavBoardTheme.values)
                          InkWell(
                            onTap: () {
                              AppHaptics.selection(ref);
                              ref
                                  .read(appSettingsProvider.notifier)
                                  .setBoardTheme(theme);
                            },
                            borderRadius: BorderRadius.circular(10),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 140),
                              padding: const EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                color: current.boardTheme == theme
                                    ? palette.accent.withValues(alpha: 0.16)
                                    : palette.surfaceDeep,
                                border: Border.all(
                                  color: current.boardTheme == theme
                                      ? palette.accent
                                      : Colors.transparent,
                                  width: 1.8,
                                ),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  MiniBoardPreview(
                                    boardTheme: theme,
                                    size: 42,
                                    showHighlight: current.boardTheme == theme,
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    theme.label,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: current.boardTheme == theme
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: current.boardTheme == theme
                                          ? palette.accent
                                          : palette.textStrong,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (gameMeta.pieceThemes.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text(
                        '${gameMeta.name} piece style',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: palette.textMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final option in gameMeta.pieceThemes)
                            ChoiceChip(
                              label: Text(option.label),
                              selected: activePieceTheme == option.value,
                              onSelected: (_) {
                                AppHaptics.selection(ref);
                                ref
                                    .read(appSettingsProvider.notifier)
                                    .setPieceTheme(gameMeta.id, option.value);
                              },
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 10),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Compact mobile view'),
                      subtitle: const Text('Hide redundant web header & footer'),
                      value: current.compactWebChrome,
                      onChanged: (v) {
                        AppHaptics.selection(ref);
                        ref
                            .read(appSettingsProvider.notifier)
                            .setCompactWebChrome(v);
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final settings = ref.watch(appSettingsProvider);

    ref.listen<AppSettings>(appSettingsProvider, (_, next) {
      _pushSettingsToWebView(next);
    });

    final content = _errorMessage != null
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: 46,
                    color: palette.red,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _errorMessage!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: palette.textStrong),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () => _initServerAndWebView(
                      _currentGameId == widget.initialConfig.gameId
                          ? widget.initialConfig
                          : GameLaunchConfig(gameId: _currentGameId),
                    ),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ),
          )
        : Stack(
            children: [
              if (_controller != null) WebViewWidget(controller: _controller!),
              if (_isLoading)
                ColoredBox(
                  color: palette.bg,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GameIcon(game: _game, size: 64),
                        const SizedBox(height: 14),
                        Text(
                          _game.name,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: palette.textStrong,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Loading ${_game.engineName} offline...',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: palette.textMuted,
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: 140,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: _progress > 0 && _progress < 1
                                  ? _progress
                                  : null,
                              minHeight: 3,
                              color: palette.accent,
                              backgroundColor: palette.surfaceElevated,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );

    return Scaffold(
      backgroundColor: palette.bg,
      appBar: _zenMode
          ? null
          : AppBar(
              titleSpacing: 0,
              title: InkWell(
                onTap: () {
                  AppHaptics.selection(ref);
                  _showGameSwitcherSheet();
                },
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 4,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GameIcon(game: _game, size: 30),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    _game.name,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w700,
                                      color: palette.textStrong,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.arrow_drop_down_rounded,
                                  size: 20,
                                  color: palette.textMuted,
                                ),
                              ],
                            ),
                            Text(
                              '${_game.engineName} • Offline',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: palette.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                IconButton(
                  tooltip: settings.soundEnabled ? 'Mute sound' : 'Unmute sound',
                  icon: Icon(
                    settings.soundEnabled
                        ? Icons.volume_up_outlined
                        : Icons.volume_off_outlined,
                  ),
                  onPressed: () {
                    AppHaptics.selection(ref);
                    ref
                        .read(arcadeStoreProvider.notifier)
                        .setSoundEnabled(!settings.soundEnabled);
                  },
                ),
                IconButton(
                  tooltip: 'Appearance & board theme',
                  icon: const Icon(Icons.palette_outlined),
                  onPressed: () {
                    AppHaptics.selection(ref);
                    _showQuickThemeSheet();
                  },
                ),
                IconButton(
                  tooltip: 'Game menu',
                  icon: const Icon(Icons.more_vert_rounded),
                  onPressed: () {
                    AppHaptics.selection(ref);
                    _showGameMenuSheet();
                  },
                ),
              ],
            ),
      body: SafeArea(
        top: _zenMode,
        child: Stack(
          children: [
            content,
            if (_zenMode)
              Positioned(
                top: 8,
                right: 10,
                child: Material(
                  color: palette.surface.withValues(alpha: 0.88),
                  borderRadius: BorderRadius.circular(20),
                  elevation: 2,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: _toggleZenMode,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.fullscreen_exit_rounded,
                            size: 18,
                            color: palette.textStrong,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Exit',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: palette.textStrong,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
