import 'dart:math';
import 'package:flutter/foundation.dart';
import 'types.dart';
import 'ludo_rules.dart';

class CaptureEvent {
  final PlayerColor capturedColor;
  final int capturedIndex;
  final int capturedFromAbs;
  CaptureEvent(this.capturedColor, this.capturedIndex, this.capturedFromAbs);
}

class MoveEvent {
  final PlayerColor color;
  final int tokenIndex;
  final String fromStatus;   // home, path, home_column
  final int fromPosition;    // relative position before move
  final String toStatus;
  final int toPosition;      // relative position after move
  final int steps;
  MoveEvent({
    required this.color,
    required this.tokenIndex,
    required this.fromStatus,
    required this.fromPosition,
    required this.toStatus,
    required this.toPosition,
    required this.steps,
  });
}

class GameEngine extends ChangeNotifier {
  late GameState state;
  final Random _rng = Random();
  CaptureEvent? lastCapture;
  MoveEvent? lastMove;

  GameEngine(String roomId) {
    state = GameState(
      id: roomId,
      players: {
        PlayerColor.red: Player(
          color: PlayerColor.red,
          name: playerNames[PlayerColor.red]!,
          isBot: false,
        ),
        PlayerColor.green: Player(
          color: PlayerColor.green,
          name: playerNames[PlayerColor.green]!,
          isBot: true,
        ),
        PlayerColor.yellow: Player(
          color: PlayerColor.yellow,
          name: playerNames[PlayerColor.yellow]!,
          isBot: true,
        ),
        PlayerColor.blue: Player(
          color: PlayerColor.blue,
          name: playerNames[PlayerColor.blue]!,
          isBot: true,
        ),
      },
    );
  }

  Player get currentPlayer => state.players[state.currentTurn]!;
  bool get isHumanTurn => !currentPlayer.isBot;
  bool get canRoll => state.phase == GamePhase.rolling && isHumanTurn;

  void startGame() {
    if (state.phase != GamePhase.waiting) return;
    state.phase = GamePhase.rolling;
    debugPrint('🎮 GAME STARTED — phase: rolling, turn: ${state.currentTurn}');
    notifyListeners();
  }

  /// Smart dice: weighted roll for all players.
  /// - All pieces home → higher chance of 6
  /// - Can capture with a specific roll → that number gets boosted
  int _smartRoll(PlayerColor color) {
    final player = state.players[color]!;

    // Weighted probabilities: start with uniform [1,1,1,1,1,1]
    final weights = <double>[1, 1, 1, 1, 1, 1]; // index 0 = face 1

    // Boost 6 if all tokens are home
    final allHome = player.tokens.every((t) => t.status == 'home');
    if (allHome) {
      weights[5] = 4.0; // face 6 is 4x more likely
    } else {
      // Boost any face value that would let us capture
      for (int face = 1; face <= 6; face++) {
        for (final token in player.tokens) {
          if (!LudoRules.canMove(token, face)) continue;
          final nextPos = LudoRules.getNextPosition(token, face);
          if (nextPos == token.position) continue;

          final fakeToken = token.copyWith(
            position: nextPos,
            status: nextPos > 51 ? 'home_column' : 'path',
          );
          final absPos = LudoRules.getAbsolutePosition(fakeToken);
          if (absPos is! int || LudoRules.isSafe(absPos)) continue;

          // Check if an opponent is on that square
          for (final oc in colorOrder) {
            if (oc == color) continue;
            final hasTarget = state.players[oc]!.tokens.any(
              (ot) => ot.status == 'path' &&
                  LudoRules.getAbsolutePosition(ot) == absPos &&
                  !ot.isShielded,
            );
            if (hasTarget) {
              weights[face - 1] = 3.0; // 3x boost for capture
              break;
            }
          }
        }
      }

      // If some tokens are still home and none on path, slight boost on 6
      final hasTokenOnPath = player.tokens.any((t) => t.status == 'path' || t.status == 'home_column');
      final hasTokenHome = player.tokens.any((t) => t.status == 'home');
      if (hasTokenHome && !hasTokenOnPath) {
        weights[5] = max(weights[5], 3.0);
      }
    }

    // Weighted random selection
    final totalWeight = weights.reduce((a, b) => a + b);
    var roll = _rng.nextDouble() * totalWeight;
    for (int i = 0; i < 6; i++) {
      roll -= weights[i];
      if (roll <= 0) return i + 1;
    }
    return 6;
  }

  void rollDice(PlayerColor color, {int? forcedValue}) {
    if (state.currentTurn != color || state.phase != GamePhase.rolling) return;

    final value = forcedValue ?? _smartRoll(color);
    state.diceValue = value;
    state.phase = GamePhase.moving;
    debugPrint('🎲 ROLLED $value for ${color.name}');
    notifyListeners();

    // Check if any token can move
    final canMoveAny = state.players[color]!.tokens.any((t) => LudoRules.canMove(t, value));
    if (!canMoveAny) {
      debugPrint('⏭️ No moves available, skipping turn');
      Future.delayed(const Duration(milliseconds: 800), nextTurn);
    }
  }

  void moveToken(PlayerColor color, int tokenIndex) {
    if (state.currentTurn != color || state.phase != GamePhase.moving) return;

    final player = state.players[color]!;
    final token = player.tokens[tokenIndex];
    final steps = state.diceValue;

    if (!LudoRules.canMove(token, steps)) return;

    final nextPos = LudoRules.getNextPosition(token, steps);

    lastMove = MoveEvent(
      color: color,
      tokenIndex: tokenIndex,
      fromStatus: token.status,
      fromPosition: token.position,
      toStatus: nextPos == 58
          ? 'finished'
          : nextPos > 51
              ? 'home_column'
              : 'path',
      toPosition: nextPos,
      steps: steps,
    );

    player.tokens[tokenIndex] = token.copyWith(
      position: nextPos,
      status: nextPos == 58
          ? 'finished'
          : nextPos > 51
              ? 'home_column'
              : 'path',
    );

    debugPrint('♟️ ${color.name} token $tokenIndex → pos $nextPos');

    // Capture check
    final movedToken = player.tokens[tokenIndex];
    final absPos = LudoRules.getAbsolutePosition(movedToken);
    bool captured = false;

    if (absPos is int && !LudoRules.isSafe(absPos)) {
      for (final oc in colorOrder) {
        if (oc == color) continue;
        final otherPlayer = state.players[oc]!;
        for (int i = 0; i < otherPlayer.tokens.length; i++) {
          final ot = otherPlayer.tokens[i];
          if (ot.status == 'path' &&
              LudoRules.getAbsolutePosition(ot) == absPos &&
              !ot.isShielded) {
            lastCapture = CaptureEvent(oc, i, absPos);
            otherPlayer.tokens[i] = ot.copyWith(position: -1, status: 'home');
            captured = true;
            debugPrint('💥 CAPTURED ${oc.name} token $i!');
          }
        }
      }
    }

    if (captured) {
      player.coins += 1;
    }

    // Check win
    final isWinner = player.tokens.every((t) => t.status == 'finished');
    if (isWinner) {
      state.phase = GamePhase.gameOver;
      state.winner = color;
      notifyListeners();
      return;
    }

    // Bonus turn on 6 or capture
    if (steps == 6 || captured) {
      state.phase = GamePhase.rolling;
      notifyListeners();
    } else {
      nextTurn();
    }
  }

  void nextTurn() {
    final idx = colorOrder.indexOf(state.currentTurn);
    state.currentTurn = colorOrder[(idx + 1) % colorOrder.length];
    state.phase = GamePhase.rolling;
    state.diceValue = 0;
    notifyListeners();
  }

  void activateSuperpower(PlayerColor color, String powerId) {
    if (state.currentTurn != color || state.phase != GamePhase.rolling) return;
    final player = state.players[color]!;
    final cost = powerId == 'rewind' ? 2 : 1;
    if (player.coins < cost) return;

    int? forcedValue;
    if (powerId == 'force_even') {
      forcedValue = [2, 4, 6][_rng.nextInt(3)];
    } else if (powerId == 'force_odd') {
      forcedValue = [1, 3, 5][_rng.nextInt(3)];
    } else if (powerId == 'force_low') {
      forcedValue = _rng.nextBool() ? 1 : 2;
    } else if (powerId == 'force_high') {
      forcedValue = _rng.nextBool() ? 5 : 6;
    }

    player.coins -= cost;
    notifyListeners();

    if (forcedValue != null) {
      rollDice(color, forcedValue: forcedValue);
    }
  }
}
