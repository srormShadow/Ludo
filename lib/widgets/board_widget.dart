import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/types.dart';
import '../core/ludo_rules.dart';
import '../core/game_engine.dart';
import 'pawn_painter.dart';

class BoardWidget extends StatefulWidget {
  final GameState gameState;
  final CaptureEvent? lastCapture;
  final MoveEvent? lastMove;
  final void Function(PlayerColor color, int tokenIndex) onTokenTap;
  final VoidCallback? onMoveAnimComplete;

  const BoardWidget({
    super.key,
    required this.gameState,
    this.lastCapture,
    this.lastMove,
    required this.onTokenTap,
    this.onMoveAnimComplete,
  });

  @override
  State<BoardWidget> createState() => _BoardWidgetState();
}

class _BoardWidgetState extends State<BoardWidget>
    with TickerProviderStateMixin {
  // Capture animation
  AnimationController? _captureAnim;
  Animation<double>? _captureCurve;
  CaptureEvent? _activeCapture;
  CaptureEvent? _lastProcessedCapture;
  int? _captureFromAbs;

  // Move animation
  AnimationController? _moveAnim;
  MoveEvent? _activeMove;
  MoveEvent? _lastProcessedMove;
  List<List<int>> _moveWaypoints = [];  // grid coords for each step

  @override
  void didUpdateWidget(BoardWidget old) {
    super.didUpdateWidget(old);
    // Capture animation
    final cap = widget.lastCapture;
    if (cap != null && !identical(cap, _lastProcessedCapture)) {
      _lastProcessedCapture = cap;
      _startCaptureAnimation(cap);
    }
    // Move animation
    final mv = widget.lastMove;
    if (mv != null && !identical(mv, _lastProcessedMove)) {
      _lastProcessedMove = mv;
      _startMoveAnimation(mv);
    }
  }

  // ─── Move Animation ───

  void _startMoveAnimation(MoveEvent event) {
    _moveAnim?.dispose();
    _moveAnim = null;
    _activeMove = event;

    // Build waypoints: list of grid coords for each step
    _moveWaypoints = _computeWaypoints(event);

    if (_moveWaypoints.length <= 1) {
      // No intermediate steps, just snap
      _activeMove = null;
      widget.onMoveAnimComplete?.call();
      return;
    }

    // Duration: 120ms per step
    final duration = Duration(milliseconds: 120 * (_moveWaypoints.length - 1));
    _moveAnim = AnimationController(vsync: this, duration: duration);
    _moveAnim!.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() {
          _activeMove = null;
          _moveWaypoints = [];
        });
        widget.onMoveAnimComplete?.call();
      }
    });
    _moveAnim!.addListener(() { if (mounted) setState(() {}); });
    _moveAnim!.forward();
    setState(() {});
  }

  List<List<int>> _computeWaypoints(MoveEvent event) {
    final waypoints = <List<int>>[];

    if (event.fromStatus == 'home') {
      // Coming out of home: show at start position
      final startGrid = LudoRules.tokenPositionToGrid(
        event.color, 0, 'path',
      );
      waypoints.add(startGrid);
      return waypoints;
    }

    // Walk through each intermediate position
    for (int s = 0; s <= event.steps; s++) {
      final pos = event.fromPosition + s;
      String status = event.fromStatus;

      if (event.fromStatus == 'path') {
        if (pos > 51) {
          // Entering home column
          status = 'home_column';
        }
      }

      final grid = LudoRules.tokenPositionToGrid(event.color, pos, status);
      waypoints.add(grid);
    }

    return waypoints;
  }

  Offset? _getAnimatedPosition(Token token, double cellSize) {
    if (_activeMove == null || _moveAnim == null) return null;
    final mv = _activeMove!;
    if (mv.color != token.color || mv.tokenIndex != token.index) return null;
    if (_moveWaypoints.length < 2) return null;

    final progress = _moveAnim!.value;
    final totalSteps = _moveWaypoints.length - 1;
    final exactStep = progress * totalSteps;
    final stepIndex = exactStep.floor().clamp(0, totalSteps - 1);
    final stepFraction = exactStep - stepIndex;

    final from = _moveWaypoints[stepIndex];
    final to = _moveWaypoints[(stepIndex + 1).clamp(0, totalSteps)];

    final fromX = (from[1] + 0.5) * cellSize;
    final fromY = (from[0] + 0.5) * cellSize;
    final toX = (to[1] + 0.5) * cellSize;
    final toY = (to[0] + 0.5) * cellSize;

    return Offset(
      fromX + (toX - fromX) * stepFraction,
      fromY + (toY - fromY) * stepFraction,
    );
  }

  // ─── Capture Animation ───

  void _startCaptureAnimation(CaptureEvent event) {
    _captureAnim?.dispose();
    _captureAnim = null;
    _captureCurve = null;
    _activeCapture = event;
    _captureFromAbs = event.capturedFromAbs;

    _captureAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _captureCurve = CurvedAnimation(
      parent: _captureAnim!,
      curve: Curves.easeInOutCubic,
    );
    _captureAnim!.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() {
          _activeCapture = null;
          _captureFromAbs = null;
        });
      }
    });
    _captureAnim!.addListener(() { if (mounted) setState(() {}); });
    _captureAnim!.forward();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _captureAnim?.dispose();
    _captureAnim = null;
    _moveAnim?.dispose();
    _moveAnim = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final boardSize = constraints.maxWidth;
        final cellSize = boardSize / 15;

        return Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF5F0E8),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.4),
                    blurRadius: 30,
                    spreadRadius: -5,
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  CustomPaint(
                    size: Size(boardSize, boardSize),
                    painter: _BoardGridPainter(cellSize),
                  ),
                  _buildHomeZone(PlayerColor.red, 0, 0, cellSize, boardSize),
                  _buildHomeZone(PlayerColor.green, 0, 9, cellSize, boardSize),
                  _buildHomeZone(PlayerColor.blue, 9, 0, cellSize, boardSize),
                  _buildHomeZone(PlayerColor.yellow, 9, 9, cellSize, boardSize),
                  _buildCenter(cellSize),
                  ..._buildPathTokens(cellSize),
                  if (_activeCapture != null && _captureFromAbs != null)
                    _buildCaptureOverlay(cellSize),
                ],
              ),
            );
          },
        );
  }

  Widget _buildCaptureOverlay(double cellSize) {
    final event = _activeCapture!;
    final fromAbs = _captureFromAbs!;

    final fromCoords = LudoRules.absToGrid(fromAbs);
    final fromX = (fromCoords[1] + 0.5) * cellSize;
    final fromY = (fromCoords[0] + 0.5) * cellSize;

    final homeOrigin = _homeZoneOrigin(event.capturedColor);
    final zoneSize = cellSize * 6;
    final toX = homeOrigin[1] * cellSize + zoneSize / 2;
    final toY = homeOrigin[0] * cellSize + zoneSize / 2;

    final pawnSize = cellSize * 0.72;

    return AnimatedBuilder(
      animation: _captureAnim!,
      builder: (context, child) {
        final t = _captureCurve?.value ?? 0.0;
        final cx = fromX + (toX - fromX) * t;
        final cy = fromY + (toY - fromY) * t - math.sin(t * math.pi) * cellSize * 3;
        final opacity = 1.0 - (t * 0.3);
        final scale = 1.0 + math.sin(t * math.pi) * 0.3;

        return Positioned(
          left: cx - pawnSize * scale / 2,
          top: cy - pawnSize * scale / 2,
          width: pawnSize * scale,
          height: pawnSize * scale,
          child: Opacity(
            opacity: opacity.clamp(0.0, 1.0),
            child: CustomPaint(
              painter: _SinglePawnPainter(playerColors[event.capturedColor]!),
            ),
          ),
        );
      },
    );
  }

  List<int> _homeZoneOrigin(PlayerColor color) {
    switch (color) {
      case PlayerColor.red:    return [0, 0];
      case PlayerColor.green:  return [0, 9];
      case PlayerColor.blue:   return [9, 0];
      case PlayerColor.yellow: return [9, 9];
    }
  }

  Widget _buildHomeZone(
    PlayerColor color, int row, int col, double cellSize, double boardSize,
  ) {
    final zoneSize = cellSize * 6;
    final tokens = widget.gameState.players[color]!.tokens
        .where((t) => t.status == 'home')
        .toList();
    final hex = playerColors[color]!;
    final canSelect = widget.gameState.currentTurn == color &&
        widget.gameState.phase == GamePhase.moving &&
        widget.gameState.diceValue == 6;

    final c = Offset(zoneSize / 2, zoneSize / 2);
    final slotR = zoneSize * 0.10;
    final g = zoneSize * 0.05;
    final d = slotR + g / 2;

    final slots = [
      c + Offset(-d, -d),
      c + Offset(d, -d),
      c + Offset(-d, d),
      c + Offset(d, d),
    ];

    return Positioned(
      left: col * cellSize,
      top: row * cellSize,
      width: zoneSize,
      height: zoneSize,
      child: Container(
        decoration: BoxDecoration(
          color: hex.withValues(alpha: 0.15),
        ),
        child: CustomPaint(
          painter: _HomeZonePainter(
            color: hex,
            tokens: tokens,
            slots: slots,
            slotR: slotR,
            canSelect: canSelect,
          ),
          child: Stack(
            children: List.generate(4, (i) {
              final occupied = tokens.any((t) => t.index == i);
              if (!occupied || !canSelect) return const SizedBox.shrink();
              return Positioned(
                left: slots[i].dx - slotR - 4,
                top: slots[i].dy - slotR - 4,
                width: (slotR + 4) * 2,
                height: (slotR + 4) * 2,
                child: GestureDetector(
                  onTap: () {
                    debugPrint('🏠 HOME TOKEN TAPPED — ${color.name} index $i');
                    widget.onTokenTap(color, i);
                  },
                  behavior: HitTestBehavior.opaque,
                  child: const SizedBox.expand(),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  Widget _buildCenter(double cellSize) {
    final size = cellSize * 3;
    return Positioned(
      left: 6 * cellSize,
      top: 6 * cellSize,
      width: size,
      height: size,
      child: CustomPaint(
        painter: _CenterPainter(),
        size: Size(size, size),
      ),
    );
  }

  List<Widget> _buildPathTokens(double cellSize) {
    final allTokens = widget.gameState.players.values
        .expand((p) => p.tokens)
        .where((t) => t.status != 'home')
        .toList();

    // Group tokens by grid square for stacking
    final gridGroups = <String, List<Token>>{};
    for (final token in allTokens) {
      if (_activeMove != null &&
          _activeMove!.color == token.color &&
          _activeMove!.tokenIndex == token.index) {
        continue; // skip animated token from grouping
      }
      List<int> coords;
      if (token.status == 'path') {
        final absPos = LudoRules.getAbsolutePosition(token) as int;
        coords = LudoRules.absToGrid(absPos);
      } else if (token.status == 'home_column') {
        coords = LudoRules.homeColumnToGrid(token.color, token.position - 52);
      } else {
        coords = [7, 7];
      }
      final key = '${coords[0]}_${coords[1]}';
      gridGroups.putIfAbsent(key, () => []).add(token);
    }

    final widgets = <Widget>[];

    // Render grouped tokens with stacking offsets
    for (final entry in gridGroups.entries) {
      final tokensInCell = entry.value;
      final count = tokensInCell.length;

      for (int gi = 0; gi < count; gi++) {
        final token = tokensInCell[gi];
        final basePawnSize = cellSize * 0.72;
        // Shrink when stacking
        final scale = count == 1 ? 1.0 : (count == 2 ? 0.7 : 0.55);
        final pawnSize = basePawnSize * scale;

        List<int> coords;
        if (token.status == 'path') {
          final absPos = LudoRules.getAbsolutePosition(token) as int;
          coords = LudoRules.absToGrid(absPos);
        } else if (token.status == 'home_column') {
          coords = LudoRules.homeColumnToGrid(token.color, token.position - 52);
        } else {
          coords = [7, 7];
        }

        var cx = (coords[1] + 0.5) * cellSize;
        var cy = (coords[0] + 0.5) * cellSize;

        // Offset for stacking
        if (count == 2) {
          final off = cellSize * 0.15;
          cx += gi == 0 ? -off : off;
          cy += gi == 0 ? -off : off;
        } else if (count == 3) {
          final off = cellSize * 0.18;
          if (gi == 0) { cx -= off; cy -= off; }
          else if (gi == 1) { cx += off; cy -= off; }
          else { cy += off; }
        } else if (count >= 4) {
          final off = cellSize * 0.18;
          cx += (gi % 2 == 0 ? -off : off);
          cy += (gi < 2 ? -off : off);
        }

        final isSelectable = widget.gameState.currentTurn == token.color &&
            widget.gameState.phase == GamePhase.moving &&
            LudoRules.canMove(token, widget.gameState.diceValue);

        widgets.add(Positioned(
          key: ValueKey(token.id),
          left: cx - pawnSize / 2,
          top: cy - pawnSize / 2,
          width: pawnSize,
          height: pawnSize,
          child: GestureDetector(
            onTap: isSelectable
                ? () {
                    debugPrint('🎯 PATH TOKEN TAP — ${token.color.name} idx ${token.index}');
                    widget.onTokenTap(token.color, token.index);
                  }
                : null,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
              decoration: isSelectable
                  ? BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: playerColors[token.color]!.withValues(alpha: 0.5),
                          blurRadius: 8,
                          spreadRadius: 1,
                        ),
                      ],
                    )
                  : null,
              child: CustomPaint(
                painter: _SinglePawnPainter(playerColors[token.color]!),
              ),
            ),
          ),
        ));
      }
    }

    // Add animated moving token on top
    for (final token in allTokens) {
      final animPos = _getAnimatedPosition(token, cellSize);
      if (animPos != null) {
        final pawnSize = cellSize * 0.72;
        widgets.add(Positioned(
          key: ValueKey('${token.id}_anim'),
          left: animPos.dx - pawnSize / 2,
          top: animPos.dy - pawnSize / 2,
          width: pawnSize,
          height: pawnSize,
          child: CustomPaint(
            painter: _SinglePawnPainter(playerColors[token.color]!),
          ),
        ));
      }
    }

    return widgets;
  }
}

/* ═══════════════════════════════════════════
   Custom Painters
   ═══════════════════════════════════════════ */

class _BoardGridPainter extends CustomPainter {
  final double cellSize;
  _BoardGridPainter(this.cellSize);

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = const Color(0xFFD4CFC4).withValues(alpha: 0.4)
      ..strokeWidth = 0.5;

    for (int i = 0; i <= 15; i++) {
      final d = i * cellSize;
      canvas.drawLine(Offset(d, 0), Offset(d, size.height), linePaint);
      canvas.drawLine(Offset(0, d), Offset(size.width, d), linePaint);
    }

    _fillHomeColumn(canvas, 7, 1, 5, true, playerColors[PlayerColor.red]!);
    _fillHomeColumn(canvas, 7, 9, 13, true, playerColors[PlayerColor.yellow]!);
    _fillHomeColumn(canvas, 1, 7, 5, false, playerColors[PlayerColor.green]!);
    _fillHomeColumn(canvas, 9, 7, 13, false, playerColors[PlayerColor.blue]!);

    _fillCell(canvas, 6, 1, playerColors[PlayerColor.red]!.withValues(alpha: 0.5));
    _fillCell(canvas, 1, 8, playerColors[PlayerColor.green]!.withValues(alpha: 0.5));
    _fillCell(canvas, 8, 13, playerColors[PlayerColor.yellow]!.withValues(alpha: 0.5));
    _fillCell(canvas, 13, 6, playerColors[PlayerColor.blue]!.withValues(alpha: 0.5));

    const safeCoords = [
      [6, 1], [2, 6], [1, 8], [6, 12], [8, 13], [12, 8], [13, 6], [8, 2],
    ];
    for (final sc in safeCoords) {
      _drawStar(canvas, sc[0], sc[1]);
    }
  }

  void _fillHomeColumn(Canvas canvas, int fixedRow, int fixedCol, int end, bool horizontal, Color color) {
    final paint = Paint()..color = color.withValues(alpha: 0.2);
    if (horizontal) {
      final startCol = fixedCol < end ? fixedCol : end;
      final endCol = fixedCol < end ? end : fixedCol;
      for (int c = startCol; c <= endCol; c++) {
        canvas.drawRect(
          Rect.fromLTWH(c * cellSize, fixedRow * cellSize, cellSize, cellSize),
          paint,
        );
      }
    } else {
      final startRow = fixedRow < end ? fixedRow : end;
      final endRow = fixedRow < end ? end : fixedRow;
      for (int r = startRow; r <= endRow; r++) {
        canvas.drawRect(
          Rect.fromLTWH(fixedCol * cellSize, r * cellSize, cellSize, cellSize),
          paint,
        );
      }
    }
  }

  void _fillCell(Canvas canvas, int r, int c, Color color) {
    canvas.drawRect(
      Rect.fromLTWH(c * cellSize, r * cellSize, cellSize, cellSize),
      Paint()..color = color,
    );
  }

  void _drawStar(Canvas canvas, int r, int c) {
    final cx = (c + 0.5) * cellSize;
    final cy = (r + 0.5) * cellSize;
    final starSize = cellSize * 0.3;
    final paint = Paint()..color = const Color(0xFFE8B500).withValues(alpha: 0.7);

    final path = Path();
    for (int i = 0; i < 5; i++) {
      final angle = -3.14159 / 2 + i * 3.14159 * 2 / 5;
      final innerAngle = angle + 3.14159 / 5;
      final outerX = cx + starSize * 1.0 * _cos(angle);
      final outerY = cy + starSize * 1.0 * _sin(angle);
      final innerX = cx + starSize * 0.4 * _cos(innerAngle);
      final innerY = cy + starSize * 0.4 * _sin(innerAngle);
      if (i == 0) {
        path.moveTo(outerX, outerY);
      } else {
        path.lineTo(outerX, outerY);
      }
      path.lineTo(innerX, innerY);
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  double _cos(double a) => math.cos(a);
  double _sin(double a) => math.sin(a);

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _HomeZonePainter extends CustomPainter {
  final Color color;
  final List<Token> tokens;
  final List<Offset> slots;
  final double slotR;
  final bool canSelect;

  _HomeZonePainter({
    required this.color,
    required this.tokens,
    required this.slots,
    required this.slotR,
    required this.canSelect,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(
      center,
      size.width * 0.28,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.05)
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      center,
      size.width * 0.28,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.08)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    for (int i = 0; i < 4; i++) {
      final slot = slots[i];
      final occupied = tokens.any((t) => t.index == i);

      if (occupied) {
        canvas.drawCircle(
          slot, slotR,
          Paint()..color = Colors.white.withValues(alpha: 0.15),
        );
        PawnPainter.paint(canvas, slot, slotR * 1.8, color);
      } else {
        final dashPaint = Paint()
          ..color = Colors.white.withValues(alpha: 0.15)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1;
        canvas.drawCircle(slot, slotR, dashPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HomeZonePainter old) => true;
}

class _CenterPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);

    final redPath = Path()..moveTo(0, 0)..lineTo(w, 0)..lineTo(w / 2, h / 2)..close();
    canvas.drawPath(redPath, Paint()..color = playerColors[PlayerColor.red]!);

    final greenPath = Path()..moveTo(w, 0)..lineTo(w, h)..lineTo(w / 2, h / 2)..close();
    canvas.drawPath(greenPath, Paint()..color = playerColors[PlayerColor.green]!);

    final bluePath = Path()..moveTo(w, h)..lineTo(0, h)..lineTo(w / 2, h / 2)..close();
    canvas.drawPath(bluePath, Paint()..color = playerColors[PlayerColor.blue]!);

    final yellowPath = Path()..moveTo(0, h)..lineTo(0, 0)..lineTo(w / 2, h / 2)..close();
    canvas.drawPath(yellowPath, Paint()..color = playerColors[PlayerColor.yellow]!);

    canvas.drawCircle(center, w * 0.12, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _SinglePawnPainter extends CustomPainter {
  final Color color;
  _SinglePawnPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    PawnPainter.paint(canvas, center, size.width * 0.85, color);
  }

  @override
  bool shouldRepaint(covariant _SinglePawnPainter old) => old.color != color;
}
