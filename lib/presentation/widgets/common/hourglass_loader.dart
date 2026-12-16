import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:token_watch/core/constants/app_colors.dart';

/// Animated hourglass loader matching the Token Watch brand identity.
class HourglassLoader extends StatefulWidget {
  final double size;
  final Color? frameColor;
  final Color? sandColor;

  const HourglassLoader({
    super.key,
    this.size = 28,
    this.frameColor,
    this.sandColor,
  });

  @override
  State<HourglassLoader> createState() => _HourglassLoaderState();
}

class _HourglassLoaderState extends State<HourglassLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final frameColor = widget.frameColor ?? cs.primary;
    final sandColor = widget.sandColor ?? AppColors.secondaryDark;

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;
          // 0.0..0.75: sand flows; 0.75..1.0: smooth 180-degree flip
          final flow = (t / 0.75).clamp(0.0, 1.0);
          final flipProgress =
              t > 0.75 ? Curves.easeInOut.transform((t - 0.75) / 0.25) : 0.0;

          return Transform.rotate(
            angle: flipProgress * math.pi,
            child: CustomPaint(
              painter: _HourglassPainter(
                progress: flow,
                frameColor: frameColor,
                sandColor: sandColor,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _HourglassPainter extends CustomPainter {
  final double progress;
  final Color frameColor;
  final Color sandColor;

  const _HourglassPainter({
    required this.progress,
    required this.frameColor,
    required this.sandColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final strokeW = (w * 0.085).clamp(1.3, 3.0);

    final framePaint = Paint()
      ..color = frameColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final sandPaint = Paint()
      ..color = sandColor
      ..style = PaintingStyle.fill;

    // Top & bottom caps
    canvas.drawLine(
        Offset(w * 0.22, h * 0.12), Offset(w * 0.78, h * 0.12), framePaint);
    canvas.drawLine(
        Offset(w * 0.22, h * 0.88), Offset(w * 0.78, h * 0.88), framePaint);

    // Tapered glass silhouette
    final glass = Path()
      ..moveTo(w * 0.26, h * 0.12)
      ..lineTo(w * 0.74, h * 0.12)
      ..quadraticBezierTo(w * 0.72, h * 0.36, w * 0.53, h * 0.49)
      ..lineTo(w * 0.53, h * 0.51)
      ..quadraticBezierTo(w * 0.72, h * 0.64, w * 0.74, h * 0.88)
      ..lineTo(w * 0.26, h * 0.88)
      ..quadraticBezierTo(w * 0.28, h * 0.64, w * 0.47, h * 0.51)
      ..lineTo(w * 0.47, h * 0.49)
      ..quadraticBezierTo(w * 0.28, h * 0.36, w * 0.26, h * 0.12)
      ..close();

    // Top sand triangle draining down
    final topRemain = 1.0 - progress;
    if (topRemain > 0.04) {
      final topY = h * (0.46 - 0.24 * topRemain);
      final halfW = w * 0.18 * topRemain;
      final topSand = Path()
        ..moveTo(w * 0.50 - halfW, topY)
        ..lineTo(w * 0.50 + halfW, topY)
        ..lineTo(w * 0.50, h * 0.47)
        ..close();
      canvas.drawPath(topSand, sandPaint);
    }

    // Bottom sand mound rising up
    if (progress > 0.04) {
      final botTopY = h * (0.85 - 0.22 * progress);
      final botSand = Path()
        ..moveTo(w * 0.32, h * 0.85)
        ..lineTo(w * 0.68, h * 0.85)
        ..lineTo(w * (0.50 + 0.08 * progress), botTopY)
        ..lineTo(w * (0.50 - 0.08 * progress), botTopY)
        ..close();
      canvas.drawPath(botSand, sandPaint);
    }

    // Falling stream while flowing
    if (progress > 0.02 && progress < 0.96) {
      canvas.drawLine(
        Offset(w * 0.50, h * 0.49),
        Offset(w * 0.50, h * 0.80),
        Paint()
          ..color = sandColor.withValues(alpha: 0.85)
          ..strokeWidth = (strokeW * 0.7).clamp(1.0, 2.0)
          ..strokeCap = StrokeCap.round,
      );
    }

    canvas.drawPath(glass, framePaint);
  }

  @override
  bool shouldRepaint(covariant _HourglassPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.frameColor != frameColor ||
        oldDelegate.sandColor != sandColor;
  }
}
