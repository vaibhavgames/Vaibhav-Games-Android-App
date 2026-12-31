import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/constants.dart';
import 'package:vaibhav_games/src/model/arcade_store.dart';
import 'package:vaibhav_games/src/model/game_launch_config.dart';
import 'package:vaibhav_games/src/model/game_meta.dart';
import 'package:vaibhav_games/src/model/glicko2.dart';
import 'package:vaibhav_games/src/styles/styles.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';
import 'package:vaibhav_games/src/widgets/game_icon.dart';

/// Lichess-style bottom sheet for configuring a game before launching.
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
    _pieceSet = prefs['pieceSet'] == 'kanji' ? 'kanji' : 'english';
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

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  GameIcon(game: widget.game, size: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.game.name,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: palette.textStrong,
                          ),
                        ),
                        Text(
                          '${widget.game.engineName} (${widget.game.engineBadge})',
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
              const SizedBox(height: 16),
              if (active != null) ...[
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).pop(
                    GameLaunchConfig(gameId: widget.game.id, resume: true),
                  ),
                  icon: Icon(Icons.play_arrow_rounded, color: palette.accent),
                  label: Text(
                    'Resume saved game (${active.moveCount} moves)',
                  ),
                ),
                const SizedBox(height: 12),
              ],
              _SectionLabel('Mode'),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: _ChoiceTile(
                      label: 'vs Computer',
                      selected: _mode == 'ai',
                      onTap: () => setState(() => _mode = 'ai'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ChoiceTile(
                      label: 'Over the Board',
                      selected: _mode == 'pvp',
                      onTap: () => setState(() => _mode = 'pvp'),
                    ),
                  ),
                ],
              ),
              if (_mode == 'ai') ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    _SectionLabel('AI Level'),
                    const Spacer(),
                    Text(
                      'Engine Rating: $engineRating',
                      style: Styles.tabular.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: palette.accent,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final level in kDifficultyLevels)
                      SizedBox(
                        width: 38,
                        child: _ChoiceTile(
                          label: level,
                          selected: _difficulty == level,
                          onTap: () => setState(() => _difficulty = level),
                          compact: true,
                        ),
                      ),
                  ],
                ),
              ],
              if (widget.game.hasVariants) ...[
                const SizedBox(height: 14),
                _SectionLabel('Board Size'),
                const SizedBox(height: 6),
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
                const SizedBox(height: 14),
                _SectionLabel('Time Control'),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final tc in kTimeControls)
                      _ChoiceTile(
                        label: tc == 'off' ? 'Unlimited' : tc,
                        selected: _timeControl == tc,
                        onTap: () => setState(() => _timeControl = tc),
                        compact: true,
                      ),
                  ],
                ),
              ],
              if (_mode == 'ai') ...[
                const SizedBox(height: 14),
                _SectionLabel('Play As'),
                const SizedBox(height: 6),
                Row(
                  children: [
                    for (var i = 0; i < widget.game.sideOptions.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _ChoiceTile(
                          label: widget.game.sideOptions[i].label,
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
                const SizedBox(height: 14),
                _SectionLabel('Piece Style'),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: _ChoiceTile(
                        label: 'English',
                        selected: _pieceSet == 'english',
                        onTap: () => setState(() => _pieceSet = 'english'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ChoiceTile(
                        label: 'Kanji (漢字)',
                        selected: _pieceSet == 'kanji',
                        onTap: () => setState(() => _pieceSet = 'kanji'),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () => Navigator.of(context).pop(
                  GameLaunchConfig(
                    gameId: widget.game.id,
                    mode: _mode,
                    difficulty: _mode == 'ai' ? _difficulty : null,
                    timeControl: widget.game.hasClock ? _timeControl : null,
                    color: _mode == 'ai' ? _color : null,
                    variant: _variant,
                    pieceSet: widget.game.hasShogiPieceSet ? _pieceSet : null,
                  ),
                ),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text('Start New ${widget.game.shortName} Game'),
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
      text.toUpperCase(),
      style: Styles.sectionTitle.copyWith(color: context.palette.textMuted),
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.label,
    required this.selected,
    required this.onTap,
    this.compact = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: selected
          ? palette.accent.withValues(alpha: 0.18)
          : palette.surfaceDeep,
      borderRadius: BorderRadius.circular(4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 10 : 12,
            vertical: compact ? 8 : 10,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: selected ? palette.accent : palette.border,
              width: selected ? 1.4 : 1,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? palette.accent : palette.textStrong,
            ),
          ),
        ),
      ),
    );
  }
}
