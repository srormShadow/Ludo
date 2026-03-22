import 'package:flutter/material.dart';

enum PlayerColor { red, green, blue, yellow }

const List<PlayerColor> colorOrder = [
  PlayerColor.red,
  PlayerColor.green,
  PlayerColor.yellow,
  PlayerColor.blue,
];

const Map<PlayerColor, Color> playerColors = {
  PlayerColor.red: Color(0xFFFF2D55),
  PlayerColor.green: Color(0xFF30D158),
  PlayerColor.blue: Color(0xFF0A84FF),
  PlayerColor.yellow: Color(0xFFFFD60A),
};

const Map<PlayerColor, String> playerNames = {
  PlayerColor.red: 'Crimson',
  PlayerColor.green: 'Jade',
  PlayerColor.blue: 'Cobalt',
  PlayerColor.yellow: 'Amber',
};

const Map<PlayerColor, int> startPositions = {
  PlayerColor.red: 0,
  PlayerColor.green: 13,
  PlayerColor.yellow: 26,
  PlayerColor.blue: 39,
};

const List<int> safeSquares = [0, 8, 13, 21, 26, 34, 39, 47];
const int boardSize = 52;
const int finishedPos = 58;

const Map<PlayerColor, IconData> playerIcons = {
  PlayerColor.red: Icons.shield,
  PlayerColor.green: Icons.auto_fix_high,
  PlayerColor.blue: Icons.visibility_off,
  PlayerColor.yellow: Icons.explore,
};

class Token {
  final String id;
  final PlayerColor color;
  final int index;
  int position;       // -1 home, 0-51 path, 52-57 home column, 58 finished
  String status;      // home, path, home_column, finished
  bool isShielded;
  int shieldTurns;

  Token({
    required this.id,
    required this.color,
    required this.index,
    this.position = -1,
    this.status = 'home',
    this.isShielded = false,
    this.shieldTurns = 0,
  });

  Token copyWith({
    int? position,
    String? status,
    bool? isShielded,
    int? shieldTurns,
  }) {
    return Token(
      id: id,
      color: color,
      index: index,
      position: position ?? this.position,
      status: status ?? this.status,
      isShielded: isShielded ?? this.isShielded,
      shieldTurns: shieldTurns ?? this.shieldTurns,
    );
  }
}

class Player {
  final PlayerColor color;
  final String name;
  final bool isBot;
  int coins;
  List<Token> tokens;

  Player({
    required this.color,
    required this.name,
    required this.isBot,
    this.coins = 5,
    List<Token>? tokens,
  }) : tokens = tokens ??
            List.generate(
              4,
              (i) => Token(
                id: '${color.name}_$i',
                color: color,
                index: i,
              ),
            );
}

enum GamePhase { waiting, rolling, moving, turnEnd, gameOver }

class GameState {
  final String id;
  GamePhase phase;
  Map<PlayerColor, Player> players;
  PlayerColor currentTurn;
  int diceValue;
  PlayerColor? winner;

  GameState({
    required this.id,
    this.phase = GamePhase.waiting,
    required this.players,
    this.currentTurn = PlayerColor.red,
    this.diceValue = 0,
    this.winner,
  });
}
