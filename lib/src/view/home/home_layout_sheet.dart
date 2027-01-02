import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/model/home_layout.dart';
import 'package:vaibhav_games/src/service/settings_repository.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';
import 'package:vaibhav_games/src/widgets/haptics.dart';

/// Opens the Lichess Mobile v2 style Home screen customization sheet where
/// users can toggle and reorder Home sections.
Future<void> showHomeLayoutSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => const _HomeLayoutSheet(),
  );
}

class _HomeLayoutSheet extends ConsumerWidget {
  const _HomeLayoutSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final layout = ref.watch(appSettingsProvider).homeLayout;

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
              padding: const EdgeInsets.fromLTRB(20, 0, 12, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Customize home screen',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: palette.textStrong,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Drag to reorder or toggle sections',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: palette.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      AppHaptics.selection(ref);
                      ref.read(appSettingsProvider.notifier).resetHomeLayout();
                    },
                    child: const Text('Reset'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ReorderableListView.builder(
                shrinkWrap: true,
                buildDefaultDragHandles: false,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                itemCount: layout.length,
                onReorderItem: (oldIndex, newIndex) {
                  AppHaptics.light(ref);
                  final items = List<HomeSectionPref>.from(layout);
                  final moved = items.removeAt(oldIndex);
                  items.insert(newIndex, moved);
                  ref.read(appSettingsProvider.notifier).setHomeLayout(items);
                },
                itemBuilder: (context, index) {
                  final item = layout[index];
                  return Padding(
                    key: ValueKey(item.id),
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Material(
                      color: palette.surfaceElevated,
                      borderRadius: BorderRadius.circular(12),
                      child: ListTile(
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 12),
                        leading: ReorderableDragStartListener(
                          index: index,
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              Icons.drag_handle_rounded,
                              color: palette.textMuted,
                            ),
                          ),
                        ),
                        title: Text(
                          item.id.title,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: item.enabled
                                ? palette.textStrong
                                : palette.textMuted,
                          ),
                        ),
                        subtitle: Text(
                          item.id.subtitle,
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.textMuted,
                          ),
                        ),
                        trailing: Switch(
                          value: item.enabled,
                          onChanged: (value) {
                            AppHaptics.selection(ref);
                            ref
                                .read(appSettingsProvider.notifier)
                                .toggleHomeSection(item.id, value);
                          },
                        ),
                      ),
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
