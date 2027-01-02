import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/games/arimaa/arimaa_screen.dart';
import 'package:vaibhav_games/src/games/chess/chess_screen.dart';
import 'package:vaibhav_games/src/games/connect_four/connect_four_screen.dart';
import 'package:vaibhav_games/src/games/draughts/draughts_screen.dart';
import 'package:vaibhav_games/src/games/go/go_screen.dart';
import 'package:vaibhav_games/src/games/othello/othello_screen.dart';
import 'package:vaibhav_games/src/games/shogi/shogi_screen.dart';
import 'package:vaibhav_games/src/games/tic_tac_toe/tic_tac_toe_screen.dart';
import 'package:vaibhav_games/src/model/game_launch_config.dart';
import 'package:vaibhav_games/src/service/arcade_repository.dart';

/// Opens any of the 8 offline games as a 100% native Flutter/Dart screen.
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
      builder: (_) => NativeGameHostScreen(initialConfig: config),
    ),
  );
}

/// Routes between all 8 native Flutter game screens while preserving instant
/// in-match game switching inspired by `lichess-org/mobile`.
class NativeGameHostScreen extends StatefulWidget {
  const NativeGameHostScreen({super.key, required this.initialConfig});

  final GameLaunchConfig initialConfig;

  @override
  State<NativeGameHostScreen> createState() => _NativeGameHostScreenState();
}

class _NativeGameHostScreenState extends State<NativeGameHostScreen> {
  late GameLaunchConfig _activeConfig;
  int _switchSeq = 0;

  @override
  void initState() {
    super.initState();
    _activeConfig = widget.initialConfig;
  }

  @override
  void didUpdateWidget(covariant NativeGameHostScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialConfig.gameId != oldWidget.initialConfig.gameId) {
      _switchSeq++;
      _activeConfig = widget.initialConfig;
    }
  }

  void _switchGame(String gameId) {
    if (gameId == _activeConfig.gameId) return;
    setState(() {
      _switchSeq++;
      _activeConfig = GameLaunchConfig(gameId: gameId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final key = ValueKey('${_activeConfig.gameId}:$_switchSeq');
    return switch (_activeConfig.gameId) {
      'chess' => ChessScreen(
          key: key,
          config: _activeConfig,
          onSwitchGame: _switchGame,
        ),
      'arimaa' => ArimaaScreen(
          key: key,
          config: _activeConfig,
          onSwitchGame: _switchGame,
        ),
      'draughts' => DraughtsScreen(
          key: key,
          config: _activeConfig,
          onSwitchGame: _switchGame,
        ),
      'tic-tac-toe' => TicTacToeScreen(
          key: key,
          config: _activeConfig,
          onSwitchGame: _switchGame,
        ),
      'othello' => OthelloScreen(
          key: key,
          config: _activeConfig,
          onSwitchGame: _switchGame,
        ),
      'connect-four' => ConnectFourScreen(
          key: key,
          config: _activeConfig,
          onSwitchGame: _switchGame,
        ),
      'shogi' => ShogiScreen(
          key: key,
          config: _activeConfig,
          onSwitchGame: _switchGame,
        ),
      'go' => GoScreen(
          key: key,
          config: _activeConfig,
          onSwitchGame: _switchGame,
        ),
      _ => ChessScreen(
          key: key,
          config: _activeConfig,
          onSwitchGame: _switchGame,
        ),
    };
  }
}
