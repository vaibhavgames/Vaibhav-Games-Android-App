import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// Native Arimaa piece renderer faithful to `pieces.js` (`ARIMAA_ICONS`),
/// supporting all 5 themes: `classic`, `letter`, `minimal`, `bold`, `wooden`.
class ArimaaPieceWidget extends StatelessWidget {
  const ArimaaPieceWidget({
    super.key,
    required this.color, // 'g' | 's'
    required this.type, // E, M, H, D, C, R
    required this.theme,
    this.frozen = false,
  });

  final String color;
  final String type;
  final String theme;
  final bool frozen;

  static const Map<String, String> _iconPaths = {
    'E':
        '<path d="M8 9c-3 0-5 3-5 6.5S5 21 7.5 21c1 0 1.5-.5 1.5-1.5V12c0-1.5-.2-3-1-3zm16 0c-.8 0-1 1.5-1 3v7.5c0 1 .5 1.5 1.5 1.5C27 21 29 19 29 15.5S27 9 24 9z"/><path d="M10 10c0-3 2.5-5 6-5s6 2 6 5v7c0 2.5-1.5 4.5-3.5 5.2v4.3c0 1.6-1.2 2.5-2.5 2.5-1.5 0-2.5-1-2.5-2.5 0-.8.5-1.2 1.1-1.2s.9.4.9.9c0 .4.2.7.5.7s.5-.3.5-.8v-3.9C11.5 21.5 10 19.5 10 17v-7z"/>',
    'M':
        '<path d="M5 24v-7c0-2 1.2-3.5 2.5-3.5.8 0 1.5.5 2.2 1.5.9-2.8 2.3-4.5 4.3-4.5 1.5 0 2.5 1.2 3.2 2.8.8-1.5 2-2.3 3.3-2.3 2 0 3.2 1.5 3.7 3.8l1.6-3.8c.4-1 1.3-1.5 2.2-1.5 1.2 0 2 .9 2 2 0 1-.6 1.8-1.6 2.1l-1.9 5.9V24h-2.5v-4.5h-2.5V24H18v-4.5h-4.5V24H11v-4.5H7.5V24H5z"/>',
    'H':
        '<path d="M18 5l2 3.2c3.8 1.3 6 4.8 6 9.8v8H8v-3c0-3.5 2.5-5.5 5.2-6.8l1.3-.7-2.2-1.8c-1.8.8-3.8.5-4.8-.7-.6-.7-.4-1.8.4-2.4L13 7.5 14.5 5h3.5z"/>',
    'D':
        '<path d="M10.8 8.5C11.4 6 14 5 16.5 5.6c2 .5 3.3 2 3.8 4.4l.4 1 5 .3c1.6.1 2.5 1.2 2.5 2.7 0 2-1.4 3.5-3.6 3.6l-4.6.2c-.8 1.5-1.4 3.4-1.4 6.2 0 1-.4 1.8-1.2 1.8H8.6c-.7 0-1.1-.6-.9-1.4.4-1.5 1.2-2.6 2.3-3.4.9-2.2 1.2-4.8 1-8.2 0-1.7-.1-3.1-.2-4.3z"/><path d="M9.1 9.4C6.4 10.2 4.5 13 4.3 16.6c-.2 2.9 1 5 2.7 5.2 1.5.2 2.6-1.4 2.7-4.3.1-3-.1-5.8-.6-8.1z"/>',
    'C':
        '<path d="M7.5 4l2.7 3c.6-.2 1.2-.2 1.8 0L14.7 4l.6 4.5c.4.7.6 1.4.6 2.1 0 1.3-.6 2.4-1.6 3.1 1.7 2.4 2.6 5.6 2.7 9.3h3.4c1.6 0 2.6-1.2 2.7-3 .1-1.4-.4-2.5-1.4-3.3-.6-.5-.7-1.4-.1-2 .6-.6 1.5-.6 2.1 0 1.6 1.4 2.4 3.3 2.3 5.6-.2 3.3-2.3 5.5-5.5 5.5H17c0 .5-.2 1.2-.7 1.2H7.8c-.7 0-1.1-.6-1-1.4.3-4 .8-8 1.4-11.5C7 13.3 6.3 12 6.3 10.6c0-.8.2-1.5.6-2.1L7.5 4z"/>',
    'R':
        '<path d="M11.5 4c1.6 0 2.7 2.8 2.9 7.2.5-.1 1-.2 1.6-.2s1.1.1 1.6.2C17.8 6.8 18.9 4 20.5 4c1.5 0 2.5 2.3 2.5 5.6 0 2.2-.6 4-1.5 5 1.5 1.3 2.5 3.2 2.5 5.4 0 4-3.6 7-8 7s-8-3-8-7c0-2.2 1-4.1 2.5-5.4-.9-1-1.5-2.8-1.5-5C9 6.3 10 4 11.5 4z"/>',
  };

  static final Map<String, String> _svgCache = {};

  static String svgFor(String type, String theme, bool isGold) {
    final p = type.toUpperCase();
    final key = '$theme:$p:$isGold';
    return _svgCache.putIfAbsent(key, () {
      final path = _iconPaths[p] ?? _iconPaths['R']!;
      final fg = isGold
          ? (theme == 'wooden'
              ? '#4e2e06'
              : (theme == 'bold' ? '#1f1200' : '#5e3807'))
          : (theme == 'wooden'
              ? '#24221e'
              : (theme == 'bold' ? '#0f141b' : '#262d36'));
      if (theme == 'minimal') {
        return '<svg viewBox="0 0 32 32" xmlns="http://www.w3.org/2000/svg">'
            '<g fill="none" stroke="$fg" stroke-width="1.65" stroke-linejoin="round" stroke-linecap="round">$path</g>'
            '</svg>';
      }
      if (theme == 'bold') {
        return '<svg viewBox="0 0 32 32" xmlns="http://www.w3.org/2000/svg">'
            '<g fill="$fg" stroke="$fg" stroke-width="0.9" stroke-linejoin="round">$path</g>'
            '</svg>';
      }
      return '<svg viewBox="0 0 32 32" xmlns="http://www.w3.org/2000/svg">'
          '<g fill="$fg">$path</g>'
          '</svg>';
    });
  }

  @override
  Widget build(BuildContext context) {
    final isGold = color == 'g';
    final bg = switch (theme) {
      'wooden' => isGold ? const Color(0xFFDDA85A) : const Color(0xFF9F998E),
      'minimal' => isGold ? const Color(0xFFFAF0D4) : const Color(0xFFF0F2F5),
      'bold' => isGold ? const Color(0xFFFFB703) : const Color(0xFFB8C4D4),
      'letter' => isGold ? const Color(0xFFF5C96B) : const Color(0xFFD6DAE0),
      _ => isGold ? const Color(0xFFF3C96B) : const Color(0xFFD8DCE2),
    };
    final border = frozen
        ? Colors.lightBlueAccent
        : switch (theme) {
            'wooden' =>
              isGold ? const Color(0xFF7B4A09) : const Color(0xFF47423B),
            'bold' =>
              isGold ? const Color(0xFF6B3E00) : const Color(0xFF1E293B),
            'minimal' =>
              isGold ? const Color(0xFFC49A45) : const Color(0xFF7C8591),
            _ => isGold ? const Color(0xFF8C5A10) : const Color(0xFF4B5563),
          };
    final fgColor = isGold
        ? (theme == 'bold' ? const Color(0xFF1F1200) : const Color(0xFF4A2E04))
        : (theme == 'bold' ? const Color(0xFF0F141B) : const Color(0xFF1F2937));
    final borderWidth = frozen ? 2.6 : (theme == 'bold' ? 2.8 : (theme == 'minimal' ? 1.3 : 1.8));
    final radius = theme == 'minimal' ? 7.0 : (theme == 'wooden' ? 12.0 : 100.0);

    return FractionallySizedBox(
      widthFactor: 0.86,
      heightFactor: 0.86,
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          gradient: theme == 'wooden'
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isGold
                      ? const [Color(0xFFE8BE78), Color(0xFFC98D3B)]
                      : const [Color(0xFFBAB3A8), Color(0xFF847D72)],
                )
              : theme == 'classic'
                  ? RadialGradient(
                      center: const Alignment(-0.25, -0.3),
                      colors: isGold
                          ? const [Color(0xFFFFE49E), Color(0xFFDC9F38)]
                          : const [Color(0xFFF1F4F8), Color(0xFFAAB2BE)],
                    )
                  : null,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: border, width: borderWidth),
          boxShadow: theme == 'minimal'
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.28),
                    blurRadius: 2.5,
                    offset: const Offset(0, 1.5),
                  ),
                ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (theme == 'letter')
              Text(
                type.toUpperCase(),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: fgColor,
                ),
              )
            else
              Padding(
                padding: EdgeInsets.all(theme == 'bold' ? 3.0 : 4.5),
                child: SvgPicture.string(
                  svgFor(type, theme, isGold),
                  fit: BoxFit.contain,
                ),
              ),
            if (frozen)
              Positioned(
                top: 1,
                right: 2,
                child: Icon(
                  Icons.ac_unit_rounded,
                  size: 10,
                  color: Colors.lightBlueAccent.shade100,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
