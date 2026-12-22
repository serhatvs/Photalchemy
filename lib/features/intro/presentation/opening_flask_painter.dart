import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Paints a smooth, visually consistent 7-stage pixel-art opening sequence
/// ending in the exact Frame 7 golden-framed potion card:
/// 1. `0.00..0.08`: Cyan viewfinder brackets ease inward around the empty flask.
/// 2. `0.08..0.14`: Vertical cyan stream descends smoothly into the bulb.
/// 3. `0.14..0.42`: Emerald green fills smoothly to midline with wave & bubbles.
/// 4. `0.42..0.68`: Cerulean blue fills smoothly above green to 100% capacity.
/// 5. `0.68..0.78`: Stream drains into neck; wave settles; cork glides smoothly.
/// 6. `0.70..0.88`: Flask outline, silver neck, and 4-ring golden card frame
///    crossfade smoothly into place with zero abrupt snaps.
/// 7. `0.82..1.00`: Four asymmetric golden `+` sparkles fade in and twinkle.
class OpeningFlaskPainter extends CustomPainter {
  const OpeningFlaskPainter({required this.progress});

  final double progress;

  static const Color _cardOuterBlack = Color(0xFF0A0A0E);
  static const Color _cardGoldBright = Color(0xFFF7BD3B);
  static const Color _cardGoldAmber = Color(0xFFE8961C);
  static const Color _cardGroovePlum = Color(0xFF24192E);
  static const Color _cardInnerAmber = Color(0xFFCF7E1D);
  static const Color _cardInteriorSlate = Color(0xFF1B1C2E);

  static const Color _cyanBracket = Color(0xFF5CC8F2);
  static const Color _cyanStream = Color(0xFF3BC4FF);
  static const Color _cyanHighlight = Color(0xFF8BE4FF);

  static const Color _blueTop = Color(0xFF45A3F5);
  static const Color _blueMain = Color(0xFF2E8CE6);
  static const Color _greenMain = Color(0xFF44CA5E);
  static const Color _greenDark = Color(0xFF2FA64A);
  static const Color _greenLight = Color(0xFFA8F5B6);

  static const Color _flaskGlassOutline = Color(0xFFDCE6F2);
  static const Color _flaskBlackOutline = Color(0xFF0B0B10);
  static const Color _flaskInterior = Color(0xFF1D2033);
  static const Color _neckSilver = Color(0xFFD4DFEC);
  static const Color _neckSilverShadow = Color(0xFFA4B3C7);

  static const Color _corkTop = Color(0xFFC27B3E);
  static const Color _corkBottom = Color(0xFF8F5122);

  static const Color _sparkleCenter = Color(0xFFFFF59D);
  static const Color _sparkleTip = Color(0xFFF7C234);

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.clamp(0.0, 1.0);
    final px = math.min(size.width / 96, size.height / 100).clamp(2.5, 5.5);

    final centerGridX = (size.width / (2 * px)).floor();
    final centerGridY = ((size.height * 0.47) / px).floor();

    final paint = Paint()
      ..isAntiAlias = false
      ..style = PaintingStyle.fill;

    void drawPixel(int gx, int gy, Color color) {
      paint.color = color;
      canvas.drawRect(
        Rect.fromLTWH(
          (centerGridX + gx) * px,
          (centerGridY + gy) * px,
          px + 0.3,
          px + 0.3,
        ),
        paint,
      );
    }

    void drawRectGrid(int gx, int gy, int gw, int gh, Color color) {
      paint.color = color;
      canvas.drawRect(
        Rect.fromLTWH(
          (centerGridX + gx) * px,
          (centerGridY + gy) * px,
          gw * px + 0.3,
          gh * px + 0.3,
        ),
        paint,
      );
    }

    // Smooth stage curves
    final bracketEase =
        Curves.easeOutCubic.transform((t / 0.08).clamp(0.0, 1.0));
    final bracketExpand = ((1.0 - bracketEase) * 5).round();

    final streamDescend = ((t - 0.08) / 0.06).clamp(0.0, 1.0);
    final greenFillT = ((t - 0.14) / 0.28).clamp(0.0, 1.0);
    final blueFillT = ((t - 0.42) / 0.26).clamp(0.0, 1.0);
    final drainT = ((t - 0.68) / 0.10).clamp(0.0, 1.0);

    final transmuteEase =
        Curves.easeInOut.transform(((t - 0.70) / 0.16).clamp(0.0, 1.0));
    final cardAlpha =
        Curves.easeOutCubic.transform(((t - 0.72) / 0.16).clamp(0.0, 1.0));
    final sparkleT = ((t - 0.82) / 0.18).clamp(0.0, 1.0);

    // 1. Smoothly fade in the 4-Ring Square Golden Card Frame & Slate Interior
    if (cardAlpha > 0.0) {
      drawRectGrid(
          -18, -18, 37, 37, _cardOuterBlack.withValues(alpha: cardAlpha));
      drawRectGrid(
          -17, -17, 35, 35, _cardGoldBright.withValues(alpha: cardAlpha));
      drawRectGrid(
          -16, -16, 33, 33, _cardGoldAmber.withValues(alpha: cardAlpha));
      drawRectGrid(
          -15, -15, 31, 31, _cardGroovePlum.withValues(alpha: cardAlpha));
      drawRectGrid(
          -14, -14, 29, 29, _cardInnerAmber.withValues(alpha: cardAlpha));
      drawRectGrid(
          -13, -13, 27, 27, _cardInteriorSlate.withValues(alpha: cardAlpha));
    }

    // 2. Bulb Geometry: centered at (0, +3), interior distSq <= 38 (dy = -3..+9)
    const int bulbCenterY = 3;
    const int bulbBottomY = 9;
    const int bulbTopY = -3;

    // Continuous liquid heights converging directly onto Frame 7 levels:
    // Green ends at dy = 4.0 (dy = 4..9); Blue ends at dy = -3.6 (dy = -3..3).
    final double greenRowsFloat = 1.5 + greenFillT * 4.5;
    final double greenSurfaceY = bulbBottomY - greenRowsFloat + 1.0;

    final double blueRowsFloat = blueFillT * 7.6;
    final double blueSurfaceY = greenSurfaceY - blueRowsFloat;

    final double waveAmp = (t >= 0.14 && t < 0.68)
        ? 0.55
        : (t >= 0.68 && t < 0.78)
            ? 0.55 * (1.0 - Curves.easeOut.transform(drainT))
            : 0.0;

    // Rising bubbles inside liquid (fade out cleanly before t = 0.76)
    final bubbles = <(int, int, Color)>[];
    if (t >= 0.18 && t < 0.74) {
      final b1Y = bulbBottomY - ((t - 0.18) * 20).floor() % 5;
      final b2Y = bulbBottomY - 1 - ((t - 0.24) * 16).floor() % 4;
      if (b1Y > greenSurfaceY + 0.8) bubbles.add((-2, b1Y, _greenLight));
      if (b2Y > greenSurfaceY + 0.8) bubbles.add((3, b2Y, _greenLight));
    }
    if (t >= 0.46 && t < 0.74) {
      final b3Y = greenSurfaceY.round() - ((t - 0.46) * 18).floor() % 5;
      if (b3Y > blueSurfaceY + 0.8 && b3Y < greenSurfaceY) {
        bubbles.add((2, b3Y, _blueTop));
      }
    }

    // 3. Single Unified Bulb Interior & Dual-Layer Liquid Rendering
    for (var dy = bulbTopY; dy <= bulbBottomY; dy++) {
      for (var dx = -6; dx <= 6; dx++) {
        final distSq = dx * dx + (dy - bulbCenterY) * (dy - bulbCenterY);
        if (distSq <= 38) {
          final wave = waveAmp * math.sin(dx * 0.75 - t * 42.0);
          final localGreenTop = greenSurfaceY + (blueFillT > 0 ? 0.0 : wave);
          final localBlueTop = blueSurfaceY + wave;

          Color cellColor = _flaskInterior;
          if (dy >= localGreenTop) {
            if (blueRowsFloat <= 0.1 && (dy - localGreenTop) < 0.9) {
              cellColor = _greenLight;
            } else if (dy >= 8) {
              cellColor = _greenDark;
            } else {
              cellColor = _greenMain;
            }
          } else if (blueRowsFloat > 0.1 && dy >= localBlueTop) {
            cellColor =
                (dy - localBlueTop) < 0.9 || dy <= -1 ? _blueTop : _blueMain;
          }
          drawPixel(dx, dy, cellColor);
        }
      }
    }

    for (final (bx, by, bColor) in bubbles) {
      if (bx * bx + (by - bulbCenterY) * (by - bulbCenterY) <= 34) {
        drawPixel(bx, by, bColor);
      }
    }

    // 4. Neck Interior (-2..+2, dy = -6..-4): smoothly transitions to silver glass
    for (var dy = -6; dy <= -4; dy++) {
      for (var dx = -2; dx <= 2; dx++) {
        final isShadow = dx >= 1 || dy == -4;
        final targetSilver = isShadow ? _neckSilverShadow : _neckSilver;
        drawPixel(
          dx,
          dy,
          Color.lerp(_flaskInterior, targetSilver, transmuteEase)!,
        );
      }
    }

    // 5. Vertical Cyan Pour Stream (0.08..0.78)
    if (t >= 0.08 && t < 0.78) {
      final streamTopCeiling = -centerGridY;
      final activeSurfaceY =
          (blueRowsFloat > 0.1 ? blueSurfaceY : greenSurfaceY)
              .round()
              .clamp(-3, 9);
      final int streamTopY = t < 0.68
          ? streamTopCeiling
          : (streamTopCeiling +
                  Curves.easeInQuad.transform(drainT) *
                      (activeSurfaceY - streamTopCeiling))
              .round();
      final int streamBottomY = t < 0.14
          ? (streamTopCeiling +
                  Curves.easeInCubic.transform(streamDescend) *
                      (activeSurfaceY - streamTopCeiling))
              .round()
          : activeSurfaceY;

      for (var sy = streamTopY; sy <= streamBottomY; sy++) {
        final pulse = ((sy - (t * 46).floor()) % 6 == 0);
        drawPixel(0, sy, pulse ? _cyanHighlight : _cyanStream);
      }

      if (streamBottomY >= activeSurfaceY - 1 && t < 0.73) {
        final splashOffset = ((t * 32).floor() % 2 == 0) ? 1 : 2;
        final splashColor = blueRowsFloat > 0.1 ? _blueTop : _cyanHighlight;
        drawPixel(-splashOffset, activeSurfaceY - 1, splashColor);
        drawPixel(splashOffset, activeSurfaceY - 1, splashColor);
      }
    }

    // 6. Flask Outline: smoothly lerps from glass silver-white to crisp black
    final outlineColor =
        Color.lerp(_flaskGlassOutline, _flaskBlackOutline, transmuteEase)!;
    for (var dy = bulbTopY - 1; dy <= bulbBottomY + 1; dy++) {
      for (var dx = -7; dx <= 7; dx++) {
        final distSq = dx * dx + (dy - bulbCenterY) * (dy - bulbCenterY);
        final isNeckOpening = dy <= -3 && dx.abs() <= 2;
        if (!isNeckOpening && distSq > 38 && distSq <= 52) {
          drawPixel(dx, dy, outlineColor);
        }
      }
    }
    // Neck walls & shoulder outline
    for (var dy = -6; dy <= -4; dy++) {
      drawPixel(-3, dy, outlineColor);
      drawPixel(3, dy, outlineColor);
    }
    drawPixel(-3, -7, outlineColor);
    drawPixel(-2, -7, outlineColor);
    drawPixel(2, -7, outlineColor);
    drawPixel(3, -7, outlineColor);

    // 7. Consistent 2x4 Reflection Bar & Smooth Pale-Green Specular Dot
    final fillBlend = (greenFillT * 0.5 + blueFillT * 0.5).clamp(0.0, 1.0);
    final shineColor =
        Color.lerp(Colors.white.withAlpha(90), Colors.white, fillBlend)!;
    drawRectGrid(-4, 1, 2, 4, shineColor);

    if (t >= 0.35) {
      final dotOpacity = ((t - 0.35) / 0.20).clamp(0.0, 1.0);
      drawPixel(2, 6, Color.lerp(_greenMain, _greenLight, dotOpacity)!);
    }

    // 8. Smooth Cork Glide into Neck (-1..+1, dy = -9..-8) without harsh bounce
    if (t >= 0.68) {
      final corkEase =
          Curves.easeOutCubic.transform(((t - 0.68) / 0.12).clamp(0.0, 1.0));
      final corkAlpha = ((t - 0.68) / 0.10).clamp(0.0, 1.0);
      final corkTopY = (-12 + corkEase * 3.0).round();

      final corkOutline = outlineColor.withValues(alpha: corkAlpha);
      drawRectGrid(-2, corkTopY - 1, 5, 1, corkOutline);
      drawPixel(-2, corkTopY, corkOutline);
      drawPixel(2, corkTopY, corkOutline);
      drawPixel(-2, corkTopY + 1, corkOutline);
      drawPixel(2, corkTopY + 1, corkOutline);

      drawRectGrid(-1, corkTopY, 3, 1, _corkTop.withValues(alpha: corkAlpha));
      drawRectGrid(
          -1, corkTopY + 1, 3, 1, _corkBottom.withValues(alpha: corkAlpha));
    }

    // 9. Cyan Viewfinder L-Brackets (-11..+11, arm length 5)
    final int bLeft = -11 - bracketExpand;
    final int bRight = 11 + bracketExpand;
    final int bTop = -11 - bracketExpand;
    final int bBottom = 11 + bracketExpand;
    const int arm = 5;

    // Top-left
    drawRectGrid(bLeft, bTop, arm, 1, _cyanBracket);
    drawRectGrid(bLeft, bTop, 1, arm, _cyanBracket);
    // Top-right
    drawRectGrid(bRight - arm + 1, bTop, arm, 1, _cyanBracket);
    drawRectGrid(bRight, bTop, 1, arm, _cyanBracket);
    // Bottom-left
    drawRectGrid(bLeft, bBottom, arm, 1, _cyanBracket);
    drawRectGrid(bLeft, bBottom - arm + 1, 1, arm, _cyanBracket);
    // Bottom-right
    drawRectGrid(bRight - arm + 1, bBottom, arm, 1, _cyanBracket);
    drawRectGrid(bRight, bBottom - arm + 1, 1, arm, _cyanBracket);

    // 10. Four Asymmetric Golden `+` Sparkles Smoothly Fade & Twinkle
    if (sparkleT > 0.0) {
      void drawPlusSparkle(int sx, int sy, double phase) {
        final local = ((sparkleT * 1.4 - phase).clamp(0.0, 1.0));
        if (local <= 0.0) return;
        final centerAlpha = Curves.easeOut.transform(local);
        final tipAlpha = ((local - 0.25) / 0.75).clamp(0.0, 1.0);
        drawPixel(sx, sy, _sparkleCenter.withValues(alpha: centerAlpha));
        if (tipAlpha > 0.0) {
          final tipColor = _sparkleTip.withValues(alpha: tipAlpha);
          drawPixel(sx - 1, sy, tipColor);
          drawPixel(sx + 1, sy, tipColor);
          drawPixel(sx, sy - 1, tipColor);
          drawPixel(sx, sy + 1, tipColor);
        }
      }

      drawPlusSparkle(-23, -10, 0.00);
      drawPlusSparkle(-22, 12, 0.14);
      drawPlusSparkle(24, -7, 0.07);
      drawPlusSparkle(23, 10, 0.20);
    }
  }

  @override
  bool shouldRepaint(covariant OpeningFlaskPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
