import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/constants.dart';
import 'package:vaibhav_games/src/model/game_meta.dart';
import 'package:vaibhav_games/src/service/arcade_repository.dart';
import 'package:vaibhav_games/src/service/settings_repository.dart';
import 'package:vaibhav_games/src/service/share_service.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';
import 'package:vaibhav_games/src/tab_navigation.dart';
import 'package:vaibhav_games/src/view/home/home_layout_sheet.dart';
import 'package:vaibhav_games/src/widgets/game_icon.dart';
import 'package:vaibhav_games/src/widgets/haptics.dart';
import 'package:vaibhav_games/src/widgets/list_section.dart';
import 'package:vaibhav_games/src/widgets/mini_board_preview.dart';

/// Lichess Mobile v2 grouped settings screen with OLED dark mode, board theme
/// strip, piece style sheet, home layout customization, audio, haptics, and backup.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final settings = ref.watch(appSettingsProvider);
    final store = ref.watch(arcadeStoreProvider);
    final scrollController =
        ref.watch(tabScrollControllerProvider(BottomTab.settings));
    final enabledHomeCount =
        settings.homeLayout.where((s) => s.enabled).length;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        controller: scrollController,
        padding: const EdgeInsets.only(top: 6, bottom: 28),
        children: [
          ListSection(
            header: 'Appearance',
            dividerIndent: 16,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'UI Theme',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: palette.textStrong,
                      ),
                    ),
                    const SizedBox(height: 10),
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
                      selected: {settings.themeMode},
                      onSelectionChanged: (val) {
                        AppHaptics.selection(ref);
                        ref
                            .read(appSettingsProvider.notifier)
                            .setThemeMode(val.first);
                      },
                    ),
                  ],
                ),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.contrast_rounded),
                title: const Text('True black (OLED)'),
                subtitle: const Text('Pure black background in dark mode'),
                value: settings.pureBlackDark,
                onChanged: (v) {
                  AppHaptics.selection(ref);
                  ref.read(appSettingsProvider.notifier).setPureBlackDark(v);
                },
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Board Theme',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: palette.textStrong,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          settings.boardTheme.label,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: palette.accent,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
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
                              duration: const Duration(milliseconds: 150),
                              padding: const EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                color: settings.boardTheme == theme
                                    ? palette.accent.withValues(alpha: 0.16)
                                    : palette.surfaceDeep,
                                border: Border.all(
                                  color: settings.boardTheme == theme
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
                                    size: 46,
                                    showHighlight: settings.boardTheme == theme,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    theme.label,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: settings.boardTheme == theme
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: settings.boardTheme == theme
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
                  ],
                ),
              ),
              ListTile(
                leading: const Icon(Icons.style_outlined),
                title: const Text('Piece styles'),
                subtitle: Text(
                  'Chess: ${_labelForPieceTheme('chess', settings.pieceThemeFor('chess'))} • Shogi: ${_labelForPieceTheme('shogi', settings.pieceThemeFor('shogi'))}',
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: palette.textMuted,
                ),
                onTap: () {
                  AppHaptics.selection(ref);
                  _showPieceThemesSheet(context);
                },
              ),
            ],
          ),
          const SizedBox(height: 20),

          ListSection(
            header: 'Home screen',
            dividerIndent: 56,
            children: [
              ListTile(
                leading: const Icon(Icons.dashboard_customize_outlined),
                title: const Text('Customize home layout'),
                subtitle: Text(
                  '$enabledHomeCount of ${settings.homeLayout.length} sections visible',
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: palette.textMuted,
                ),
                onTap: () {
                  AppHaptics.selection(ref);
                  showHomeLayoutSheet(context);
                },
              ),
            ],
          ),
          const SizedBox(height: 20),

          ListSection(
            header: 'Sound & gameplay',
            dividerIndent: 56,
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.volume_up_outlined),
                title: const Text('Sound effects'),
                subtitle: const Text('Synced globally across all 8 games'),
                value: settings.soundEnabled,
                onChanged: (v) {
                  AppHaptics.selection(ref);
                  ref.read(arcadeStoreProvider.notifier).setSoundEnabled(v);
                },
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Sound Pack',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: palette.textStrong,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          settings.soundPack.label,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: palette.accent,
                          ),
                        ),
                      ],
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
                      selected: {settings.soundPack},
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
              SwitchListTile(
                secondary: const Icon(Icons.vibration_rounded),
                title: const Text('Haptic feedback'),
                subtitle: const Text('Subtle touch feedback on navigation & moves'),
                value: settings.hapticsEnabled,
                onChanged: (v) => ref
                    .read(appSettingsProvider.notifier)
                    .setHapticsEnabled(v),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.screen_lock_portrait_outlined),
                title: const Text('Keep screen awake'),
                subtitle: const Text('Prevent dimming during matches'),
                value: settings.keepScreenOn,
                onChanged: (v) {
                  AppHaptics.selection(ref);
                  ref.read(appSettingsProvider.notifier).setKeepScreenOn(v);
                },
              ),
              SwitchListTile(
                secondary: const Icon(Icons.fullscreen_rounded),
                title: const Text('Compact game chrome'),
                subtitle: const Text('Hide redundant web nav bar & footer'),
                value: settings.compactWebChrome,
                onChanged: (v) {
                  AppHaptics.selection(ref);
                  ref.read(appSettingsProvider.notifier).setCompactWebChrome(v);
                },
              ),
            ],
          ),
          const SizedBox(height: 20),

          ListSection(
            header: 'Data & backup',
            dividerIndent: 56,
            children: [
              ListTile(
                leading: const Icon(Icons.upload_file_outlined),
                title: const Text('Export JSON backup'),
                subtitle: Text(
                  'Compatible with vaibhavgames.github.io (${store.history.length} saved games)',
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: palette.textMuted,
                ),
                onTap: () async {
                  final dateStr =
                      DateFormat('yyyy-MM-dd').format(DateTime.now());
                  await ShareService.shareJsonFile(
                    filename: 'vaibhav-games-backup-$dateStr.json',
                    content: store.toBackupExportJson(),
                    subject: 'Vaibhav Games Backup ($dateStr)',
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.download_outlined),
                title: const Text('Import JSON backup'),
                subtitle: const Text('Restore ratings, stats, and history'),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: palette.textMuted,
                ),
                onTap: () async {
                  final raw = await ShareService.pickJsonBackupText();
                  if (raw == null || !context.mounted) return;
                  final res = await ref
                      .read(arcadeStoreProvider.notifier)
                      .importBackup(raw);
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        res.ok
                            ? 'Imported backup (${res.totalGames} games).'
                            : (res.error ?? 'Import failed.'),
                      ),
                    ),
                  );
                },
              ),
              ListTile(
                leading: Icon(Icons.delete_outline_rounded, color: palette.red),
                title: Text(
                  'Clear all local data',
                  style: TextStyle(color: palette.red),
                ),
                subtitle: const Text('Reset ratings, history, and active games'),
                onTap: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Clear all local data?'),
                      content: const Text(
                        'This cannot be undone unless you have a JSON backup.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(false),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: VaibhavColors.red,
                          ),
                          onPressed: () => Navigator.of(ctx).pop(true),
                          child: const Text('Clear All'),
                        ),
                      ],
                    ),
                  );
                  if (ok == true) {
                    await ref.read(arcadeStoreProvider.notifier).clearAllData();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('All local data cleared.'),
                        ),
                      );
                    }
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 20),

          ListSection(
            header: 'About',
            dividerIndent: 56,
            children: [
              const ListTile(
                leading: Icon(Icons.info_outline_rounded),
                title: Text(kAppName),
                subtitle: Text(
                  'Version $kAppVersion • Native Flutter board games inspired by lichess-org/mobile',
                ),
              ),
              ListTile(
                leading: const Icon(Icons.language_rounded),
                title: const Text('Website'),
                subtitle: const Text('vaibhavgames.github.io'),
                trailing: const Icon(Icons.open_in_new_rounded, size: 17),
                onTap: () => ShareService.openExternalUrl(kWebsiteUrl),
              ),
              ListTile(
                leading: const Icon(Icons.code_rounded),
                title: const Text('Android App Source'),
                subtitle: const Text('vaibhavgames/Vaibhav-Games-Android-App'),
                trailing: const Icon(Icons.open_in_new_rounded, size: 17),
                onTap: () => ShareService.openExternalUrl(kAndroidRepoUrl),
              ),
              ListTile(
                leading: const Icon(Icons.public_rounded),
                title: const Text('Web App Source'),
                subtitle: const Text('vaibhavgames/vaibhavgames.github.io'),
                trailing: const Icon(Icons.open_in_new_rounded, size: 17),
                onTap: () => ShareService.openExternalUrl(kWebsiteRepoUrl),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _labelForPieceTheme(String gameId, String themeValue) {
  final meta = findGameMeta(gameId);
  if (meta == null) return themeValue;
  for (final option in meta.pieceThemes) {
    if (option.value == themeValue) return option.label;
  }
  return themeValue;
}

Future<void> _showPieceThemesSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => const _PieceThemesSheet(),
  );
}

class _PieceThemesSheet extends ConsumerWidget {
  const _PieceThemesSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final settings = ref.watch(appSettingsProvider);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Text(
                'Piece styles',
                style: TextStyle(
                  fontSize: 19,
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
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final game = kAllGames[index];
                  final active = settings.pieceThemeFor(game.id);
                  return Material(
                    color: palette.surfaceElevated,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              GameIcon(game: game, size: 28),
                              const SizedBox(width: 10),
                              Text(
                                game.name,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: palette.textStrong,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final option in game.pieceThemes)
                                ChoiceChip(
                                  label: Text(option.label),
                                  selected: active == option.value,
                                  visualDensity: VisualDensity.compact,
                                  onSelected: (_) {
                                    AppHaptics.selection(ref);
                                    ref
                                        .read(appSettingsProvider.notifier)
                                        .setPieceTheme(game.id, option.value);
                                  },
                                ),
                            ],
                          ),
                        ],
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
