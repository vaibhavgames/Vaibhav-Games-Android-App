import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// Native vector SVG chess pieces supporting all 6 themes from
/// `vaibhavgames.github.io`: `cburnett`, `merida`, `geometric`, `neo`,
/// `letter`, and `outline`.
class ChessPieceWidget extends StatelessWidget {
  const ChessPieceWidget({
    super.key,
    required this.color, // 'w' | 'b'
    required this.type, // P, N, B, R, Q, K
    required this.theme,
    this.size,
  });

  final String color;
  final String type;
  final String theme;
  final double? size;

  static final Map<String, String> _svgCache = {};

  @override
  Widget build(BuildContext context) {
    final key = '$theme:$color:$type';
    final svg = _svgCache.putIfAbsent(key, () => _buildSvg(color, type, theme));
    return SvgPicture.string(
      svg,
      width: size,
      height: size,
      fit: BoxFit.contain,
    );
  }

  static String _buildSvg(String color, String type, String theme) {
    final t = type.toUpperCase();
    return switch (theme) {
      'letter' => _letter(color, t),
      'merida' => _merida(color, t),
      'geometric' => _geometric(color, t),
      'neo' => _neo(color, t),
      'outline' => _outline(color, t),
      _ => _cburnett(color, t),
    };
  }

  static String _cburnett(String color, String type) {
    final fill = color == 'w' ? '#ffffff' : '#000000';
    final inner = color == 'w' ? '#000000' : '#ececec';
    final shape = switch (type) {
      'P' =>
        '<path d="M22.5 9c-2.21 0-4 1.79-4 4 0 .89.29 1.71.78 2.38C17.33 16.5 16 18.59 16 21c0 2.03.94 3.84 2.41 5.03-3 1.06-7.41 5.55-7.41 13.47h23c0-7.92-4.41-12.41-7.41-13.47 1.47-1.19 2.41-3 2.41-5.03 0-2.41-1.33-4.5-3.28-5.62.49-.67.78-1.49.78-2.38 0-2.21-1.79-4-4-4z" fill="$fill" stroke="#000000" stroke-width="1.7" stroke-linecap="round"/>',
      'R' =>
        '<g fill="$fill" stroke="#000000" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M9 39h27v-3H9v3zM12 36v-4h21v4H12zM11 14V9h4v2h5V9h5v2h5V9h4v5"/><path d="M34 14l-3 3H14l-3-3"/><path d="M31 17v12.5H14V17"/><path d="M31 29.5l1.5 2.5h-20l1.5-2.5"/><path d="M11 14h23" fill="none" stroke="$inner"/></g>',
      'N' =>
        '<g fill="$fill" stroke="#000000" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M22 10c10.5 1 16.5 8 16 29H15c0-9 10-6.5 8-21"/><path d="M24 18c.38 2.91-5.55 7.37-8 9-3 2-2.82 4.34-5 4-1.042-.94 1.41-3.04 0-3-1 0 .19 1.23-1 2-1 0-4.003 1-4-4 0-2 6-12 6-12s1.89-1.9 2-3.5c-.73-.994-.5-2-.5-3 1-1 3 2.5 3 2.5h2s.78-1.992 2.5-3c1 0 1 3 1 3"/><circle cx="15" cy="15.5" r="0.8" fill="$inner" stroke="none"/></g>',
      'B' =>
        '<g fill="$fill" stroke="#000000" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M9 36c3.39-.97 10.11.43 13.5-2 3.39 2.43 10.11 1.03 13.5 2 0 0 1.65.54 3 2-.68.97-1.65.99-3 .5-3.39-.97-10.11.46-13.5-1-3.39 1.46-10.11.03-13.5 1-1.354.49-2.323.47-3-.5 1.354-1.94 3-2 3-2z"/><path d="M15 32c2.5 2.5 12.5 2.5 15 0 .5-1.5 0-2 0-2 0-2.5-2.5-4-2.5-4 5.5-1.5 6-11.5-5-15.5-11 4-10.5 14-5 15.5 0 0-2.5 1.5-2.5 4 0 0-.5.5 0 2z"/><circle cx="22.5" cy="8" r="2.5"/><path d="M17.5 26h10M15 30h15m-7.5-14.5v5M20 18h5" fill="none" stroke="$inner"/></g>',
      'Q' =>
        '<g fill="$fill" stroke="#000000" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><circle cx="6" cy="12" r="2.5"/><circle cx="14" cy="9" r="2.5"/><circle cx="22.5" cy="8" r="2.5"/><circle cx="31" cy="9" r="2.5"/><circle cx="39" cy="12" r="2.5"/><path d="M9 26c8.5-1.5 21-1.5 27 0l2-12-7 11V11l-5.5 13.5-3-15-3 15-5.5-13.5V25L7 14l2 12z"/><path d="M9 26c0 2 1.5 2 2.5 4 1 1.5 1 1 .5 3.5-1.5 1-1.5 2.5-1.5 2.5-1.5 1.5.5 2.5.5 2.5 6.5 1 16.5 1 23 0 0 0 1.5-1 0-2.5 0 0 .5-1.5-1-2.5-.5-2.5-.5-2 .5-3.5 1-2 2.5-2 2.5-4-8.5-1.5-18.5-1.5-27 0z"/></g>',
      'K' =>
        '<g fill="$fill" stroke="#000000" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M22.5 11.63V6M20 8h5" fill="none" stroke="#000000" stroke-width="1.8"/><path d="M22.5 25s4.5-7.5 3-10.5c0 0-1-2.5-3-2.5s-3 2.5-3 2.5c-1.5 3 3 10.5 3 10.5"/><path d="M11.5 37c5.5 3.5 15.5 3.5 21 0v-7s9-4.5 6-10.5c-4-6.5-13.5-3.5-16 4V27v-3.5c-3.5-7.5-13-10.5-16-4-3 6 5 10 5 10V37z"/><path d="M11.5 30c5.5-3 15.5-3 21 0m-21 3.5c5.5-3 15.5-3 21 0m-21 3.5c5.5-3 15.5-3 21 0" fill="none" stroke="$inner"/></g>',
      _ => '',
    };
    return '<svg viewBox="0 0 45 45" xmlns="http://www.w3.org/2000/svg">$shape</svg>';
  }

  static String _letter(String color, String type) {
    final isW = color == 'w';
    final bg = isW ? '#fffdf7' : '#1c1917';
    final stroke = isW ? '#1f1c18' : '#f5f1e8';
    final ring = isW ? '#b0a695' : '#44403c';
    final text = isW ? '#181512' : '#faf7f0';
    return '<svg viewBox="0 0 45 45" xmlns="http://www.w3.org/2000/svg">'
        '<rect x="4.5" y="4.5" width="36" height="36" rx="7" fill="$bg" stroke="$stroke" stroke-width="2.4"/>'
        '<rect x="7.5" y="7.5" width="30" height="30" rx="5" fill="none" stroke="$ring" stroke-width="1"/>'
        '<text x="22.5" y="30.5" text-anchor="middle" font-family="sans-serif" font-size="24" font-weight="800" fill="$text">$type</text>'
        '</svg>';
  }

  static String _geometric(String color, String type) {
    final isW = color == 'w';
    final fill = isW ? '#fffcf5' : '#1e1e20';
    final stroke = isW ? '#1a1a1c' : '#f4f1ea';
    final accent = isW ? '#d4c8b2' : '#404045';
    final shape = switch (type) {
      'P' =>
        '<circle cx="22.5" cy="15.5" r="5.5"/><path d="M13 36c0-6.5 4.2-11 9.5-11s9.5 4.5 9.5 11z"/>',
      'R' =>
        '<rect x="11" y="10" width="23" height="7" rx="1.5"/><rect x="14.5" y="17" width="16" height="14"/><rect x="10" y="31" width="25" height="6" rx="1.5"/><path d="M17 10v3M22.5 10v3M28 10v3" stroke="$accent" stroke-width="2.2"/>',
      'N' =>
        '<path d="M13 36l2-15 6-11h11l2 6-6 3 4 17z"/><circle cx="24" cy="15" r="1.5" fill="$accent" stroke="none"/><rect x="11" y="33" width="23" height="5" rx="1.5"/>',
      'B' =>
        '<polygon points="22.5,7 33,22 22.5,33 12,22"/><rect x="12" y="32" width="21" height="5.5" rx="1.5"/><line x1="22.5" y1="15" x2="22.5" y2="23" stroke="$accent" stroke-width="2.4"/><line x1="18.5" y1="19" x2="26.5" y2="19" stroke="$accent" stroke-width="2.4"/>',
      'Q' =>
        '<polygon points="8,14 15,24 22.5,10 30,24 37,14 33,31 12,31"/><rect x="10.5" y="31" width="24" height="6" rx="1.5"/><circle cx="22.5" cy="9" r="2.4"/><circle cx="8" cy="13" r="2.1"/><circle cx="37" cy="13" r="2.1"/>',
      'K' =>
        '<rect x="20.7" y="5.5" width="3.6" height="10" rx="1"/><rect x="16.5" y="8.8" width="12" height="3.4" rx="1"/><path d="M11 31c0-8 5-15.5 11.5-15.5S34 23 34 31z"/><rect x="10" y="31" width="25" height="6.5" rx="1.5"/><line x1="14" y1="27" x2="31" y2="27" stroke="$accent" stroke-width="2"/>',
      _ => '',
    };
    return '<svg viewBox="0 0 45 45" xmlns="http://www.w3.org/2000/svg"><g fill="$fill" stroke="$stroke" stroke-width="2.1" stroke-linejoin="round" stroke-linecap="round">$shape</g></svg>';
  }

  static String _merida(String color, String type) {
    final isW = color == 'w';
    final fill = isW ? '#f8f4e8' : '#22201d';
    const stroke = '#111111';
    final detail = isW ? '#1a1815' : '#efe9d8';
    final shape = switch (type) {
      'P' =>
        '<path d="M22.5 8.5c-2.6 0-4.6 2-4.6 4.5 0 1 .4 2 1 2.7-2.4 1.1-3.9 3.3-3.9 5.8 0 2.3 1.2 4.3 3 5.5-4.3 1.6-7.4 5.8-7.4 11.2v1.3h23.8v-1.3c0-5.4-3.1-9.6-7.4-11.2 1.8-1.2 3-3.2 3-5.5 0-2.5-1.5-4.7-3.9-5.8.6-.7 1-1.7 1-2.7 0-2.5-2-4.5-4.6-4.5z"/>',
      'R' =>
        '<path d="M10 39.5h25v-4.2l-2.6-2.5V16.8l3.1-3.2V8.2h-4.6v2.8h-4.2V8.2h-8.4v2.8h-4.2V8.2H9.5v5.4l3.1 3.2v16L10 35.3z"/><path d="M12.6 16.8h19.8M12.6 32.8h19.8" fill="none" stroke="$detail" stroke-width="1.6"/>',
      'N' =>
        '<path d="M21 9.5c9.8.6 15.8 7.2 16 29.8H12.5c0-8.2 8.2-6.8 6.8-18.8-2.6 1.8-5.5 4.8-8.2 5.4-2.1.4-4-1.3-4.2-3.4-.2-2.2 1.2-3.8 2.8-5.5 1.8-1.9 3-4.7 4-7.5l2.2-2.2 2.2 2.2z"/><circle cx="15.5" cy="14.5" r="1.4" fill="$detail" stroke="none"/><path d="M12 36h24.5" fill="none" stroke="$detail" stroke-width="1.6"/>',
      'B' =>
        '<path d="M22.5 5.5c-1.8 0-3.2 1.4-3.2 3.1 0 .8.3 1.5.8 2-5.6 3.5-8.4 9.5-5.7 15.8l-1.8 3.6c-.4.9.1 2 1.1 2.2l1.8.4c-2.6 1.6-5.2 2.6-7.6 3.1l1.2 3.4c4.5-1.1 9-1.2 13.4-.1 4.4-1.1 8.9-1 13.4.1l1.2-3.4c-2.4-.5-5-1.5-7.6-3.1l1.8-.4c1-.2 1.5-1.3 1.1-2.2l-1.8-3.6c2.7-6.3-.1-12.3-5.7-15.8.5-.5.8-1.2.8-2 0-1.7-1.4-3.1-3.2-3.1z"/><path d="M22.5 16.5v6.5M19.2 19.8h6.6M15.8 28.5h13.4" fill="none" stroke="$detail" stroke-width="1.9"/>',
      'Q' =>
        '<circle cx="6.8" cy="12" r="2.7"/><circle cx="14.5" cy="8.5" r="2.7"/><circle cx="22.5" cy="7" r="2.7"/><circle cx="30.5" cy="8.5" r="2.7"/><circle cx="38.2" cy="12" r="2.7"/><path d="M10.2 31.8l-2.6-17.2 7.5 10.6L15 11.4l5.4 13.1 2.1-14.6 2.1 14.6L30 11.4l-.1 13.8 7.5-10.6-2.6 17.2c-1.8 1.4-2.2 3.2-1.8 5.2-6.8 2.2-14.2 2.2-21 0 .4-2 0-3.8-1.8-5.2z"/><path d="M12.2 32.5c6.7-1.5 13.9-1.5 20.6 0" fill="none" stroke="$detail" stroke-width="1.6"/>',
      'K' =>
        '<path d="M22.5 5v7.5M18.8 8.3h7.4" fill="none" stroke="$stroke" stroke-width="2.4" stroke-linecap="round"/><path d="M22.5 12.8c-2.5 0-4.2 2.5-3.2 5.8-5.4-4-12.3-1-12.3 5.2 0 4.5 2.8 7.5 5.6 9.2v5.4c6.6 2.6 13.2 2.6 19.8 0V33c2.8-1.7 5.6-4.7 5.6-9.2 0-6.2-6.9-9.2-12.3-5.2 1-3.3-.7-5.8-3.2-5.8z"/><path d="M12.6 32.6c6.6-2.2 13.2-2.2 19.8 0M12.6 36c6.6-2.2 13.2-2.2 19.8 0M22.5 18.6V31" fill="none" stroke="$detail" stroke-width="1.6"/>',
      _ => '',
    };
    return '<svg viewBox="0 0 45 45" xmlns="http://www.w3.org/2000/svg"><g fill="$fill" stroke="$stroke" stroke-width="2.2" stroke-linejoin="round" stroke-linecap="round">$shape</g></svg>';
  }

  static String _neo(String color, String type) {
    final isW = color == 'w';
    final fill = isW ? '#ffffff' : '#2f2e2b';
    final shadow = isW ? '#d7d2c8' : '#181715';
    final stroke = isW ? '#3b3731' : '#11100e';
    final hi = isW ? '#3b3731' : '#dcd7cc';
    final shape = switch (type) {
      'P' =>
        '<circle cx="22.5" cy="14" r="5.5"/><path d="M17.5 19.5h10l1.8 6c3.2 1.8 4.9 6.2 4.9 11.8H10.8c0-5.6 1.7-10 4.9-11.8z"/><path d="M12 35h21" stroke="$shadow" stroke-width="2.4" fill="none"/>',
      'R' =>
        '<rect x="11" y="9" width="23" height="8" rx="2"/><rect x="14.5" y="17" width="16" height="14"/><path d="M10.5 31h24l1.5 6.5h-27z"/><path d="M17.5 9v4M22.5 9v4M27.5 9v4" stroke="$stroke" stroke-width="2" fill="none"/><path d="M15.5 24h14" stroke="$hi" stroke-width="1.5" fill="none" opacity="0.5"/>',
      'N' =>
        '<path d="M22.5 9c8.5.5 14 7.5 13.5 28.5H12.5c0-7.5 7-6.5 6.5-15.5-2.5 1.5-5.5 4.2-8.2 3.2-2.2-.8-2.6-3.7-1.2-5.7 2-3 4.5-4.8 5.4-8.2.5-2.1 2.2-2.8 4.5-2.3h3z"/><circle cx="15.8" cy="15.5" r="1.4" fill="$hi" stroke="none"/>',
      'B' =>
        '<circle cx="22.5" cy="8.5" r="2.8"/><path d="M22.5 11.8c-6.5 3.6-8.8 11-5.5 18.2h11c3.3-7.2 1-14.6-5.5-18.2z"/><path d="M11 35c3.5-2 7.5-3 11.5-3s8 1 11.5 3l-1.5 3.2h-20z"/><path d="M22.5 17.5v7M19 21h7" stroke="$hi" stroke-width="2" fill="none"/>',
      'Q' =>
        '<circle cx="7.5" cy="12.5" r="2.4"/><circle cx="15" cy="9.5" r="2.4"/><circle cx="22.5" cy="7.5" r="2.4"/><circle cx="30" cy="9.5" r="2.4"/><circle cx="37.5" cy="12.5" r="2.4"/><path d="M11 31.5l-2.8-16 8.3 9.5L15 11.5 22.5 24 30 11.5 28.5 25l8.3-9.5-2.8 16z"/><rect x="11" y="31.5" width="23" height="6" rx="2.5"/>',
      'K' =>
        '<path d="M22.5 5v7M19 8.5h7" fill="none" stroke="$stroke" stroke-width="2.5"/><path d="M22.5 13c-6.5 0-12.5 5-12.5 12 0 4.5 2.4 7.5 4.5 8.8v4.2h16v-4.2c2.1-1.3 4.5-4.3 4.5-8.8 0-7-6-12-12.5-12z"/><path d="M14.5 32h16" stroke="$hi" stroke-width="1.8" fill="none"/>',
      _ => '',
    };
    return '<svg viewBox="0 0 45 45" xmlns="http://www.w3.org/2000/svg"><g fill="$fill" stroke="$stroke" stroke-width="1.9" stroke-linejoin="round" stroke-linecap="round">$shape</g></svg>';
  }

  static String _outline(String color, String type) {
    final isW = color == 'w';
    final stroke = isW ? '#1a1815' : '#0b0b0c';
    final bg = isW ? 'rgba(255,253,245,0.88)' : 'rgba(22,20,18,0.82)';
    final line = isW ? '#1a1815' : '#f5f1e6';
    final shape = switch (type) {
      'P' =>
        '<circle cx="22.5" cy="14" r="5"/><path d="M13 37c0-7 4-13 9.5-13S32 30 32 37z"/>',
      'R' =>
        '<path d="M11 9h4v3h5V9h5v3h5V9h4v7l-3 3v12l3 3v4H11v-4l3-3V19l-3-3z"/>',
      'N' =>
        '<path d="M14 37l1.5-14 4-12 12-1 2.5 6-5.5 3 4.5 18z"/><circle cx="22" cy="15" r="1.4" fill="$line" stroke="none"/>',
      'B' =>
        '<circle cx="22.5" cy="8.5" r="2.2"/><path d="M22.5 11.5c-7 4.2-8.8 11.5-5.5 19.5h11c3.3-8 1.5-15.3-5.5-19.5z"/><path d="M12 37l2-5h17l2 5z"/><path d="M22.5 18v7M19 21.5h7"/>',
      'Q' =>
        '<path d="M8 14l7 10 7.5-13 7.5 13 7-10-3 18H11z"/><rect x="11" y="32" width="23" height="5" rx="1"/><circle cx="22.5" cy="9" r="2"/><circle cx="8" cy="13" r="1.8"/><circle cx="37" cy="13" r="1.8"/>',
      'K' =>
        '<path d="M22.5 5.5v7M19 9h7"/><path d="M12 37v-6c-3-2-5-5.5-5-9.5 0-5.5 5-8.5 9.5-6.5 1.8.8 4 2.5 6 4 2-1.5 4.2-3.2 6-4 4.5-2 9.5 1 9.5 6.5 0 4-2 7.5-5 9.5v6z"/>',
      _ => '',
    };
    return '<svg viewBox="0 0 45 45" xmlns="http://www.w3.org/2000/svg">'
        '<circle cx="22.5" cy="22.5" r="20" fill="$bg" stroke="$stroke" stroke-width="1.2" opacity="0.92"/>'
        '<g fill="none" stroke="$line" stroke-width="2.1" stroke-linejoin="round" stroke-linecap="round">$shape</g></svg>';
  }
}
