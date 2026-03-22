import 'dart:math';
import 'package:flutter/material.dart';

class DiceWidget extends StatefulWidget {
  final int faceValue;
  final bool enabled;
  final VoidCallback onRolled;
  final Color borderColor;
  /// Increment this value to trigger a roll animation externally (for bots).
  final int rollTrigger;

  const DiceWidget({
    super.key,
    required this.faceValue,
    required this.enabled,
    required this.onRolled,
    required this.borderColor,
    this.rollTrigger = 0,
  });

  @override
  State<DiceWidget> createState() => _DiceWidgetState();
}

class _DiceWidgetState extends State<DiceWidget> with TickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _rot;
  late AnimationController _glowCtrl;
  late Animation<double> _glowAnim;
  int _displayFace = 1;
  bool _rolling = false;
  bool _randomized = false;
  int _lastTrigger = 0;

  @override
  void initState() {
    super.initState();
    _displayFace = widget.faceValue.clamp(1, 6);
    _lastTrigger = widget.rollTrigger;
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
    _rot = Tween<double>(begin: 0, end: 2 * pi).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
    _ctrl.addListener(() {
      if (_ctrl.value > 0.5 && !_randomized) {
        _randomized = true;
        setState(() => _displayFace = Random().nextInt(6) + 1);
      }
    });
    _ctrl.addStatusListener((s) {
      if (s == AnimationStatus.completed) {
        setState(() => _rolling = false);
        widget.onRolled();
      }
    });

    // Pulsing glow animation
    _glowCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _glowAnim = Tween<double>(begin: 0.3, end: 1.0).animate(
      CurvedAnimation(parent: _glowCtrl, curve: Curves.easeInOut),
    );
    if (widget.enabled) {
      _glowCtrl.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(DiceWidget old) {
    super.didUpdateWidget(old);
    if (!_rolling && widget.faceValue >= 1 && widget.faceValue <= 6) {
      _displayFace = widget.faceValue;
    }
    if (widget.enabled && !_glowCtrl.isAnimating) {
      _glowCtrl.repeat(reverse: true);
    } else if (!widget.enabled && _glowCtrl.isAnimating) {
      _glowCtrl.stop();
      _glowCtrl.value = 0.0;
    }
    // External roll trigger (for bots)
    if (widget.rollTrigger != _lastTrigger) {
      _lastTrigger = widget.rollTrigger;
      _startRoll();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _glowCtrl.dispose();
    super.dispose();
  }

  void _startRoll() {
    if (_rolling) return;
    _randomized = false;
    _rolling = true;
    _ctrl.forward(from: 0);
  }

  void _roll() {
    if (!widget.enabled || _rolling) return;
    debugPrint('🎲 DICE TAPPED — enabled: ${widget.enabled}, face: $_displayFace');
    _startRoll();
  }

  List<Offset> _pips(int face) {
    switch (face) {
      case 1: return [const Offset(0.50, 0.50)];
      case 2: return [const Offset(0.30, 0.30), const Offset(0.70, 0.70)];
      case 3: return [const Offset(0.30, 0.30), const Offset(0.50, 0.50), const Offset(0.70, 0.70)];
      case 4: return [const Offset(0.30, 0.30), const Offset(0.70, 0.30), const Offset(0.30, 0.70), const Offset(0.70, 0.70)];
      case 5: return [const Offset(0.30, 0.30), const Offset(0.70, 0.30), const Offset(0.50, 0.50), const Offset(0.30, 0.70), const Offset(0.70, 0.70)];
      case 6: return [const Offset(0.30, 0.22), const Offset(0.70, 0.22), const Offset(0.30, 0.50), const Offset(0.70, 0.50), const Offset(0.30, 0.78), const Offset(0.70, 0.78)];
      default: return [];
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _roll,
      child: AnimatedBuilder(
        animation: Listenable.merge([_rot, _glowAnim]),
        builder: (_, __) {
          final glowIntensity = widget.enabled ? _glowAnim.value : 0.0;
          return Container(
            decoration: widget.enabled
                ? BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: widget.borderColor.withValues(alpha: 0.6 * glowIntensity),
                        blurRadius: 20 * glowIntensity,
                        spreadRadius: 4 * glowIntensity,
                      ),
                      BoxShadow(
                        color: widget.borderColor.withValues(alpha: 0.3 * glowIntensity),
                        blurRadius: 40 * glowIntensity,
                        spreadRadius: 8 * glowIntensity,
                      ),
                    ],
                  )
                : null,
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.003)
                ..rotateY(_rot.value),
              child: Opacity(
                opacity: (widget.enabled || _rolling) ? 1.0 : 0.3,
                child: CustomPaint(
                  painter: _DicePainter(
                    faceValue: _displayFace,
                    borderColor: widget.borderColor,
                    pips: _pips(_displayFace),
                  ),
                  size: const Size(68, 68),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DicePainter extends CustomPainter {
  final int faceValue;
  final Color borderColor;
  final List<Offset> pips;

  _DicePainter({
    required this.faceValue,
    required this.borderColor,
    required this.pips,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(w * 0.18),
    );

    // Shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w / 2, w + 2),
        width: w * 0.6,
        height: 6,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.15),
    );

    // White face
    canvas.drawRRect(rrect, Paint()..color = Colors.white);

    // Colored border
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.06,
    );

    // 3D highlight
    canvas.drawArc(
      Rect.fromLTWH(-w * 0.1, -w * 0.1, w * 0.7, w * 0.7),
      pi, pi / 2, false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.3)
        ..strokeWidth = w * 0.07
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );

    // 3D shadow
    canvas.drawArc(
      Rect.fromLTWH(w * 0.4, w * 0.4, w * 0.7, w * 0.7),
      0, pi / 2, false,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.08)
        ..strokeWidth = w * 0.05
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );

    // Pips
    final pipPaint = Paint()..color = const Color(0xFF111827);
    for (final p in pips) {
      canvas.drawCircle(Offset(p.dx * w, p.dy * w), w * 0.08, pipPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _DicePainter old) =>
      old.faceValue != faceValue || old.borderColor != borderColor;
}
