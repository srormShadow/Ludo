import 'package:flutter/material.dart';

class PawnPainter {
  /// Draws a chess-pawn silhouette.
  /// The pawn has: ball head, narrow neck, flared collar, tapered body, wide base.
  static void paint(Canvas canvas, Offset center, double size, Color color) {
    final r = size / 2;

    // Proportions (relative to radius)
    final headR = r * 0.32;
    final headCY = center.dy - r * 0.52;

    final neckTopY = headCY + headR * 0.85;
    final neckW = r * 0.18;

    final collarY = center.dy - r * 0.05;
    final collarW = r * 0.55;

    final baseY = center.dy + r * 0.55;
    final baseW = r * 0.72;
    final baseH = r * 0.22;

    final darkColor = Color.lerp(color, Colors.black, 0.3)!;
    final lightColor = Color.lerp(color, Colors.white, 0.25)!;

    // Shadow under base
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx, baseY + baseH * 0.3),
        width: baseW * 2.1,
        height: baseH * 0.8,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.2),
    );

    // Body path: neck → collar → body → base (filled shape)
    final bodyPath = Path();
    // Start at left neck
    bodyPath.moveTo(center.dx - neckW, neckTopY);
    // Curve out to left collar
    bodyPath.quadraticBezierTo(
      center.dx - neckW, collarY - r * 0.1,
      center.dx - collarW, collarY,
    );
    // Curve down to left base
    bodyPath.quadraticBezierTo(
      center.dx - collarW * 0.7, baseY - baseH,
      center.dx - baseW, baseY,
    );
    // Base bottom arc
    bodyPath.quadraticBezierTo(
      center.dx - baseW, baseY + baseH,
      center.dx, baseY + baseH,
    );
    bodyPath.quadraticBezierTo(
      center.dx + baseW, baseY + baseH,
      center.dx + baseW, baseY,
    );
    // Right base up to collar
    bodyPath.quadraticBezierTo(
      center.dx + collarW * 0.7, baseY - baseH,
      center.dx + collarW, collarY,
    );
    // Right collar up to neck
    bodyPath.quadraticBezierTo(
      center.dx + neckW, collarY - r * 0.1,
      center.dx + neckW, neckTopY,
    );
    bodyPath.close();

    // Draw body with gradient
    final bodyGradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [lightColor, color, darkColor],
    );
    final bodyRect = Rect.fromLTRB(
      center.dx - baseW, neckTopY, center.dx + baseW, baseY + baseH,
    );
    canvas.drawPath(
      bodyPath,
      Paint()..shader = bodyGradient.createShader(bodyRect),
    );

    // Body outline
    canvas.drawPath(
      bodyPath,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = size * 0.025,
    );

    // Head circle with gradient
    final headGradient = RadialGradient(
      center: const Alignment(-0.3, -0.35),
      radius: 1.0,
      colors: [lightColor, color, darkColor],
    );
    final headRect = Rect.fromCircle(center: Offset(center.dx, headCY), radius: headR);
    canvas.drawCircle(
      Offset(center.dx, headCY),
      headR,
      Paint()..shader = headGradient.createShader(headRect),
    );

    // Head outline
    canvas.drawCircle(
      Offset(center.dx, headCY),
      headR,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = size * 0.025,
    );

    // Specular highlight on head
    canvas.drawCircle(
      Offset(center.dx - headR * 0.28, headCY - headR * 0.3),
      headR * 0.25,
      Paint()..color = Colors.white.withValues(alpha: 0.55),
    );

    // Collar accent line
    final collarPath = Path()
      ..moveTo(center.dx - collarW * 0.85, collarY + r * 0.02)
      ..quadraticBezierTo(
        center.dx, collarY - r * 0.06,
        center.dx + collarW * 0.85, collarY + r * 0.02,
      );
    canvas.drawPath(
      collarPath,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = size * 0.02
        ..strokeCap = StrokeCap.round,
    );
  }
}
