import 'types.dart';

class LudoRules {
  static int getNextPosition(Token token, int steps) {
    if (token.status == 'home') {
      return steps == 6 ? 0 : -1;
    }
    if (token.status == 'finished') return finishedPos;

    final cur = token.position;
    final next = cur + steps;

    if (token.status == 'path') {
      if (next > 51) {
        final homeStep = next - 51;
        if (homeStep > 6) return cur; // overshoot
        return 51 + homeStep;
      }
      return next;
    }

    if (token.status == 'home_column') {
      if (next > finishedPos) return cur; // must land exactly
      return next;
    }

    return cur;
  }

  static dynamic getAbsolutePosition(Token token) {
    if (token.status == 'home') return 'home_${token.color.name}_${token.index}';
    if (token.status == 'finished') return 'finished_${token.color.name}';
    if (token.status == 'home_column') return 'hc_${token.color.name}_${token.position - 52}';
    final startOffset = startPositions[token.color]!;
    return (startOffset + token.position) % boardSize;
  }

  static bool canMove(Token token, int steps) {
    if (token.status == 'home') return steps == 6;
    if (token.status == 'finished') return false;
    return getNextPosition(token, steps) != token.position;
  }

  static bool isSafe(int absPos) {
    return safeSquares.contains(absPos);
  }

  /// Absolute board position → (row, col) on 15×15 grid
  static List<int> absToGrid(int absPos) {
    const path = <List<int>>[
      [6,1],[6,2],[6,3],[6,4],[6,5],
      [5,6],[4,6],[3,6],[2,6],[1,6],[0,6],
      [0,7],[0,8],
      [1,8],[2,8],[3,8],[4,8],[5,8],
      [6,9],[6,10],[6,11],[6,12],[6,13],[6,14],
      [7,14],[8,14],
      [8,13],[8,12],[8,11],[8,10],[8,9],
      [9,8],[10,8],[11,8],[12,8],[13,8],[14,8],
      [14,7],[14,6],
      [13,6],[12,6],[11,6],[10,6],[9,6],
      [8,5],[8,4],[8,3],[8,2],[8,1],[8,0],
      [7,0],[6,0],
    ];
    if (absPos < 0 || absPos >= path.length) return [7, 7];
    return path[absPos];
  }

  /// Get grid coords for a token at a given relative position and status
  static List<int> tokenPositionToGrid(PlayerColor color, int position, String status) {
    if (status == 'home') return [7, 7]; // fallback
    if (status == 'finished') return [7, 7]; // center
    if (status == 'home_column') {
      return homeColumnToGrid(color, position - 52);
    }
    // path
    final startOffset = startPositions[color]!;
    final absPos = (startOffset + position) % boardSize;
    return absToGrid(absPos);
  }

  /// Home column grid position
  static List<int> homeColumnToGrid(PlayerColor color, int step) {
    switch (color) {
      case PlayerColor.red:    return [7, 1 + step];
      case PlayerColor.green:  return [1 + step, 7];
      case PlayerColor.yellow: return [7, 13 - step];
      case PlayerColor.blue:   return [13 - step, 7];
    }
  }
}
