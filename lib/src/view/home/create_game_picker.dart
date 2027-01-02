import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/model/game_meta.dart';
import 'package:vaibhav_games/src/service/arcade_repository.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';
import 'package:vaibhav_games/src/view/play/game_webview_screen.dart';
import 'package:vaibhav_games/src/widgets/game_icon.dart';
import 'package:vaibhav_games/src/widgets/haptics.dart';
import 'package:vaibhav_games/src/widgets/quick_launch_sheet.dart';
import 'package:vaibhav_games/src/widgets/rating_badge.dart';

/// Quick game picker modal opened by the Home Floating Action Button, modeled
/// after Lichess Mobile v2's "Create a game" action.
Future<void> showCreateGamePicker(BuildContext context, WidgetRef ref) async {
  final selected = await showModalBottomSheet<GameMeta>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => const _CreateGamePickerSheet(),
  );
  if (selected == null || !context.mounted) return;
  final store = ref.read(arcadeStoreProvider);
  final config = await showQuickLaunchSheet(
    context,
    game: selected,
    store: store,
  );
  if (config != null && context.mounted) {
    await openGameScreen(context, ref, config);
  }
}

class _CreateGamePickerSheet extends ConsumerWidget {
  const _CreateGamePickerSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final store = ref.watch(arcadeStoreProvider);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Create a game',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: palette.textStrong,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Pick a board game to configure and start offline',
                    style: TextStyle(fontSize: 12.5, color: palette.textMuted),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                itemCount: kAllGames.length,
                separatorBuilder: (_, _) => const SizedBox(height: 6),
                itemBuilder: (context, index) {
                  final game = kAllGames[index];
                  final stats = store.statsFor(game.id);
                  final hasActive = store.activeGames.containsKey(game.id);

                  return Material(
                    color: palette.surfaceElevated,
                    borderRadius: BorderRadius.circular(12),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 2,
                      ),
                      leading: GameIcon(game: game, size: 38),
                      title: Row(
                        children: [
                          Flexible(
                            child: Text(
                              game.name,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: palette.textStrong,
                              ),
                            ),
                          ),
                          if (hasActive) ...[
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
                        '${game.engineName} • ${game.engineBadge}',
                        style: TextStyle(
                          fontSize: 12,
                          color: palette.textMuted,
                        ),
                      ),
                      trailing: RatingBadge(
                        rating: stats.rating.rating,
                        rd: stats.rating.rd,
                        compact: true,
                      ),
                      onTap: () {
                        AppHaptics.selection(ref);
                        Navigator.of(context).pop(game);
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
  }
}
