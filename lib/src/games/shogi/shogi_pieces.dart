import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaibhav_games/src/games/shogi/shogi_engine.dart';

/// Native Shogi koma renderer faithful to `pieces.js`, supporting all 5 themes:
/// `english`, `kanji`, `kanji2`, `letter`, and `symbol` (directional arrows).
class ShogiPieceWidget extends StatelessWidget {
  const ShogiPieceWidget({
    super.key,
    required this.piece,
    required this.theme,
  });

  final ShogiPiece piece;
  final String theme;

  static const Map<String, String> _kanji1 = {
    'K': '玉', 'R': '飛', 'B': '角', 'G': '金', 'S': '銀', 'N': '桂', 'L': '香', 'P': '歩',
    '+R': '竜', '+B': '馬', '+S': '全', '+N': '圭', '+L': '杏', '+P': 'と',
  };
  static const Map<String, String> _kanji2 = {
    'K': '玉将', 'R': '飛車', 'B': '角行', 'G': '金将', 'S': '銀将', 'N': '桂馬', 'L': '香車', 'P': '歩兵',
    '+R': '龍王', '+B': '龍馬', '+S': '成銀', '+N': '成桂', '+L': '成香', '+P': 'と金',
  };
  static const Map<String, String> _englishShort = {
    'K': 'King', 'R': 'Rook', 'B': 'Bish', 'G': 'Gold', 'S': 'Silv', 'N': 'Knig', 'L': 'Lanc', 'P': 'Pawn',
    '+R': 'Drag', '+B': 'Hors', '+S': 'P.Sil', '+N': 'P.Knt', '+L': 'P.Lan', '+P': 'Tokin',
  };

  // 0=N, 1=NE, 2=E, 3=SE, 4=S, 5=SW, 6=W, 7=NW; >=100 slide; 200/201 knight.
  static const Map<String, List<int>> _arrows = {
    'K': [0, 1, 2, 3, 4, 5, 6, 7],
    'R': [100, 102, 104, 106],
    'B': [101, 103, 105, 107],
    'G': [0, 1, 2, 4, 6, 7],
    'S': [0, 1, 3, 5, 7],
    'N': [200, 201],
    'L': [100],
    'P': [0],
    '+R': [100, 102, 104, 106, 1, 3, 5, 7],
    '+B': [101, 103, 105, 107, 0, 2, 4, 6],
    '+S': [0, 1, 2, 4, 6, 7],
    '+N': [0, 1, 2, 4, 6, 7],
    '+L': [0, 1, 2, 4, 6, 7],
    '+P': [0, 1, 2, 4, 6, 7],
  };

  static final Map<String, String> _arrowSvgCache = {};

  static String arrowSvgFor(String key, bool promoted) {
    final cacheKey = '$key:$promoted';
    return _arrowSvgCache.putIfAbsent(cacheKey, () {
      const dirs = [
        (0.0, -1.0),
        (0.72, -0.72),
        (1.0, 0.0),
        (0.72, 0.72),
        (0.0, 1.0),
        (-0.72, 0.72),
        (-1.0, 0.0),
        (-0.72, -0.72),
      ];
      final color = promoted ? '#b71c1c' : '#1f170d';
      final sb = StringBuffer(
        '<svg viewBox="0 0 32 32" xmlns="http://www.w3.org/2000/svg">'
        '<circle cx="16" cy="16" r="2.2" fill="$color" opacity="0.28"/>',
      );
      for (final code in _arrows[key] ?? const [0]) {
        if (code == 200) {
          sb.write(
            '<path d="M16 14 L10.5 6.5 M10.5 6.5 L12.8 6.8 M10.5 6.5 L10.2 8.8" '
            'stroke="$color" stroke-width="2" fill="none" stroke-linecap="round"/>',
          );
        } else if (code == 201) {
          sb.write(
            '<path d="M16 14 L21.5 6.5 M21.5 6.5 L19.2 6.8 M21.5 6.5 L21.8 8.8" '
            'stroke="$color" stroke-width="2" fill="none" stroke-linecap="round"/>',
          );
        } else if (code >= 100) {
          final (dx, dy) = dirs[code - 100];
          final x2 = (16 + dx * 12).toStringAsFixed(1);
          final y2 = (16 + dy * 12).toStringAsFixed(1);
          sb.write(
            '<line x1="16" y1="16" x2="$x2" y2="$y2" stroke="$color" stroke-width="2.1" stroke-linecap="round"/>'
            '<circle cx="$x2" cy="$y2" r="2" fill="$color"/>',
          );
        } else {
          final (dx, dy) = dirs[code];
          final x = (16 + dx * 10.5).toStringAsFixed(1);
          final y = (16 + dy * 10.5).toStringAsFixed(1);
          sb.write('<circle cx="$x" cy="$y" r="2.5" fill="$color"/>');
        }
      }
      sb.write('</svg>');
      return sb.toString();
    });
  }

  static String shortLabelFor(ShogiPiece piece, String theme) {
    final key = piece.promoted ? '+${piece.type}' : piece.type;
    final isKingGote = piece.type == 'K' && piece.color == 'w';
    return switch (theme) {
      'kanji' => isKingGote ? '王' : (_kanji1[key] ?? piece.type),
      'kanji2' => isKingGote ? '王将' : (_kanji2[key] ?? piece.type),
      'letter' => key,
      'symbol' => key,
      _ => _englishShort[key] ?? key,
    };
  }

  @override
  Widget build(BuildContext context) {
    final key = piece.promoted ? '+${piece.type}' : piece.type;
    final isKingGote = piece.type == 'K' && piece.color == 'w';
    final ink = piece.promoted ? const Color(0xFFB71C1C) : const Color(0xFF1F170D);

    Widget content;
    switch (theme) {
      case 'kanji':
        content = Text(
          isKingGote ? '王' : (_kanji1[key] ?? piece.type),
          style: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: ink,
            height: 1.0,
          ),
        );
      case 'kanji2':
        final chars = (isKingGote ? '王将' : (_kanji2[key] ?? piece.type)).split('');
        content = Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final ch in chars)
              Text(
                ch,
                style: TextStyle(
                  fontSize: 11.2,
                  fontWeight: FontWeight.w800,
                  color: ink,
                  height: 1.0,
                ),
              ),
          ],
        );
      case 'letter':
        content = Text(
          key,
          style: TextStyle(
            fontSize: piece.promoted ? 11.5 : 14.5,
            fontWeight: FontWeight.w900,
            color: ink,
            height: 1.0,
          ),
        );
      case 'symbol':
        content = Padding(
          padding: const EdgeInsets.fromLTRB(4, 5, 4, 2),
          child: SvgPicture.string(
            arrowSvgFor(key, piece.promoted),
            fit: BoxFit.contain,
          ),
        );
      default: // english
        content = Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              key,
              style: TextStyle(
                fontSize: piece.promoted ? 10.5 : 13.0,
                fontWeight: FontWeight.w900,
                color: ink,
                height: 0.95,
              ),
            ),
            Text(
              _englishShort[key] ?? '',
              style: TextStyle(
                fontSize: 6.8,
                fontWeight: FontWeight.w700,
                color: ink.withValues(alpha: 0.8),
                height: 1.0,
              ),
            ),
          ],
        );
    }

    return CustomPaint(
      painter: _ShogiPentagonPainter(isFlat: theme == 'letter'),
      child: Center(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            3,
            theme == 'symbol' ? 4 : 5,
            3,
            2,
          ),
          child: theme == 'symbol'
              ? content
              : FittedBox(fit: BoxFit.scaleDown, child: content),
        ),
      ),
    );
  }
}

class _ShogiPentagonPainter extends CustomPainter {
  const _ShogiPentagonPainter({this.isFlat = false});

  final bool isFlat;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * 0.5, h * 0.06)
      ..lineTo(w * 0.86, h * 0.24)
      ..lineTo(w * 0.92, h * 0.94)
      ..lineTo(w * 0.08, h * 0.94)
      ..lineTo(w * 0.14, h * 0.24)
      ..close();
    if (!isFlat) {
      canvas.drawPath(
        path.shift(const Offset(0.8, 1.4)),
        Paint()..color = Colors.black.withValues(alpha: 0.24),
      );
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = isFlat ? const Color(0xFFF3EAD3) : const Color(0xFFF6DFAB),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF7B5724)
        ..style = PaintingStyle.stroke
        ..strokeWidth = isFlat ? 1.0 : 1.15,
    );
  }

  @override
  bool shouldRepaint(covariant _ShogiPentagonPainter old) =>
      old.isFlat != isFlat;
}
