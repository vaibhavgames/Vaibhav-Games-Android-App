import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/constants.dart';
import 'package:vaibhav_games/src/model/arcade_store.dart';
import 'package:vaibhav_games/src/model/game_launch_config.dart';
import 'package:vaibhav_games/src/model/game_meta.dart';
import 'package:vaibhav_games/src/model/glicko2.dart';
import 'package:vaibhav_games/src/styles/styles.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';
import 'package:vaibhav_games/src/widgets/game_icon.dart';

/// Lichess Mobile v2 style bottom sheet for configuring a game before launching.
Future<GameLaunchConfig?> showQuickLaunchSheet(
  BuildContext context, {
  required GameMeta game,
  required ArcadeStore store,
}) {
  return showModalBottomSheet<GameLaunchConfig>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _QuickLaunchSheet(game: game, store: store),
  );
}

class _QuickLaunchSheet extends StatefulWidget {
  const _QuickLaunchSheet({required this.game, required this.store});

  final GameMeta game;
  final ArcadeStore store;

  @override
  State<_QuickLaunchSheet> createState() => _QuickLaunchSheetState();
}

class _QuickLaunchSheetState extends State<_QuickLaunchSheet> {
  late String _mode;
  late String _difficulty;
  late String _timeControl;
  late String _color;
  String? _variant;
  late String _pieceSet;

  @override
  void initState() {
    super.initState();
    final prefs = widget.store.preferences[widget.game.id] ?? const {};
    _mode = prefs['mode'] == 'pvp' ? 'pvp' : 'ai';
    final savedDiff = prefs['difficulty']?.toString() ?? '4';
    _difficulty = kDifficultyLevels.contains(savedDiff) ? savedDiff : '4';
    final savedClock = prefs['timeControl']?.toString() ?? 'off';
    _timeControl = kTimeControls.contains(savedClock) ? savedClock : 'off';
    final savedColor = prefs[widget.game.colorPrefKey]?.toString();
    _color = widget.game.sideOptions.any((s) => s.value == savedColor)
        ? savedColor!
        : widget.game.defaultColor;
    final savedVariant = prefs['variant']?.toString();
    _variant = widget.game.variants.any((v) => v.value == savedVariant)
        ? savedVariant
        : widget.game.defaultVariant;
    final savedPieceSet = prefs['pieceSet']?.toString();
    _pieceSet = widget.game.pieceThemes.any((t) => t.value == savedPieceSet)
        ? savedPieceSet!
        : widget.game.defaultPieceTheme;
  }

  Color? _sideDotColor(String value) {
    return switch (value) {
      'w' => const Color(0xFFF5F3F0),
      'b' => const Color(0xFF202020),
      'g' => const Color(0xFFD59120),
      's' => const Color(0xFFB8BEC6),
      'r' => const Color(0xFFE13D3D),
      'y' => const Color(0xFFF2C938),
      'X' => const Color(0xFF3692E7),
      'O' => const Color(0xFFCC3333),
      _ => null,
    };
  }

  Color _clockAccent(String tc, VaibhavPalette palette) {
    return switch (tc) {
      '3+2' || '5+0' => palette.amber,
      '10+5' => palette.green,
      _ => palette.accent,
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final stats = widget.store.statsFor(widget.game.id);
    final active = widget.store.activeGames[widget.game.id];
    final engineSnap = stats.engineRatings[_difficulty];
    final engineRating = engineSnap != null
        ? Glicko2Helper.formatRating(engineSnap.rating, engineSnap.rd)
        : '${Glicko2Helper.initialEngineRating(widget.game.id, _difficulty)}?';
    final diffNum = int.tryParse(_difficulty) ?? 4;
    final diffLabel = kDifficultyLabels[_difficulty] ?? 'Club';

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          18 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  GameIcon(game: widget.game, size: 46),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.game.name,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: palette.textStrong,
                            letterSpacing: -0.3,
                          ),
                        ),
                        Text(
                          '${widget.game.engineName} (${widget.game.engineBadge}) • Your rating ${stats.rating.formatted}',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: palette.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (active != null) ...[
                Material(
                  color: palette.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    dense: true,
                    leading: Icon(
                      Icons.play_circle_filled_rounded,
                      color: palette.accent,
                    ),
                    title: Text(
                      'Resume game in progress',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: palette.textStrong,
                      ),
                    ),
                    subtitle: Text(
                      '${active.moveCount} move${active.moveCount == 1 ? '' : 's'} saved',
                      style: TextStyle(fontSize: 12, color: palette.textMuted),
                    ),
                    trailing: Icon(
                      Icons.chevron_right_rounded,
                      color: palette.accent,
                    ),
                    onTap: () => Navigator.of(context).pop(
                      GameLaunchConfig(gameId: widget.game.id, resume: true),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              _SectionLabel('Opponent'),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'ai',
                    icon: Icon(Icons.memory_rounded, size: 18),
                    label: Text('vs Computer'),
                  ),
                  ButtonSegment(
                    value: 'pvp',
                    icon: Icon(Icons.people_outline_rounded, size: 18),
                    label: Text('Over the Board'),
                  ),
                ],
                selected: {_mode},
                onSelectionChanged: (s) {
                  HapticFeedback.selectionClick();
                  setState(() => _mode = s.first);
                },
              ),
              if (_mode == 'ai') ...[
                const SizedBox(height: 18),
                Row(
                  children: [
                    _SectionLabel('AI Strength'),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: palette.surfaceDeep,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'L$diffNum $diffLabel • $engineRating',
                        style: Styles.tabular.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: palette.accent,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Slider(
                  value: diffNum.toDouble(),
                  min: 1,
                  max: 8,
                  divisions: 7,
                  label: 'Level $diffNum ($diffLabel)',
                  onChanged: (val) {
                    final next = val.round().toString();
                    if (next != _difficulty) {
                      HapticFeedback.selectionClick();
                      setState(() => _difficulty = next);
                    }
                  },
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final level in kDifficultyLevels)
                      InkWell(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _difficulty = level);
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          width: 34,
                          height: 30,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _difficulty == level
                                ? palette.accent
                                : palette.surfaceDeep,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            level,
                            style: Styles.tabular.copyWith(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: _difficulty == level
                                  ? Colors.white
                                  : palette.textMuted,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              if (widget.game.hasVariants) ...[
                const SizedBox(height: 18),
                _SectionLabel('Board size'),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (var i = 0; i < widget.game.variants.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _ChoiceTile(
                          label: widget.game.variants[i].label,
                          selected: _variant == widget.game.variants[i].value,
                          onTap: () => setState(
                            () => _variant = widget.game.variants[i].value,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
              if (widget.game.hasClock) ...[
                const SizedBox(height: 18),
                _SectionLabel('Time control'),
                const SizedBox(height: 8),
                GridView.count(
                  crossAxisCount: 4,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 1.55,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    for (final tc in kTimeControls)
                      _ChoiceTile(
                        label: tc == 'off' ? '∞' : tc,
                        sublabel: tc == 'off'
                            ? 'Casual'
                            : (tc == '10+5' ? 'Rapid' : 'Blitz'),
                        accent: _clockAccent(tc, palette),
                        selected: _timeControl == tc,
                        onTap: () => setState(() => _timeControl = tc),
                      ),
                  ],
                ),
              ],
              if (_mode == 'ai') ...[
                const SizedBox(height: 18),
                _SectionLabel('Play as'),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (var i = 0; i < widget.game.sideOptions.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _ChoiceTile(
                          label: widget.game.sideOptions[i].label,
                          dotColor:
                              _sideDotColor(widget.game.sideOptions[i].value),
                          selected: _color == widget.game.sideOptions[i].value,
                          onTap: () => setState(
                            () => _color = widget.game.sideOptions[i].value,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
              if (widget.game.hasShogiPieceSet) ...[
                const SizedBox(height: 18),
                _SectionLabel('Piece style'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final theme in widget.game.pieceThemes)
                      ChoiceChip(
                        label: Text(theme.label),
                        selected: _pieceSet == theme.value,
                        onSelected: (_) {
                          HapticFeedback.selectionClick();
                          setState(() => _pieceSet = theme.value);
                        },
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  Navigator.of(context).pop(
                    GameLaunchConfig(
                      gameId: widget.game.id,
                      mode: _mode,
                      difficulty: _mode == 'ai' ? _difficulty : null,
                      timeControl: widget.game.hasClock ? _timeControl : null,
                      color: _mode == 'ai' ? _color : null,
                      variant: _variant,
                      pieceSet: widget.game.hasShogiPieceSet ? _pieceSet : null,
                    ),
                  );
                },
                icon: const Icon(Icons.play_arrow_rounded, size: 22),
                label: Text('Start ${widget.game.shortName}'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Styles.sectionHeader.copyWith(color: context.palette.textMuted),
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.label,
    required this.selected,
    required this.onTap,
    this.sublabel,
    this.accent,
    this.dotColor,
  });

  final String label;
  final String? sublabel;
  final Color? accent;
  final Color? dotColor;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final hi = accent ?? palette.accent;
    return Material(
      color: selected ? hi.withValues(alpha: 0.18) : palette.surfaceDeep,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? hi : Colors.transparent,
              width: 1.5,
            ),
          ),
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (dotColor != null) ...[
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: dotColor,
                        shape: BoxShape.circle,
                        border: Border.all(color: palette.border, width: 1),
                      ),
                    ),
                    const SizedBox(width: 7),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Styles.tabular.copyWith(
                        fontSize: 13.5,
                        fontWeight:
                            selected ? FontWeight.w800 : FontWeight.w600,
                        color: selected ? hi : palette.textStrong,
                      ),
                    ),
                  ),
                ],
              ),
              if (sublabel != null)
                Text(
                  sublabel!,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: selected ? hi : palette.textMuted,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
