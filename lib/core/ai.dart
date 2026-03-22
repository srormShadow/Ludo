import 'types.dart';
import 'ludo_rules.dart';

class LudoAI {
  static int selectToken(GameState state, PlayerColor color, int diceValue) {
    final player = state.players[color]!;
    final movable = <({Token t, int i})>[];

    for (int i = 0; i < player.tokens.length; i++) {
      if (LudoRules.canMove(player.tokens[i], diceValue)) {
        movable.add((t: player.tokens[i], i: i));
      }
    }

    if (movable.isEmpty) return -1;

    // 1. Capture opportunity
    for (final m in movable) {
      final nextPos = LudoRules.getNextPosition(m.t, diceValue);
      final fakeToken = m.t.copyWith(
        position: nextPos,
        status: nextPos > 51 ? 'home_column' : 'path',
      );
      final absPos = LudoRules.getAbsolutePosition(fakeToken);
      if (absPos is int && !LudoRules.isSafe(absPos)) {
        for (final oc in PlayerColor.values) {
          if (oc == color) continue;
          final hasTarget = state.players[oc]!.tokens.any(
            (ot) => ot.status == 'path' &&
                LudoRules.getAbsolutePosition(ot) == absPos &&
                !ot.isShielded,
          );
          if (hasTarget) return m.i;
        }
      }
    }

    // 2. Move from home on 6
    if (diceValue == 6) {
      final home = movable.where((m) => m.t.status == 'home').firstOrNull;
      if (home != null) return home.i;
    }

    // 3. Advance furthest token
    movable.sort((a, b) => b.t.position.compareTo(a.t.position));
    return movable.first.i;
  }
}
