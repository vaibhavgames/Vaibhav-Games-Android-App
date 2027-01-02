import 'package:flutter/foundation.dart';

@immutable
class GameSideOption {
  const GameSideOption({required this.value, required this.label});

  final String value;
  final String label;
}

@immutable
class GameMeta {
  const GameMeta({
    required this.id,
    required this.name,
    required this.shortName,
    required this.description,
    required this.engineName,
    required this.engineBadge,
    required this.tags,
    required this.hasClock,
    required this.colorPrefKey,
    required this.defaultColor,
    required this.sideOptions,
    required this.svgIcon,
    this.variants = const [],
    this.defaultVariant,
    this.hasShogiPieceSet = false,
    this.pieceThemes = const [],
    this.defaultPieceTheme = 'classic',
  });

  final String id;
  final String name;
  final String shortName;
  final String description;
  final String engineName;
  final String engineBadge;
  final List<String> tags;
  final bool hasClock;
  final String colorPrefKey;
  final String defaultColor;
  final List<GameSideOption> sideOptions;
  final String svgIcon;
  final List<GameSideOption> variants;
  final String? defaultVariant;
  final bool hasShogiPieceSet;
  final List<GameSideOption> pieceThemes;
  final String defaultPieceTheme;

  bool get hasVariants => variants.length > 1;
}

const List<GameMeta> kAllGames = [
  GameMeta(
    id: 'chess',
    name: 'Chess',
    shortName: 'Chess',
    description:
        'Classic 8×8 chess powered by Stockfish 19 WASM (Levels 1–8), clocks, FEN/PGN export, and replay.',
    engineName: 'Stockfish 19',
    engineBadge: 'WASM',
    tags: ['Stockfish 19', 'Clocks', 'FEN / PGN'],
    hasClock: true,
    colorPrefKey: 'humanColor',
    defaultColor: 'w',
    sideOptions: [
      GameSideOption(value: 'w', label: 'White'),
      GameSideOption(value: 'b', label: 'Black'),
    ],
    defaultPieceTheme: 'cburnett',
    pieceThemes: [
      GameSideOption(value: 'cburnett', label: 'CBurnett'),
      GameSideOption(value: 'letter', label: 'Letters'),
      GameSideOption(value: 'merida', label: 'Merida'),
      GameSideOption(value: 'geometric', label: 'Geometric'),
      GameSideOption(value: 'neo', label: 'Neo'),
      GameSideOption(value: 'outline', label: 'Outline'),
    ],
    svgIcon: '''
<svg viewBox="0 0 45 45" fill="none" xmlns="http://www.w3.org/2000/svg">
  <path d="M22 10c10.5 1 16.5 8 16 29H15c0-9 10-6.5 8-21" fill="#e6e3df" stroke="#161512" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
  <path d="M24 18c.38 2.91-5.55 7.37-8 9-3 2-2.82 4.34-5 4-1.042-.94 1.41-3.04 0-3-1 0 .19 1.23-1 2-1 0-4.003 1-4-4 0-2 6-12 6-12s1.89-1.9 2-3.5c-.73-.994-.5-2-.5-3 1-1 3 2.5 3 2.5h2s.78-1.992 2.5-3c1 0 1 3 1 3" fill="#e6e3df" stroke="#161512" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
  <circle cx="15" cy="15.5" r="1.2" fill="#161512"/>
</svg>''',
  ),
  GameMeta(
    id: 'arimaa',
    name: 'Arimaa',
    shortName: 'Arimaa',
    description:
        '4-step push/pull tactical strategy with traps, freezing, custom setup, and bot_sharp WASM AI.',
    engineName: 'bot_sharp',
    engineBadge: 'WASM',
    tags: ['bot_sharp', '4-Step Turns', 'Custom Setup'],
    hasClock: false,
    colorPrefKey: 'humanColor',
    defaultColor: 'g',
    sideOptions: [
      GameSideOption(value: 'g', label: 'Gold'),
      GameSideOption(value: 's', label: 'Silver'),
    ],
    defaultPieceTheme: 'classic',
    pieceThemes: [
      GameSideOption(value: 'classic', label: 'Classic'),
      GameSideOption(value: 'letter', label: 'Letters'),
      GameSideOption(value: 'minimal', label: 'Minimal'),
      GameSideOption(value: 'bold', label: 'Bold'),
      GameSideOption(value: 'wooden', label: 'Wood'),
    ],
    svgIcon: '''
<svg viewBox="0 0 32 32" fill="none" xmlns="http://www.w3.org/2000/svg">
  <path d="M8 9c-3 0-5 3-5 6.5S5 21 7.5 21c1 0 1.5-.5 1.5-1.5V12c0-1.5-.2-3-1-3zm16 0c-.8 0-1 1.5-1 3v7.5c0 1 .5 1.5 1.5 1.5C27 21 29 19 29 15.5S27 9 24 9z" fill="#d59120"/>
  <path d="M10 10c0-3 2.5-5 6-5s6 2 6 5v7c0 2.5-1.5 4.5-3.5 5.2v4.3c0 1.6-1.2 2.5-2.5 2.5-1.5 0-2.5-1-2.5-2.5 0-.8.5-1.2 1.1-1.2s.9.4.9.9c0 .4.2.7.5.7s.5-.3.5-.8v-3.9C11.5 21.5 10 19.5 10 17v-7z" fill="#f0d9b5" stroke="#bf811d" stroke-width="1.2"/>
</svg>''',
  ),
  GameMeta(
    id: 'draughts',
    name: 'Draughts',
    shortName: 'Draughts',
    description:
        'International 10×10 draughts with mandatory majority captures, Scan 3.1 WASM AI, and PDN export.',
    engineName: 'Scan 3.1',
    engineBadge: 'WASM',
    tags: ['10×10', 'Scan 3.1', 'PDN'],
    hasClock: true,
    colorPrefKey: 'humanColor',
    defaultColor: 'w',
    sideOptions: [
      GameSideOption(value: 'w', label: 'White'),
      GameSideOption(value: 'b', label: 'Black'),
    ],
    variants: [GameSideOption(value: 'international', label: 'International 10×10')],
    defaultVariant: 'international',
    defaultPieceTheme: 'classic',
    pieceThemes: [
      GameSideOption(value: 'classic', label: 'Classic'),
      GameSideOption(value: 'flat', label: 'Flat'),
      GameSideOption(value: 'letter', label: 'Letters'),
      GameSideOption(value: 'wood', label: 'Wood'),
      GameSideOption(value: 'contrast', label: 'Contrast'),
    ],
    svgIcon: '''
<svg viewBox="0 0 45 45" fill="none" xmlns="http://www.w3.org/2000/svg">
  <circle cx="22.5" cy="22.5" r="16.5" fill="#e6e3df" stroke="#5c5954" stroke-width="2"/>
  <circle cx="22.5" cy="22.5" r="12" fill="#f5f3f0" stroke="#b5b1aa" stroke-width="1.4"/>
  <path d="M13.5 27.5h18l1.8-9-5.2 3.8L22.5 14l-5.6 8.3-5.2-3.8 1.8 9z" fill="#d59120" stroke="#5e3a06" stroke-width="1.3" stroke-linejoin="round"/>
  <rect x="13.5" y="28.5" width="18" height="2.6" rx="1" fill="#bf811d" stroke="#5e3a06" stroke-width="1"/>
</svg>''',
  ),
  GameMeta(
    id: 'tic-tac-toe',
    name: 'Tic-Tac-Toe',
    shortName: 'Tic-Tac-Toe',
    description:
        'Fast 3×3 classic with Minimax AI (Levels 1–8), persistent X/O scoreboard, and replay.',
    engineName: 'Minimax',
    engineBadge: 'Dart',
    tags: ['3×3', 'Scoreboard', '2 Players'],
    hasClock: false,
    colorPrefKey: 'humanSymbol',
    defaultColor: 'X',
    sideOptions: [
      GameSideOption(value: 'X', label: 'X (First)'),
      GameSideOption(value: 'O', label: 'O (Second)'),
    ],
    defaultPieceTheme: 'classic',
    pieceThemes: [
      GameSideOption(value: 'classic', label: 'Classic'),
      GameSideOption(value: 'letter', label: 'Letters'),
      GameSideOption(value: 'brush', label: 'Brush'),
      GameSideOption(value: 'neon', label: 'Neon'),
      GameSideOption(value: 'minimal', label: 'Minimal'),
    ],
    svgIcon: '''
<svg viewBox="0 0 32 32" fill="none" xmlns="http://www.w3.org/2000/svg">
  <path d="M5 10l9 9M14 10l-9 9" stroke="#3692e7" stroke-width="3.2" stroke-linecap="round"/>
  <circle cx="23" cy="14.5" r="5" stroke="#c33" stroke-width="3.2"/>
</svg>''',
  ),
  GameMeta(
    id: 'othello',
    name: 'Othello',
    shortName: 'Othello',
    description:
        'Classic 8×8 Reversi with Alpha-Beta AI (Levels 1–8), exact endgame solver, clocks, and replay.',
    engineName: 'Alpha-Beta + Solver',
    engineBadge: 'Dart',
    tags: ['8×8', 'Endgame Solver', 'Clocks'],
    hasClock: true,
    colorPrefKey: 'humanColor',
    defaultColor: 'b',
    sideOptions: [
      GameSideOption(value: 'b', label: 'Black'),
      GameSideOption(value: 'w', label: 'White'),
    ],
    defaultPieceTheme: 'classic',
    pieceThemes: [
      GameSideOption(value: 'classic', label: 'Classic'),
      GameSideOption(value: 'flat', label: 'Flat'),
      GameSideOption(value: 'letter', label: 'Letters'),
      GameSideOption(value: 'wood', label: 'Wood'),
      GameSideOption(value: 'contrast', label: 'Contrast'),
    ],
    svgIcon: '''
<svg viewBox="0 0 32 32" fill="none" xmlns="http://www.w3.org/2000/svg">
  <rect x="2" y="2" width="28" height="28" rx="4" fill="#237446" stroke="#144d2e" stroke-width="1.6"/>
  <circle cx="11.5" cy="11.5" r="4.5" fill="#181818" stroke="#050505" stroke-width="1"/>
  <circle cx="20.5" cy="11.5" r="4.5" fill="#f5f3f0" stroke="#999" stroke-width="1"/>
  <circle cx="11.5" cy="20.5" r="4.5" fill="#f5f3f0" stroke="#999" stroke-width="1"/>
  <circle cx="20.5" cy="20.5" r="4.5" fill="#181818" stroke="#050505" stroke-width="1"/>
</svg>''',
  ),
  GameMeta(
    id: 'connect-four',
    name: 'Connect Four',
    shortName: 'Connect 4',
    description:
        '7×6 gravity strategy powered by a BigInt bitboard solver (Levels 1–8), clocks, and replay.',
    engineName: 'Bitboard Solver',
    engineBadge: 'Dart',
    tags: ['Bitboard Solver', '7×6', 'Clocks'],
    hasClock: true,
    colorPrefKey: 'humanColor',
    defaultColor: 'r',
    sideOptions: [
      GameSideOption(value: 'r', label: 'Red'),
      GameSideOption(value: 'y', label: 'Yellow'),
    ],
    defaultPieceTheme: 'classic',
    pieceThemes: [
      GameSideOption(value: 'classic', label: 'Classic'),
      GameSideOption(value: 'flat', label: 'Flat'),
      GameSideOption(value: 'letter', label: 'Letters'),
      GameSideOption(value: 'pattern', label: 'Pattern'),
      GameSideOption(value: 'glass', label: 'Glass'),
    ],
    svgIcon: '''
<svg viewBox="0 0 32 32" fill="none" xmlns="http://www.w3.org/2000/svg">
  <rect x="2" y="4" width="28" height="24" rx="4" fill="#1e4ea1" stroke="#12336e" stroke-width="1.6"/>
  <circle cx="9.5" cy="12" r="3.4" fill="#e13d3d"/>
  <circle cx="16" cy="12" r="3.4" fill="#f2c938"/>
  <circle cx="22.5" cy="12" r="3.4" fill="#12213d"/>
  <circle cx="9.5" cy="20.5" r="3.4" fill="#f2c938"/>
  <circle cx="16" cy="20.5" r="3.4" fill="#e13d3d"/>
  <circle cx="22.5" cy="20.5" r="3.4" fill="#e13d3d"/>
</svg>''',
  ),
  GameMeta(
    id: 'shogi',
    name: 'Shogi',
    shortName: 'Shogi',
    description:
        '9×9 Japanese Chess with piece drops, promotions, nifu & uchifuzume rules, SFEN/USI export, and 8-level AI.',
    engineName: 'Alpha-Beta AI',
    engineBadge: 'Dart',
    tags: ['Piece Drops', 'SFEN / USI', 'Clocks'],
    hasClock: true,
    colorPrefKey: 'humanColor',
    defaultColor: 'b',
    sideOptions: [
      GameSideOption(value: 'b', label: 'Sente (Black)'),
      GameSideOption(value: 'w', label: 'Gote (White)'),
    ],
    hasShogiPieceSet: true,
    defaultPieceTheme: 'english',
    pieceThemes: [
      GameSideOption(value: 'english', label: 'English'),
      GameSideOption(value: 'kanji', label: 'Kanji'),
      GameSideOption(value: 'kanji2', label: '2-Kanji'),
      GameSideOption(value: 'letter', label: 'Letters'),
      GameSideOption(value: 'symbol', label: 'Arrows'),
    ],
    svgIcon: '''
<svg viewBox="0 0 32 32" fill="none" xmlns="http://www.w3.org/2000/svg">
  <polygon points="16,3 26,9 28,28 4,28 6,9" fill="#efd296" stroke="#8a6431" stroke-width="1.6" stroke-linejoin="round"/>
  <path d="M10.5 11.5h11M16 11.5v13M11.5 17.5h9M9.5 24.5h13" stroke="#1c160d" stroke-width="2.1" stroke-linecap="round"/>
</svg>''',
  ),
  GameMeta(
    id: 'go',
    name: 'Go',
    shortName: 'Go',
    description:
        '9×9 & 13×13 Go (Baduk / Weiqi) with ko rule, area scoring, dead-group toggle, SGF export, and MCTS AI.',
    engineName: 'MCTS AI',
    engineBadge: 'Dart',
    tags: ['9×9 / 13×13', 'SGF', 'MCTS AI'],
    hasClock: true,
    colorPrefKey: 'humanColor',
    defaultColor: 'b',
    sideOptions: [
      GameSideOption(value: 'b', label: 'Black'),
      GameSideOption(value: 'w', label: 'White'),
    ],
    variants: [
      GameSideOption(value: '9x9', label: '9×9'),
      GameSideOption(value: '13x13', label: '13×13'),
    ],
    defaultVariant: '9x9',
    defaultPieceTheme: 'classic',
    pieceThemes: [
      GameSideOption(value: 'classic', label: 'Classic'),
      GameSideOption(value: 'flat', label: 'Flat'),
      GameSideOption(value: 'letter', label: 'Letters'),
      GameSideOption(value: 'jade', label: 'Jade'),
      GameSideOption(value: 'contrast', label: 'Contrast'),
    ],
    svgIcon: '''
<svg viewBox="0 0 32 32" fill="none" xmlns="http://www.w3.org/2000/svg">
  <rect x="2" y="2" width="28" height="28" rx="3" fill="#d9b25f" stroke="#7d5c24" stroke-width="1.6"/>
  <path d="M10 2v28M22 2v28M2 10h28M2 22h28" stroke="#5a3f15" stroke-width="1"/>
  <circle cx="10" cy="10" r="4.6" fill="#161616"/>
  <circle cx="22" cy="22" r="4.6" fill="#f5f3f0" stroke="#777" stroke-width="1"/>
</svg>''',
  ),
];

GameMeta? findGameMeta(String id) {
  for (final game in kAllGames) {
    if (game.id == id) return game;
  }
  return null;
}
