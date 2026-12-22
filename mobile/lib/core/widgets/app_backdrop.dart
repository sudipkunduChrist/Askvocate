import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Decorative backdrop: soft wave shapes in the top-right and bottom-left
/// corners, painted behind the screen content. Tints come from the theme
/// extension (lavender in light mode, deep blue in dark mode).
class AppBackdrop extends StatelessWidget {
  const AppBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: RepaintBoundary(
                child: CustomPaint(
                  isComplex: true,
                  willChange: false,
                  painter: _WaveBackdropPainter(
                    topColor: semantic.waveA,
                    bottomColor: semantic.waveB,
                  ),
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _WaveBackdropPainter extends CustomPainter {
  const _WaveBackdropPainter({
    required this.topColor,
    required this.bottomColor,
  });

  final Color topColor;
  final Color bottomColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Top-right flowing wave with two layered bands.
    final topOuter = Path()
      ..moveTo(w * 0.30, 0)
      ..cubicTo(w * 0.50, h * 0.10, w * 0.72, h * 0.05, w * 0.86, h * 0.16)
      ..cubicTo(w * 0.95, h * 0.23, w, h * 0.32, w, h * 0.46)
      ..lineTo(w, 0)
      ..close();
    final topInner = Path()
      ..moveTo(w * 0.42, 0)
      ..cubicTo(w * 0.58, h * 0.07, w * 0.74, h * 0.04, w * 0.86, h * 0.12)
      ..cubicTo(w * 0.94, h * 0.17, w, h * 0.24, w, h * 0.34)
      ..lineTo(w, 0)
      ..close();

    canvas.drawPath(
      topOuter,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topRight,
          end: Alignment(-0.35, 0.75),
          colors: [
            topColor.withValues(alpha: 0.95),
            topColor.withValues(alpha: 0.45),
            topColor.withValues(alpha: 0),
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
    canvas.drawPath(
      topInner,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topRight,
          end: Alignment(-0.1, 0.55),
          colors: [
            topColor.withValues(alpha: 0.55),
            topColor.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    // Bottom-left wave, mirrored in feel.
    final bottomOuter = Path()
      ..moveTo(0, h * 0.70)
      ..cubicTo(w * 0.16, h * 0.74, w * 0.30, h * 0.86, w * 0.48, h)
      ..lineTo(0, h)
      ..close();
    final bottomInner = Path()
      ..moveTo(0, h * 0.80)
      ..cubicTo(w * 0.12, h * 0.83, w * 0.22, h * 0.91, w * 0.34, h)
      ..lineTo(0, h)
      ..close();

    canvas.drawPath(
      bottomOuter,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment(0.55, -0.35),
          colors: [
            bottomColor.withValues(alpha: 0.95),
            bottomColor.withValues(alpha: 0.45),
            bottomColor.withValues(alpha: 0),
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
    canvas.drawPath(
      bottomInner,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment(0.15, 0.35),
          colors: [
            bottomColor.withValues(alpha: 0.5),
            bottomColor.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
  }

  @override
  bool shouldRepaint(covariant _WaveBackdropPainter oldDelegate) {
    return oldDelegate.topColor != topColor ||
        oldDelegate.bottomColor != bottomColor;
  }
}
