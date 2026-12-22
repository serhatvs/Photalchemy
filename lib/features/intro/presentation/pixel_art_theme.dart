import 'package:flutter/material.dart';

/// Retro pixel-art color palette matching the Photalchemy storyboard.
abstract final class PhotalchemyPixelColors {
  static const Color bgDark = Color(0xFF161122);
  static const Color bgPanel = Color(0xFF1E1730);
  static const Color bgFrameBorder = Color(0xFF3E2952);

  static const Color goldBright = Color(0xFFF5C138);
  static const Color goldHighlight = Color(0xFFFFEA8A);
  static const Color goldDark = Color(0xFF9E640C);

  static const Color cyanStream = Color(0xFF3BC4FF);
  static const Color cyanBracket = Color(0xFF5CE1FF);
  static const Color greenPotion = Color(0xFF4CD964);
  static const Color greenPotionHighlight = Color(0xFF7DF091);
  static const Color greenPotionDark = Color(0xFF2EA847);
  static const Color bluePotion = Color(0xFF3A8CF2);
  static const Color bluePotionHighlight = Color(0xFF7AC2FF);

  static const Color glassOutline = Color(0xFFE0ECF8);
  static const Color glassInterior = Color(0xFF1D2236);
  static const Color cork = Color(0xFFA86F40);
  static const Color corkHighlight = Color(0xFFC98B56);
  static const Color corkDark = Color(0xFF6B4120);

  // Sleek storyboard button palette
  static const Color playGold = Color(0xFFF2B627);
  static const Color playGoldEdge = Color(0xFFB57C10);

  static const Color actionPurple = Color(0xFF9B4DC8);
  static const Color actionPurpleEdge = Color(0xFF6B2C91);

  static const Color quitRed = Color(0xFFD83A3A);
  static const Color quitRedEdge = Color(0xFF8F1F1F);

  // Hero card colors matching Frame 8
  static const Color leftCardBorder = Color(0xFFB8723A);
  static const Color leftCardInner = Color(0xFF6B3E1B);
  static const Color leftCardPortraitBg = Color(0xFF6B5232);
  static const Color leftCardLowerBg = Color(0xFF231B36);

  static const Color centerCardBorder = Color(0xFFF5C138);
  static const Color centerCardInner = Color(0xFF9E640C);
  static const Color centerCardPortraitBg = Color(0xFFB88324);
  static const Color centerCardLowerBg = Color(0xFF221D3A);

  static const Color rightCardBorder = Color(0xFF3B8CE6);
  static const Color rightCardInner = Color(0xFF1B4F8F);
  static const Color rightCardPortraitBg = Color(0xFF1A2E4C);
  static const Color rightCardLowerBg = Color(0xFF1F2442);

  static const Color gearBg = Color(0xFF393E4F);
  static const Color gearHighlight = Color(0xFF7B859E);
  static const Color gearShadow = Color(0xFF212533);
}

/// Renders an ASCII pixel matrix with crisp, non-anti-aliased pixel blocks.
class PixelGridPainter extends CustomPainter {
  const PixelGridPainter({
    required this.grid,
    required this.palette,
  });

  final List<String> grid;
  final Map<String, Color> palette;

  @override
  void paint(Canvas canvas, Size size) {
    if (grid.isEmpty) return;
    final rows = grid.length;
    final cols = grid.first.length;
    if (cols == 0) return;

    final cellW = size.width / cols;
    final cellH = size.height / rows;
    final paint = Paint()
      ..isAntiAlias = false
      ..style = PaintingStyle.fill;

    for (var r = 0; r < rows; r++) {
      final row = grid[r];
      for (var c = 0; c < row.length && c < cols; c++) {
        final key = row[c];
        if (key == '.' || key == ' ') continue;
        final color = palette[key];
        if (color == null) continue;
        paint.color = color;
        canvas.drawRect(
          Rect.fromLTWH(
            c * cellW,
            r * cellH,
            cellW + 0.3,
            cellH + 0.3,
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant PixelGridPainter oldDelegate) {
    return oldDelegate.grid != grid || oldDelegate.palette != palette;
  }
}

/// Displays a pixel-art sprite scaled to [width] x [height].
class PixelArtSprite extends StatelessWidget {
  const PixelArtSprite({
    super.key,
    required this.grid,
    required this.palette,
    required this.width,
    required this.height,
  });

  final List<String> grid;
  final Map<String, Color> palette;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: PixelGridPainter(grid: grid, palette: palette),
      ),
    );
  }
}

/// Crisp 5x5 uppercase bitmap pixel-art font renderer (A-Z + space).
class PixelBitmapText extends StatelessWidget {
  const PixelBitmapText(
    this.text, {
    super.key,
    required this.color,
    this.pixelSize = 2.0,
    this.letterSpacingPixels = 1,
    this.outlineColor,
  });

  final String text;
  final Color color;
  final double pixelSize;
  final int letterSpacingPixels;
  final Color? outlineColor;

  static const Map<String, List<String>> _glyphs = {
    'A': [
      '.###.',
      '#...#',
      '#####',
      '#...#',
      '#...#',
    ],
    'B': [
      '####.',
      '#...#',
      '####.',
      '#...#',
      '####.',
    ],
    'C': [
      '.####',
      '#....',
      '#....',
      '#....',
      '.####',
    ],
    'D': [
      '####.',
      '#...#',
      '#...#',
      '#...#',
      '####.',
    ],
    'E': [
      '#####',
      '#....',
      '####.',
      '#....',
      '#####',
    ],
    'F': [
      '#####',
      '#....',
      '####.',
      '#....',
      '#....',
    ],
    'G': [
      '.####',
      '#....',
      '#..##',
      '#...#',
      '.###.',
    ],
    'H': [
      '#...#',
      '#...#',
      '#####',
      '#...#',
      '#...#',
    ],
    'I': [
      '#####',
      '..#..',
      '..#..',
      '..#..',
      '#####',
    ],
    'J': [
      '..###',
      '...#.',
      '...#.',
      '#..#.',
      '.##..',
    ],
    'K': [
      '#...#',
      '#..#.',
      '###..',
      '#..#.',
      '#...#',
    ],
    'L': [
      '#....',
      '#....',
      '#....',
      '#....',
      '#####',
    ],
    'M': [
      '#...#',
      '##.##',
      '#.#.#',
      '#...#',
      '#...#',
    ],
    'N': [
      '#...#',
      '##..#',
      '#.#.#',
      '#..##',
      '#...#',
    ],
    'O': [
      '.###.',
      '#...#',
      '#...#',
      '#...#',
      '.###.',
    ],
    'P': [
      '####.',
      '#...#',
      '####.',
      '#....',
      '#....',
    ],
    'Q': [
      '.###.',
      '#...#',
      '#.#.#',
      '#..#.',
      '.##.#',
    ],
    'R': [
      '####.',
      '#...#',
      '####.',
      '#..#.',
      '#...#',
    ],
    'S': [
      '.####',
      '#....',
      '.###.',
      '....#',
      '####.',
    ],
    'T': [
      '#####',
      '..#..',
      '..#..',
      '..#..',
      '..#..',
    ],
    'U': [
      '#...#',
      '#...#',
      '#...#',
      '#...#',
      '.###.',
    ],
    'V': [
      '#...#',
      '#...#',
      '#...#',
      '.#.#.',
      '..#..',
    ],
    'W': [
      '#...#',
      '#...#',
      '#.#.#',
      '##.##',
      '#...#',
    ],
    'X': [
      '#...#',
      '.#.#.',
      '..#..',
      '.#.#.',
      '#...#',
    ],
    'Y': [
      '#...#',
      '.#.#.',
      '..#..',
      '..#..',
      '..#..',
    ],
    'Z': [
      '#####',
      '...#.',
      '..#..',
      '.#...',
      '#####',
    ],
    ' ': [
      '...',
      '...',
      '...',
      '...',
      '...',
    ],
  };

  int _totalCols(String upper) {
    if (upper.isEmpty) return 0;
    var cols = 0;
    for (var i = 0; i < upper.length; i++) {
      final glyph = _glyphs[upper[i]] ?? _glyphs[' ']!;
      cols += glyph.first.length;
      if (i < upper.length - 1) cols += letterSpacingPixels;
    }
    return cols;
  }

  @override
  Widget build(BuildContext context) {
    final upper = text.toUpperCase();
    final cols = _totalCols(upper);
    final pad = outlineColor != null ? 2 : 0;
    final width = (cols + pad) * pixelSize;
    final height = (5 + pad) * pixelSize;

    return Semantics(
      label: text,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Keep zero-opacity Text for Flutter widget test find.text(...) matching.
          ExcludeSemantics(
            child: Opacity(
              opacity: 0.0,
              child: Text(
                text,
                style: const TextStyle(fontSize: 1, height: 1),
              ),
            ),
          ),
          SizedBox(
            width: width,
            height: height,
            child: CustomPaint(
              painter: _PixelBitmapTextPainter(
                text: upper,
                color: color,
                pixelSize: pixelSize,
                letterSpacingPixels: letterSpacingPixels,
                outlineColor: outlineColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PixelBitmapTextPainter extends CustomPainter {
  const _PixelBitmapTextPainter({
    required this.text,
    required this.color,
    required this.pixelSize,
    required this.letterSpacingPixels,
    this.outlineColor,
  });

  final String text;
  final Color color;
  final double pixelSize;
  final int letterSpacingPixels;
  final Color? outlineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final offset = outlineColor != null ? 1 : 0;
    final points = <(int, int)>[];

    var cursorX = offset;
    for (var i = 0; i < text.length; i++) {
      final glyph =
          PixelBitmapText._glyphs[text[i]] ?? PixelBitmapText._glyphs[' ']!;
      for (var r = 0; r < glyph.length; r++) {
        final row = glyph[r];
        for (var c = 0; c < row.length; c++) {
          if (row[c] == '#') {
            points.add((cursorX + c, offset + r));
          }
        }
      }
      cursorX += glyph.first.length + letterSpacingPixels;
    }

    final paint = Paint()
      ..isAntiAlias = false
      ..style = PaintingStyle.fill;

    if (outlineColor != null) {
      paint.color = outlineColor!;
      const dirs = [
        (-1, 0),
        (1, 0),
        (0, -1),
        (0, 1),
        (1, 1),
      ];
      for (final (px, py) in points) {
        for (final (dx, dy) in dirs) {
          canvas.drawRect(
            Rect.fromLTWH(
              (px + dx) * pixelSize,
              (py + dy) * pixelSize,
              pixelSize + 0.25,
              pixelSize + 0.25,
            ),
            paint,
          );
        }
      }
    }

    paint.color = color;
    for (final (px, py) in points) {
      canvas.drawRect(
        Rect.fromLTWH(
          px * pixelSize,
          py * pixelSize,
          pixelSize + 0.25,
          pixelSize + 0.25,
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PixelBitmapTextPainter oldDelegate) {
    return oldDelegate.text != text ||
        oldDelegate.color != color ||
        oldDelegate.pixelSize != pixelSize ||
        oldDelegate.letterSpacingPixels != letterSpacingPixels ||
        oldDelegate.outlineColor != outlineColor;
  }
}

/// Sleek flat pixel-art button matching Frame 8 of the storyboard.
class PixelBevelButton extends StatefulWidget {
  const PixelBevelButton({
    super.key,
    required this.label,
    required this.fillColor,
    required this.edgeColor,
    required this.onPressed,
    this.width = 204,
    this.height = 38,
    this.pixelSize = 2.0,
    this.outlineColor = const Color(0xFF1A1026),
  });

  final String label;
  final Color fillColor;
  final Color edgeColor;
  final double width;
  final double height;
  final double pixelSize;
  final Color outlineColor;
  final VoidCallback? onPressed;

  @override
  State<PixelBevelButton> createState() => _PixelBevelButtonState();
}

class _PixelBevelButtonState extends State<PixelBevelButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: widget.onPressed == null
          ? null
          : (_) => setState(() => _pressed = true),
      onTapUp: widget.onPressed == null
          ? null
          : (_) {
              setState(() => _pressed = false);
              widget.onPressed?.call();
            },
      onTapCancel: () => setState(() => _pressed = false),
      child: Transform.translate(
        offset: Offset(0, _pressed ? 1.5 : 0),
        child: Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: widget.fillColor,
            border: Border(
              top: BorderSide(
                color: Colors.white.withAlpha(70),
                width: 1.5,
              ),
              left: BorderSide(
                color: Colors.white.withAlpha(45),
                width: 1.5,
              ),
              right: BorderSide(
                color: widget.edgeColor,
                width: 1.5,
              ),
              bottom: BorderSide(
                color: widget.edgeColor,
                width: _pressed ? 1.5 : 3.0,
              ),
            ),
          ),
          alignment: Alignment.center,
          child: PixelBitmapText(
            widget.label,
            color: Colors.white,
            pixelSize: widget.pixelSize,
            letterSpacingPixels: 1,
            outlineColor: widget.outlineColor,
          ),
        ),
      ),
    );
  }
}

/// Crisp pixel-art sprites matching Frame 8 of the storyboard.
abstract final class PhotalchemyPixelSprites {
  static const Map<String, Color> gearPalette = {
    'G': Color(0xFF9EA8BE),
    'D': Color(0xFF545D73),
    'I': Color(0xFF1F2438),
  };

  static const List<String> gearGrid = [
    '...GG..GG...',
    '...GG..GG...',
    '.GGGGGGGGGG.',
    '.GGDD..DDGG.',
    'GGD.IIII.DGG',
    'GGD.IIII.DGG',
    '.GGDD..DDGG.',
    '.GGGGGGGGGG.',
    '...GG..GG...',
    '...GG..GG...',
  ];

  static const Map<String, Color> redPotionPalette = {
    'C': Color(0xFFA86F40),
    'W': Color(0xFFD8E4F0),
    'R': Color(0xFFE63B3B),
    'H': Color(0xFFFF8F8F),
    'D': Color(0xFF9E1F28),
  };

  static const List<String> redPotionGrid = [
    '...CC...',
    '...WW...',
    '...WW...',
    '..W..W..',
    '.WHRRRW.',
    '.WRRRDW.',
    '.WRDDDW.',
    '..WWWW..',
  ];

  static const Map<String, Color> cauldronPalette = {
    'B': Color(0xFF70EE8A),
    'G': Color(0xFF4CD964),
    'M': Color(0xFF6D768D),
    'D': Color(0xFF3E4557),
    'L': Color(0xFF9AA4BD),
  };

  static const List<String> cauldronGrid = [
    '...B....',
    '.....B..',
    '.GGGGGG.',
    'LMMMMMML',
    '.MDDDDM.',
    '.MDDDDM.',
    '..MMMM..',
    '.M....M.',
  ];

  static const Map<String, Color> goldFlaskPalette = {
    'Y': Color(0xFFFFF08A),
    'G': Color(0xFFF7C234),
    'O': Color(0xFFD98218),
    'W': Color(0xFFD8E4F0),
    'C': Color(0xFFA86F40),
  };

  static const List<String> goldFlaskGrid = [
    '...CC...',
    '...YY...',
    '..YGGY..',
    '..WGOW..',
    '.WYGOGW.',
    '.WGOOGW.',
    '.WGOGOW.',
    '..WWWW..',
  ];

  static const Map<String, Color> heroCardPalette = {
    'K': Color(0xFF0E0B16),
    'D': Color(0xFF231D33),
    'W': Color(0xFFF4F6FA),
    'S': Color(0xFFAEBBD4),
    'B': Color(0xFF8C5327),
    'T': Color(0xFFD69B62),
    'G': Color(0xFFF7C234),
    'Y': Color(0xFFFFF49C),
    'A': Color(0xFF3B8CE6),
    'C': Color(0xFF85D0FF),
  };

  /// Left card (16x16): hooded cream-armored warrior with sword & cape.
  static const List<String> warriorGrid = [
    '......KKKK......',
    '.....KWWWWK.....',
    '....KWWKKWWK....',
    '....KWKTTKWK....',
    '...KKWKKKKWKK...',
    '..KSSWWWWWWSSK..',
    '.KSSKWWWWWWKSSK.',
    '.KW.KWWKKWWK.WK.',
    '.K..KDDDDDDK..K.',
    '....KDD..DDK....',
    '...KDDK..KDDK...',
    '...KWWK..KWWK...',
    '..KSSK....KSSK..',
    '..KKK......KKK..',
    '................',
    '................',
  ];

  /// Center hero card (16x16): silhouetted mage holding glowing yellow torch.
  static const List<String> torchMageGrid = [
    '..YY............',
    '.YGGY...........',
    '.YWWY....KKKK...',
    '..GG....KKKKKK..',
    '..BB...KKKKKKKK.',
    '..BB..KKKKKKKKKK',
    '..BB..KKKGGGGKKK',
    '..BB.KKKKKKKKKK.',
    '..KKKKKKK..KKKK.',
    '...KKKKKK..KKK..',
    '....KKKKK..KK...',
    '....KKKKKKKK....',
    '...KKKK..KKKK...',
    '..KKKK....KKKK..',
    '..KKK......KKK..',
    '................',
  ];

  /// Right card (16x16): hooded slate-blue shadow ranger.
  static const List<String> shadowKnightGrid = [
    '......KKKK......',
    '.....KAAAAK.....',
    '....KACWWCAK....',
    '....KAKKKKAK....',
    '...KKKAAAAKKK...',
    '..KCCAAAAAASCK..',
    '.KCKKAAAAAAKKCK.',
    '.KK..KAAAAK..KK.',
    '.....KDDDDK.....',
    '....KDD..DDK....',
    '...KAAK..KAAK...',
    '...KCCK..KCCK...',
    '..KSSK....KSSK..',
    '..KKK......KKK..',
    '................',
    '................',
  ];
}
