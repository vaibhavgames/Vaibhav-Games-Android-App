import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/constants.dart';
import 'package:vaibhav_games/src/model/game_meta.dart';
import 'package:vaibhav_games/src/service/arcade_repository.dart';
import 'package:vaibhav_games/src/service/settings_repository.dart';
import 'package:vaibhav_games/src/service/share_service.dart';
import 'package:vaibhav_games/src/styles/styles.dart';
import 'package:vaibhav_games/src/styles/vaibhav_colors.dart';
import 'package:vaibhav_games/src/widgets/mini_board_preview.dart';

/// Lichess-style grouped settings screen for theme, board palette, audio, haptics, and data.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final settings = ref.watch(appSettingsProvider);
    final store = ref.watch(arcadeStoreProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: Styles.bodyPadding,
        children: [
          _SettingsHeader('APPEARANCE'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'UI Theme',
                    style: TextStyle(
                      fontSize: 14,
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
                    onSelectionChanged: (val) => ref
                        .read(appSettingsProvider.notifier)
                        .setThemeMode(val.first),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Text(
                        'Board Theme',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: palette.textStrong,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        settings.boardTheme.label,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: palette.accent,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final theme in VaibhavBoardTheme.values)
                        InkWell(
                          onTap: () => ref
                              .read(appSettingsProvider.notifier)
                              .setBoardTheme(theme),
                          borderRadius: BorderRadius.circular(6),
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(6),
                              color: settings.boardTheme == theme
                                  ? palette.accent.withValues(alpha: 0.12)
                                  : palette.surfaceDeep,
                              border: Border.all(
                                color: settings.boardTheme == theme
                                    ? palette.accent
                                    : palette.border,
                                width: settings.boardTheme == theme ? 2 : 1,
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                MiniBoardPreview(
                                  boardTheme: theme,
                                  size: 48,
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  theme.label,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: settings.boardTheme == theme
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: palette.textStrong,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Text(
                        'Sound Pack',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: palette.textStrong,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        settings.soundPack.label,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: palette.accent,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SegmentedButton<VaibhavSoundPack>(
                    segments: [
                      for (final pack in VaibhavSoundPack.values)
                        ButtonSegment(
                          value: pack,
                          label: Text(pack.label),
                        ),
                    ],
                    selected: {settings.soundPack},
                    onSelectionChanged: (val) => ref
                        .read(appSettingsProvider.notifier)
                        .setSoundPack(val.first),
                  ),
                  const SizedBox(height: 16),
                  const _PieceThemeSettingsSection(),
                ],
              ),
            ),
          ),
          Styles.sectionSpacing,
          _SettingsHeader('GAMEPLAY'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.volume_up_rounded),
                  title: const Text('Sound effects'),
                  subtitle: const Text('Synced globally across all 8 games'),
                  value: settings.soundEnabled,
                  onChanged: (v) =>
                      ref.read(arcadeStoreProvider.notifier).setSoundEnabled(v),
                ),
                const Divider(),
                SwitchListTile(
                  secondary: const Icon(Icons.vibration_rounded),
                  title: const Text('Haptic feedback'),
                  subtitle: const Text('Subtle touch feedback on board moves'),
                  value: settings.hapticsEnabled,
                  onChanged: (v) => ref
                      .read(appSettingsProvider.notifier)
                      .setHapticsEnabled(v),
                ),
                const Divider(),
                SwitchListTile(
                  secondary: const Icon(Icons.screen_lock_portrait_rounded),
                  title: const Text('Keep screen awake'),
                  subtitle: const Text('Prevent screen dimming during matches'),
                  value: settings.keepScreenOn,
                  onChanged: (v) => ref
                      .read(appSettingsProvider.notifier)
                      .setKeepScreenOn(v),
                ),
                const Divider(),
                SwitchListTile(
                  secondary: const Icon(Icons.fullscreen_rounded),
                  title: const Text('Compact game chrome'),
                  subtitle: const Text('Hide redundant web nav bar & footer'),
                  value: settings.compactWebChrome,
                  onChanged: (v) => ref
                      .read(appSettingsProvider.notifier)
                      .setCompactWebChrome(v),
                ),
              ],
            ),
          ),
          Styles.sectionSpacing,
          _SettingsHeader('DATA & BACKUP'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.upload_file_rounded),
                  title: const Text('Export JSON backup'),
                  subtitle: Text(
                    'Compatible with vaibhavgames.github.io (${store.history.length} saved games)',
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
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.download_rounded),
                  title: const Text('Import JSON backup'),
                  subtitle: const Text('Restore ratings, stats, and history'),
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
                const Divider(),
                ListTile(
                  leading: Icon(Icons.delete_forever_rounded, color: palette.red),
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
          ),
          Styles.sectionSpacing,
          _SettingsHeader('ABOUT'),
          Card(
            child: Column(
              children: [
                const ListTile(
                  leading: Icon(Icons.info_outline_rounded),
                  title: Text(kAppName),
                  subtitle: Text(
                    'Version 1.1.0 • Offline-first board games inspired by lichess-org/mobile',
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.language_rounded),
                  title: const Text('Website'),
                  subtitle: const Text('vaibhavgames.github.io'),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 17),
                  onTap: () => ShareService.openExternalUrl(kWebsiteUrl),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.code_rounded),
                  title: const Text('Android App Source'),
                  subtitle: const Text('vaibhavgames/Vaibhav-Games-Android-App'),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 17),
                  onTap: () => ShareService.openExternalUrl(kAndroidRepoUrl),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.public_rounded),
                  title: const Text('Web App Source'),
                  subtitle: const Text('vaibhavgames/vaibhavgames.github.io'),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 17),
                  onTap: () => ShareService.openExternalUrl(kWebsiteRepoUrl),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

class _SettingsHeader extends StatelessWidget {
  const _SettingsHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 8),
      child: Text(
        title,
        style: Styles.sectionTitle.copyWith(color: context.palette.textMuted),
      ),
    );
  }
}

class _PieceThemeSettingsSection extends ConsumerStatefulWidget {
  const _PieceThemeSettingsSection();

  @override
  ConsumerState<_PieceThemeSettingsSection> createState() =>
      _PieceThemeSettingsSectionState();
}

class _PieceThemeSettingsSectionState
    extends ConsumerState<_PieceThemeSettingsSection> {
  String _selectedGameId = 'chess';

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final settings = ref.watch(appSettingsProvider);
    final game = findGameMeta(_selectedGameId) ?? kAllGames.first;
    final activeTheme = settings.pieceThemeFor(game.id);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              'Piece Theme',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: palette.textStrong,
              ),
            ),
            const Spacer(),
            DropdownButton<String>(
              value: game.id,
              isDense: true,
              underline: const SizedBox.shrink(),
              items: [
                for (final g in kAllGames)
                  DropdownMenuItem(
                    value: g.id,
                    child: Text(
                      g.shortName,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: palette.accent,
                      ),
                    ),
                  ),
              ],
              onChanged: (next) {
                if (next != null) setState(() => _selectedGameId = next);
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final option in game.pieceThemes)
              ChoiceChip(
                label: Text(option.label),
                selected: activeTheme == option.value,
                onSelected: (_) => ref
                    .read(appSettingsProvider.notifier)
                    .setPieceTheme(game.id, option.value),
              ),
          ],
        ),
      ],
    );
  }
}
