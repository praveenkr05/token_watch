import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:token_watch/domain/entities/provider_id.dart';

/// Distinct provider mark with subtle brand tint and custom vector brand logo.
class ProviderIcon extends StatelessWidget {
  final ProviderId providerId;
  final double radius;

  const ProviderIcon({super.key, required this.providerId, this.radius = 18});

  @override
  Widget build(BuildContext context) {
    final brandColor = providerId.brandColor;
    final size = radius * 2;
    final glyphSize = size * 0.56;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: brandColor.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(radius * 0.56),
        border: Border.all(
          color: brandColor.withValues(alpha: 0.34),
          width: 1,
        ),
      ),
      child: Center(
        child: SizedBox(
          width: glyphSize,
          height: glyphSize,
          child: CustomPaint(
            painter: _ProviderLogoPainter(
              providerId: providerId,
              color: brandColor,
            ),
          ),
        ),
      ),
    );
  }
}

class _ProviderLogoPainter extends CustomPainter {
  final ProviderId providerId;
  final Color color;

  const _ProviderLogoPainter({
    required this.providerId,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    switch (providerId) {
      case ProviderId.openai:
        _paintOpenAI(canvas, size);
      case ProviderId.anthropic:
        _paintAnthropic(canvas, size);
      case ProviderId.google:
        _paintGemini(canvas, size);
      case ProviderId.copilot:
        _paintCopilot(canvas, size);
      case ProviderId.openrouter:
        _paintOpenRouter(canvas, size);
      case ProviderId.deepseek:
        _paintDeepSeek(canvas, size);
      case ProviderId.xai:
        _paintXai(canvas, size);
      case ProviderId.moonshot:
        _paintMoonshot(canvas, size);
      case ProviderId.zai:
        _paintZai(canvas, size);
      case ProviderId.chutes:
        _paintChutes(canvas, size);
    }
  }

  void _paintOpenAI(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h / 2;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.085
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 6 interlocking rounded loops rotated 60 degrees around center
    final r = w * 0.24;
    final offset = w * 0.21;
    for (int i = 0; i < 6; i++) {
      final angle = i * math.pi / 3;
      canvas.save();
      canvas.translate(cx, cy);
      canvas.rotate(angle);
      final rect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(0, -offset),
          width: r * 1.45,
          height: r * 1.75,
        ),
        Radius.circular(r * 0.72),
      );
      canvas.drawRRect(rect, stroke);
      canvas.restore();
    }
  }

  void _paintAnthropic(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.14
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Iconic slanted A-pillars: left slanted leg + right parallel slanted leg
    final path = Path()
      ..moveTo(w * 0.16, h * 0.84)
      ..lineTo(w * 0.42, h * 0.16)
      ..lineTo(w * 0.68, h * 0.84)
      ..moveTo(w * 0.26, h * 0.62)
      ..lineTo(w * 0.56, h * 0.62)
      ..moveTo(w * 0.60, h * 0.16)
      ..lineTo(w * 0.86, h * 0.84);
    canvas.drawPath(path, paint);
  }

  void _paintGemini(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h / 2;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    // 4-pointed concave Gemini star
    final path = Path()
      ..moveTo(cx, h * 0.04)
      ..quadraticBezierTo(cx, cy, w * 0.96, cy)
      ..quadraticBezierTo(cx, cy, cx, h * 0.96)
      ..quadraticBezierTo(cx, cy, w * 0.04, cy)
      ..quadraticBezierTo(cx, cy, cx, h * 0.04)
      ..close();
    canvas.drawPath(path, fill);
  }

  void _paintCopilot(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.105
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    // Headband arch
    final arch = Path()
      ..moveTo(w * 0.18, h * 0.46)
      ..quadraticBezierTo(w * 0.50, h * 0.12, w * 0.82, h * 0.46);
    canvas.drawPath(arch, stroke);

    // Visor goggles
    final visor = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.10, h * 0.42, w * 0.80, h * 0.40),
      Radius.circular(w * 0.18),
    );
    canvas.drawRRect(visor, stroke);

    // Dual visor eyes
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.28, h * 0.54, w * 0.12, h * 0.16),
        Radius.circular(w * 0.06),
      ),
      fill,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.60, h * 0.54, w * 0.12, h * 0.16),
        Radius.circular(w * 0.06),
      ),
      fill,
    );
  }

  void _paintOpenRouter(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.105
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    // Split routing paths from left node to two right nodes
    final path = Path()
      ..moveTo(w * 0.18, h * 0.50)
      ..lineTo(w * 0.42, h * 0.50)
      ..cubicTo(w * 0.56, h * 0.50, w * 0.56, h * 0.24, w * 0.80, h * 0.24)
      ..moveTo(w * 0.42, h * 0.50)
      ..cubicTo(w * 0.56, h * 0.50, w * 0.56, h * 0.76, w * 0.80, h * 0.76);
    canvas.drawPath(path, stroke);

    canvas.drawCircle(Offset(w * 0.16, h * 0.50), w * 0.09, fill);
    canvas.drawCircle(Offset(w * 0.84, h * 0.24), w * 0.09, fill);
    canvas.drawCircle(Offset(w * 0.84, h * 0.76), w * 0.09, fill);
  }

  void _paintDeepSeek(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final cutout = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    // Stylized whale silhouette with tail fin
    final body = Path()
      ..moveTo(w * 0.12, h * 0.56)
      ..quadraticBezierTo(w * 0.10, h * 0.26, w * 0.46, h * 0.26)
      ..quadraticBezierTo(w * 0.76, h * 0.26, w * 0.84, h * 0.52)
      ..quadraticBezierTo(w * 0.90, h * 0.34, w * 0.94, h * 0.24)
      ..quadraticBezierTo(w * 0.92, h * 0.54, w * 0.80, h * 0.68)
      ..quadraticBezierTo(w * 0.54, h * 0.84, w * 0.22, h * 0.74)
      ..quadraticBezierTo(w * 0.12, h * 0.68, w * 0.12, h * 0.56)
      ..close();
    canvas.drawPath(body, fill);
    canvas.drawCircle(Offset(w * 0.32, h * 0.48), w * 0.055, cutout);
  }

  void _paintXai(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.13
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      Offset(w * 0.22, h * 0.20),
      Offset(w * 0.78, h * 0.80),
      stroke,
    );
    canvas.drawLine(
      Offset(w * 0.78, h * 0.20),
      Offset(w * 0.22, h * 0.80),
      stroke,
    );
  }

  void _paintMoonshot(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final outer = Path()
      ..addOval(Rect.fromCircle(
          center: Offset(w * 0.48, h * 0.50), radius: w * 0.34));
    final inner = Path()
      ..addOval(Rect.fromCircle(
          center: Offset(w * 0.62, h * 0.42), radius: w * 0.28));
    final crescent = Path.combine(PathOperation.difference, outer, inner);
    canvas.drawPath(crescent, fill);
    canvas.drawCircle(Offset(w * 0.74, h * 0.28), w * 0.06, fill);
  }

  void _paintZai(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.125
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(w * 0.22, h * 0.24)
      ..lineTo(w * 0.78, h * 0.24)
      ..lineTo(w * 0.22, h * 0.76)
      ..lineTo(w * 0.78, h * 0.76);
    canvas.drawPath(path, stroke);
  }

  void _paintChutes(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.115
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (final y in [0.28, 0.50, 0.72]) {
      final path = Path()
        ..moveTo(w * 0.20, h * (y - 0.08))
        ..lineTo(w * 0.50, h * (y + 0.08))
        ..lineTo(w * 0.80, h * (y - 0.08));
      canvas.drawPath(path, stroke);
    }
  }

  @override
  bool shouldRepaint(covariant _ProviderLogoPainter oldDelegate) {
    return oldDelegate.providerId != providerId || oldDelegate.color != color;
  }
}
