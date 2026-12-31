# Vaibhav Games — Android App

Offline-first Android app version of **[vaibhavgames.github.io](https://vaibhavgames.github.io/)**, built with **Flutter** and inspired by **[lichess-org/mobile](https://github.com/lichess-org/mobile)**.

Every game, AI engine (including **Stockfish 19 lite**, **Arimaa `bot_sharp`**, and **Draughts Scan 3.1** WASM engines), clock, replay viewer, rating system, and backup tool from the website is bundled locally inside the app (**~5.8 MB** of assets, **100% offline** — no accounts, ads, or internet required).

## Included Games (All 8)

| Game | Engine | Key Features |
|---|---|---|
| **Chess** | Stockfish 19 (WASM) | Levels 1–8, clocks (`3+2`, `5+0`, `10+5`), FEN/PGN export, replay, takeback, flip board |
| **Arimaa** | `bot_sharp` (WASM) | 4-step push/pull turns, traps, freezing, custom setup, Levels 1–8, replay |
| **Draughts** | Scan 3.1 (WASM) | International 10×10, mandatory majority captures, clocks, PDN export, replay |
| **Tic-Tac-Toe** | Minimax (JS) | Levels 1–8, persistent X/O scoreboard, 2-player mode, replay |
| **Othello** | Alpha-Beta + Endgame Solver | 8×8 Reversi, Levels 1–8, exact endgame solver, clocks, transcript replay |
| **Connect Four** | BigInt Bitboard Solver | 7×6 gravity board, Levels 1–8, clocks, 2-player mode, replay |
| **Shogi** | Alpha-Beta AI (JS) | 9×9 Japanese Chess, piece drops, promotions, nifu & uchifuzume, English/Kanji pieces, SFEN/USI export |
| **Go** | MCTS AI (JS) | 9×9 & 13×13 boards, ko rule, area scoring, dead-group toggle, SGF export, replay |

## Feature Parity & Android Enhancements

- **Lichess-inspired mobile architecture**: structured after `lichess-org/mobile` (`model/`, `service/`, `styles/`, `view/`, `widgets/`, `tab_navigation.dart`, `tab_scaffold.dart`) with **Riverpod 3** state management and **Material 3** dark/light themes.
- **4-tab bottom navigation**:
  - **Home**: Quick Pairing grid (`3+2`, `5+0`, `10+5`, `Unlimited`, `Max AI`, `OTB`), Resume Active Games strip, all 8 games grid with live Glicko-2 ratings, and Board Theme preview card.
  - **Games**: Complete catalog with engine badges, tags, W/L/D record, and a **Setup** bottom sheet to pick mode, AI level (1–8), time control, side, board size (Go), or piece style (Shogi).
  - **Stats**: Aggregate KPIs, per-game Glicko-2 ratings with trend sparklines & calibrated engine ratings ladder (L1–L8), filterable match history with one-tap **Replay**, and JSON backup export/import.
  - **Settings**: UI Theme (Dark / Light / System), 5 classic Lichess board themes (**Brown**, **Green**, **Blue**, **Purple**, **Slate**), global sound toggle, haptic feedback, keep screen awake, compact game chrome toggle, data reset, and source links.
- **Zero-compromise offline WASM hosting**: an in-process loopback `HttpServer` (`127.0.0.1:17321`, with random-port fallback) serves bundled `assets/web/` files with `application/wasm` MIME types so Web Workers and single-threaded WASM engines run identically to the web.
- **Full bidirectional state sync**: `android-bridge.js` synchronously seeds `localStorage` from Flutter's durable `SharedPreferences` store on every load (preventing theme flash and surviving port changes) and syncs ratings, history, preferences, active games, and theme changes back to Flutter in real time.
- **Website-compatible backups**: JSON exports/imports use the exact `vaibhav_games_data_v1` schema from `vaibhavgames.github.io`, shared via Android's native Share sheet and imported via the system file picker.

## Project Structure

```text
lib/
  main.dart                     # Entry point & ProviderScope
  src/
    app.dart                    # Root MaterialApp & server warmup
    constants.dart              # App constants, keys, Glicko-2 defaults
    tab_navigation.dart         # BottomTab enum & Riverpod tab state
    tab_scaffold.dart           # NavigationBar + IndexedStack + back handling
    theme.dart                  # Lichess dark & light ThemeData
    model/                      # GameMeta, ArcadeStore, Glicko2Helper, AppSettings, GameLaunchConfig
    service/                    # LocalAssetServer, ArcadeRepository, SettingsRepository, ShareService
    styles/                     # VaibhavColors, VaibhavBoardTheme, Styles
    widgets/                    # GameIcon, MiniBoardPreview, RatingBadge, RatingSparkline, QuickLaunchSheet
    view/
      home/home_screen.dart
      games/games_screen.dart
      stats/stats_screen.dart
      settings/settings_screen.dart
      play/game_webview_screen.dart
assets/web/                     # Bundled vaibhavgames.github.io games, WASM engines, android-bridge.js
```

## Development & Building

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

The built release APK is output to `build/app/outputs/flutter-apk/app-release.apk`.

## License

MIT License — see [LICENSE](LICENSE).