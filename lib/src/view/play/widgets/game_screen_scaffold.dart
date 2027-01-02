import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/model/app_settings.dart';
import 'package:vaibhav_games/src/model/game_meta.dart';
import 'package:vaibhav_games/src/service/arcade_repository.dart';
import 'package:vaibhav_games/src/service/settings_repository.dart';
import 'package:vaibhav_games/src/styles/styles.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';
import 'package:vaibhav_games/src/view/play/widgets/game_clock.dart';
import 'package:vaibhav_games/src/widgets/game_icon.dart';
import 'package:vaibhav_games/src/widgets/haptics.dart';
import 'package:vaibhav_games/src/widgets/mini_board_preview.dart';
import 'package:vaibhav_games/src/widgets/rating_badge.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Descriptor for the top/bottom player strips in [GameScreenScaffold].
class PlayerBarInfo {
  const PlayerBarInfo({
    required this.name,
    required this.swatchColor,
    this.swatchBorderColor,
    this.subtitle,
    this.rating,
    this.ratingRd,
    this.scoreBadge,
    this.isActive = false,
    this.isThinking = false,
    this.clockMs,
    this.clockEnabled = false,
    this.trailingExtra,
  });

  final String name;
  final Color swatchColor;
  final Color? swatchBorderColor;
  final String? subtitle;
  final double? rating;
  final double? ratingRd;
  final String? scoreBadge;
  final bool isActive;
  final bool isThinking;
  final int? clockMs;
  final bool clockEnabled;
  final Widget? trailingExtra;
}

/// Optional extra action shown in the game overflow menu.
class GameMenuItem {
  const GameMenuItem({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
}

/// Authentic Lichess Mobile v2-inspired native `GameScreen` scaffold shared
/// across all 8 offline games.
class GameScreenScaffold extends ConsumerStatefulWidget {
  const GameScreenScaffold({
    super.key,
    required this.game,
    required this.topPlayer,
    required this.bottomPlayer,
    required this.board,
    required this.statusText,
    this.statusHighlight = false,
    this.statusColor,
    this.moves = const [],
    this.viewPly,
    this.onSelectPly,
    this.onFirstMove,
    this.onPrevMove,
    this.onNextMove,
    this.onLastMove,
    this.onUndo,
    this.canUndo = false,
    this.onFlip,
    this.onNewGame,
    this.onResign,
    this.canResign = false,
    this.onSwitchGame,
    this.extraBoardTop,
    this.extraBoardBottom,
    this.menuItems = const [],
    this.engineStatusLabel,
  });

  final GameMeta game;
  final PlayerBarInfo topPlayer;
  final PlayerBarInfo bottomPlayer;
  final Widget board;
  final String statusText;
  final bool statusHighlight;
  final Color? statusColor;
  final List<String> moves;
  final int? viewPly;
  final ValueChanged<int?>? onSelectPly;
  final VoidCallback? onFirstMove;
  final VoidCallback? onPrevMove;
  final VoidCallback? onNextMove;
  final VoidCallback? onLastMove;
  final VoidCallback? onUndo;
  final bool canUndo;
  final VoidCallback? onFlip;
  final VoidCallback? onNewGame;
  final VoidCallback? onResign;
  final bool canResign;
  final ValueChanged<String>? onSwitchGame;
  final Widget? extraBoardTop;
  final Widget? extraBoardBottom;
  final List<GameMenuItem> menuItems;
  final String? engineStatusLabel;

  @override
  ConsumerState<GameScreenScaffold> createState() => _GameScreenScaffoldState();
}

class _GameScreenScaffoldState extends ConsumerState<GameScreenScaffold> {
  bool _zenMode = false;
  bool _wakelockActive = false;
  final ScrollController _moveScroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _syncWakelock(ref.read(appSettingsProvider).keepScreenOn);
  }

  @override
  void didUpdateWidget(covariant GameScreenScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.moves.length != oldWidget.moves.length &&
        widget.viewPly == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_moveScroll.hasClients) {
          _moveScroll.animateTo(
            _moveScroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _moveScroll.dispose();
    if (_wakelockActive) WakelockPlus.disable();
    if (_zenMode) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    super.dispose();
  }

  Future<void> _syncWakelock(bool enabled) async {
    try {
      if (enabled) {
        await WakelockPlus.enable();
        _wakelockActive = true;
      } else if (_wakelockActive) {
        await WakelockPlus.disable();
        _wakelockActive = false;
      }
    } catch (_) {}
  }

  void _toggleZenMode() {
    AppHaptics.selection(ref);
    setState(() => _zenMode = !_zenMode);
    SystemChrome.setEnabledSystemUIMode(
      _zenMode ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
    );
  }

  Future<void> _showQuickThemeSheet() {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Consumer(
        builder: (context, ref, _) {
          final current = ref.watch(appSettingsProvider);
          final palette = context.palette;
          final g = widget.game;
          final activePieceTheme = current.pieceThemeFor(g.id);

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
                  if (g.pieceThemes.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      '${g.name} piece style',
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
                        for (final opt in g.pieceThemes)
                          ChoiceChip(
                            label: Text(opt.label),
                            selected: activePieceTheme == opt.value,
                            onSelected: (_) {
                              AppHaptics.selection(ref);
                              ref
                                  .read(appSettingsProvider.notifier)
                                  .setPieceTheme(g.id, opt.value);
                            },
                          ),
                      ],
                    ),
                  ],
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
                        ButtonSegment(value: pack, label: Text(pack.label)),
                    ],
                    selected: {current.soundPack},
                    onSelectionChanged: (val) {
                      AppHaptics.selection(ref);
                      ref
                          .read(appSettingsProvider.notifier)
                          .setSoundPack(val.first);
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showGameSwitcherSheet() async {
    if (widget.onSwitchGame == null) return;
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Consumer(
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
                        final selected = g.id == widget.game.id;
                        final stats = store.statsFor(g.id);
                        return Material(
                          color: selected
                              ? palette.accent.withValues(alpha: 0.14)
                              : palette.surfaceElevated,
                          borderRadius: BorderRadius.circular(12),
                          child: ListTile(
                            leading: GameIcon(game: g, size: 36),
                            title: Text(
                              g.name,
                              style: TextStyle(
                                fontWeight: selected
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: palette.textStrong,
                              ),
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
      ),
    );
    if (picked != null && picked != widget.game.id) {
      widget.onSwitchGame!(picked);
    }
  }

  Future<void> _showMenuSheet() {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final palette = ctx.palette;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.onNewGame != null)
                  ListTile(
                    leading: const Icon(Icons.add_circle_outline_rounded),
                    title: Text('New ${widget.game.shortName} game'),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      widget.onNewGame!();
                    },
                  ),
                if (widget.canResign && widget.onResign != null)
                  ListTile(
                    leading: Icon(Icons.flag_outlined, color: palette.red),
                    title: Text('Resign', style: TextStyle(color: palette.red)),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      widget.onResign!();
                    },
                  ),
                if (widget.onFlip != null)
                  ListTile(
                    leading: const Icon(Icons.flip_camera_android_rounded),
                    title: const Text('Flip board'),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      widget.onFlip!();
                    },
                  ),
                for (final item in widget.menuItems)
                  ListTile(
                    leading: Icon(item.icon),
                    title: Text(item.title),
                    subtitle:
                        item.subtitle != null ? Text(item.subtitle!) : null,
                    onTap: () {
                      Navigator.of(ctx).pop();
                      item.onTap();
                    },
                  ),
                ListTile(
                  leading: Icon(
                    _zenMode
                        ? Icons.fullscreen_exit_rounded
                        : Icons.fullscreen_rounded,
                  ),
                  title: Text(_zenMode ? 'Exit focus mode' : 'Focus mode'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _toggleZenMode();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.palette_outlined),
                  title: const Text('Appearance & board'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _showQuickThemeSheet();
                  },
                ),
                if (widget.onSwitchGame != null)
                  ListTile(
                    leading: const Icon(Icons.swap_horiz_rounded),
                    title: const Text('Switch game'),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _showGameSwitcherSheet();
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
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final settings = ref.watch(appSettingsProvider);
    ref.listen<AppSettings>(appSettingsProvider, (_, next) {
      _syncWakelock(next.keepScreenOn);
    });

    final reviewing = widget.viewPly != null;

    return Scaffold(
      backgroundColor: palette.bg,
      appBar: _zenMode
          ? null
          : AppBar(
              titleSpacing: 0,
              title: InkWell(
                onTap: widget.onSwitchGame != null
                    ? _showGameSwitcherSheet
                    : null,
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GameIcon(game: widget.game, size: 28),
                      const SizedBox(width: 9),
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
                                    widget.game.name,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: palette.textStrong,
                                    ),
                                  ),
                                ),
                                if (widget.onSwitchGame != null)
                                  Icon(
                                    Icons.arrow_drop_down_rounded,
                                    size: 19,
                                    color: palette.textMuted,
                                  ),
                              ],
                            ),
                            Text(
                              widget.engineStatusLabel ??
                                  '${widget.game.engineName} • Native',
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
                  tooltip: settings.soundEnabled ? 'Mute' : 'Unmute',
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
                  tooltip: 'Board & piece theme',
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
                    _showMenuSheet();
                  },
                ),
              ],
            ),
      body: SafeArea(
        top: _zenMode,
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Compact move strip (Lichess v2 top move ribbon)
                if (widget.moves.isNotEmpty)
                  Container(
                    height: 34,
                    decoration: BoxDecoration(
                      color: palette.surfaceDeep,
                      border: Border(
                        bottom: BorderSide(color: palette.borderSubtle),
                      ),
                    ),
                    child: ListView.builder(
                      controller: _moveScroll,
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      itemCount: widget.moves.length,
                      itemBuilder: (ctx, i) {
                        final ply = i + 1;
                        final active =
                            reviewing ? widget.viewPly == ply : i == widget.moves.length - 1;
                        return Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: widget.onSelectPly != null
                                ? () {
                                    AppHaptics.selection(ref);
                                    widget.onSelectPly!(
                                      ply == widget.moves.length ? null : ply,
                                    );
                                  }
                                : null,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: active
                                    ? palette.accent.withValues(alpha: 0.22)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '${i + 1}. ${widget.moves[i]}',
                                style: Styles.tabular.copyWith(
                                  fontSize: 12,
                                  fontWeight: active
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                  color: active
                                      ? palette.accent
                                      : palette.textMuted,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                // Main playfield — Lichess v2 vertical rhythm
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _PlayerRow(info: widget.topPlayer),
                      if (widget.extraBoardTop != null) widget.extraBoardTop!,
                      Flexible(
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: widget.board,
                          ),
                        ),
                      ),
                      if (widget.extraBoardBottom != null)
                        widget.extraBoardBottom!,
                      _PlayerRow(info: widget.bottomPlayer),
                      // Status pill
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (widget.topPlayer.isThinking ||
                                widget.bottomPlayer.isThinking) ...[
                              SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: palette.accent,
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Flexible(
                              child: Text(
                                widget.statusText,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: widget.statusHighlight
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: widget.statusColor ??
                                      (widget.statusHighlight
                                          ? palette.accent
                                          : palette.textMuted),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Lichess v2 bottom action bar
                if (!_zenMode)
                  Container(
                    height: 54,
                    decoration: BoxDecoration(
                      color: palette.surface,
                      border: Border(
                        top: BorderSide(color: palette.borderSubtle),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _BottomBarBtn(
                          icon: Icons.menu_rounded,
                          tooltip: 'Menu',
                          onTap: _showMenuSheet,
                        ),
                        if (widget.onFlip != null)
                          _BottomBarBtn(
                            icon: Icons.flip_camera_android_rounded,
                            tooltip: 'Flip',
                            onTap: () {
                              AppHaptics.selection(ref);
                              widget.onFlip!();
                            },
                          ),
                        if (widget.onUndo != null)
                          _BottomBarBtn(
                            icon: Icons.undo_rounded,
                            tooltip: 'Undo',
                            enabled: widget.canUndo,
                            onTap: widget.canUndo
                                ? () {
                                    AppHaptics.selection(ref);
                                    widget.onUndo!();
                                  }
                                : null,
                          ),
                        if (widget.onPrevMove != null)
                          _BottomBarBtn(
                            icon: Icons.chevron_left_rounded,
                            tooltip: 'Previous move',
                            enabled: widget.moves.isNotEmpty &&
                                (widget.viewPly ?? widget.moves.length) > 0,
                            onTap: () {
                              AppHaptics.selection(ref);
                              widget.onPrevMove!();
                            },
                          ),
                        if (widget.onNextMove != null)
                          _BottomBarBtn(
                            icon: Icons.chevron_right_rounded,
                            tooltip: 'Next move',
                            enabled: widget.viewPly != null,
                            onTap: () {
                              AppHaptics.selection(ref);
                              widget.onNextMove!();
                            },
                          ),
                        if (widget.onNewGame != null)
                          _BottomBarBtn(
                            icon: Icons.refresh_rounded,
                            tooltip: 'New game',
                            onTap: () {
                              AppHaptics.selection(ref);
                              widget.onNewGame!();
                            },
                          ),
                      ],
                    ),
                  ),
              ],
            ),
            if (_zenMode)
              Positioned(
                top: 8,
                right: 10,
                child: Material(
                  color: palette.surface.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(20),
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

class _PlayerRow extends StatelessWidget {
  const _PlayerRow({required this.info});

  final PlayerBarInfo info;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: info.swatchColor,
              shape: BoxShape.circle,
              border: Border.all(
                color: info.swatchBorderColor ?? palette.border,
                width: 1.5,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        info.name,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: info.isActive
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: info.isActive
                              ? palette.textStrong
                              : palette.text,
                        ),
                      ),
                    ),
                    if (info.rating != null && info.ratingRd != null) ...[
                      const SizedBox(width: 6),
                      Text(
                        '${info.rating!.round()}${info.ratingRd! > 110 ? '?' : ''}',
                        style: Styles.tabular.copyWith(
                          fontSize: 12,
                          color: palette.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
                if (info.subtitle != null && info.subtitle!.isNotEmpty)
                  Text(
                    info.subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: palette.textMuted,
                    ),
                  ),
              ],
            ),
          ),
          if (info.scoreBadge != null && info.scoreBadge!.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              margin: const EdgeInsets.only(right: 6),
              decoration: BoxDecoration(
                color: palette.surfaceElevated,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                info.scoreBadge!,
                style: Styles.tabular.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: palette.textStrong,
                ),
              ),
            ),
          ],
          if (info.trailingExtra != null) info.trailingExtra!,
          if (info.clockEnabled && info.clockMs != null)
            GameClockBadge(
              ms: info.clockMs!,
              isActive: info.isActive,
              isEnabled: true,
            ),
        ],
      ),
    );
  }
}

class _BottomBarBtn extends StatelessWidget {
  const _BottomBarBtn({
    required this.icon,
    required this.tooltip,
    this.onTap,
    this.enabled = true,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return IconButton(
      tooltip: tooltip,
      onPressed: enabled ? onTap : null,
      icon: Icon(
        icon,
        size: 24,
        color: enabled ? palette.textStrong : palette.textMuted.withValues(alpha: 0.35),
      ),
    );
  }
}
