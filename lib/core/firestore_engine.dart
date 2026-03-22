import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'types.dart';
import 'ludo_rules.dart';
import 'game_engine.dart';

/// Multiplayer game engine backed by Firestore.
/// One player is the host (red), others join and claim seats.
class FirestoreEngine extends ChangeNotifier {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final Random _rng = Random();

  late GameState state;
  final String roomCode;
  final String myUid;

  PlayerColor? mySeat;
  CaptureEvent? lastCapture;
  MoveEvent? lastMove;

  bool _disposed = false;

  FirestoreEngine({required this.roomCode, required this.myUid}) {
    state = GameState(
      id: roomCode,
      players: {
        for (final c in colorOrder)
          c: Player(color: c, name: playerNames[c]!, isBot: true),
      },
    );
  }

  DocumentReference get _roomRef => _db.collection('rooms').doc(roomCode);

  // ─── Room creation ───

  /// Host creates a new room. Returns the room code.
  Future<void> createRoom() async {
    mySeat = PlayerColor.red;

    final data = _buildRoomData(
      hostUid: myUid,
      players: {
        for (final c in colorOrder)
          c.name: _playerToMap(
            Player(color: c, name: playerNames[c]!, isBot: c != PlayerColor.red),
            uid: c == PlayerColor.red ? myUid : null,
          ),
      },
      phase: 'waiting',
      currentTurn: 'red',
      diceValue: 0,
    );

    await _roomRef.set(data);
    debugPrint('🏠 Room $roomCode created by $myUid');
    _listen();
  }

  /// Guest joins an existing room, claiming the next open seat.
  Future<bool> joinRoom() async {
    final snap = await _roomRef.get();
    if (!snap.exists) return false;

    final data = snap.data() as Map<String, dynamic>;
    final players = Map<String, dynamic>.from(data['players'] as Map);

    // Find first bot seat to claim
    for (final c in colorOrder) {
      final pData = Map<String, dynamic>.from(players[c.name] as Map);
      if (pData['isBot'] == true && pData['uid'] == null) {
        mySeat = c;
        pData['isBot'] = false;
        pData['uid'] = myUid;
        pData['name'] = 'Player ${colorOrder.indexOf(c) + 1}';
        players[c.name] = pData;

        await _roomRef.update({'players': players});
        debugPrint('🎮 Joined room $roomCode as ${c.name}');
        _listen();
        return true;
      }
    }

    return false; // No open seats
  }

  // ─── Realtime sync ───

  void _listen() {
    _roomRef.snapshots().listen((snap) {
      if (_disposed || !snap.exists) return;
      final data = snap.data() as Map<String, dynamic>;
      _applySnapshot(data);
      notifyListeners();
    });
  }

  void _applySnapshot(Map<String, dynamic> data) {
    // Phase
    state.phase = _parsePhase(data['phase'] as String? ?? 'waiting');
    state.currentTurn = _parseColor(data['currentTurn'] as String? ?? 'red');
    state.diceValue = (data['diceValue'] as num?)?.toInt() ?? 0;
    final winnerStr = data['winner'] as String?;
    state.winner = winnerStr != null ? _parseColor(winnerStr) : null;

    // Players
    final playersData = Map<String, dynamic>.from(data['players'] as Map);
    for (final c in colorOrder) {
      final pData = Map<String, dynamic>.from(playersData[c.name] as Map);
      final player = state.players[c]!;
      player.coins = (pData['coins'] as num?)?.toInt() ?? 5;

      final isBot = pData['isBot'] as bool? ?? true;
      // We can't change final fields, so rebuild player if needed
      state.players[c] = Player(
        color: c,
        name: pData['name'] as String? ?? playerNames[c]!,
        isBot: isBot,
        coins: player.coins,
        tokens: _parseTokens(c, pData['tokens'] as List<dynamic>? ?? []),
      );
    }

    // Check for last capture/move events
    final capData = data['lastCapture'] as Map<String, dynamic>?;
    if (capData != null) {
      final newCap = CaptureEvent(
        _parseColor(capData['color'] as String),
        (capData['index'] as num).toInt(),
        (capData['absPos'] as num).toInt(),
      );
      if (lastCapture == null ||
          lastCapture!.capturedColor != newCap.capturedColor ||
          lastCapture!.capturedIndex != newCap.capturedIndex ||
          lastCapture!.capturedFromAbs != newCap.capturedFromAbs) {
        lastCapture = newCap;
      }
    }

    final mvData = data['lastMove'] as Map<String, dynamic>?;
    if (mvData != null) {
      final newMv = MoveEvent(
        color: _parseColor(mvData['color'] as String),
        tokenIndex: (mvData['tokenIndex'] as num).toInt(),
        fromStatus: mvData['fromStatus'] as String,
        fromPosition: (mvData['fromPosition'] as num).toInt(),
        toStatus: mvData['toStatus'] as String,
        toPosition: (mvData['toPosition'] as num).toInt(),
        steps: (mvData['steps'] as num).toInt(),
      );
      if (lastMove == null ||
          lastMove!.color != newMv.color ||
          lastMove!.tokenIndex != newMv.tokenIndex ||
          lastMove!.toPosition != newMv.toPosition) {
        lastMove = newMv;
      }
    }
  }

  List<Token> _parseTokens(PlayerColor color, List<dynamic> tokensData) {
    if (tokensData.isEmpty) {
      return List.generate(4, (i) => Token(id: '${color.name}_$i', color: color, index: i));
    }
    return List.generate(tokensData.length, (i) {
      final t = Map<String, dynamic>.from(tokensData[i] as Map);
      return Token(
        id: '${color.name}_$i',
        color: color,
        index: i,
        position: (t['position'] as num?)?.toInt() ?? -1,
        status: t['status'] as String? ?? 'home',
        isShielded: t['isShielded'] as bool? ?? false,
        shieldTurns: (t['shieldTurns'] as num?)?.toInt() ?? 0,
      );
    });
  }

  // ─── Game actions (write to Firestore) ───

  Future<void> startGame() async {
    await _roomRef.update({'phase': 'rolling'});
    debugPrint('🎮 ONLINE GAME STARTED');
  }

  Future<void> rollDice(PlayerColor color, {int? forcedValue}) async {
    if (state.currentTurn != color || state.phase != GamePhase.rolling) return;
    if (color != mySeat) return; // Only control your own seat

    final value = forcedValue ?? (_rng.nextInt(6) + 1);
    state.diceValue = value;

    debugPrint('🎲 ONLINE ROLLED $value for ${color.name}');

    // Check if any token can move
    final canMoveAny = state.players[color]!.tokens.any((t) => LudoRules.canMove(t, value));

    await _roomRef.update({
      'diceValue': value,
      'phase': 'moving',
    });

    if (!canMoveAny) {
      debugPrint('⏭️ No moves available online, skipping turn');
      Future.delayed(const Duration(milliseconds: 800), () => nextTurn());
    }
  }

  Future<void> moveToken(PlayerColor color, int tokenIndex) async {
    if (state.currentTurn != color || state.phase != GamePhase.moving) return;
    if (color != mySeat) return;

    final player = state.players[color]!;
    final token = player.tokens[tokenIndex];
    final steps = state.diceValue;

    if (!LudoRules.canMove(token, steps)) return;

    final nextPos = LudoRules.getNextPosition(token, steps);

    final moveEvent = {
      'color': color.name,
      'tokenIndex': tokenIndex,
      'fromStatus': token.status,
      'fromPosition': token.position,
      'toStatus': nextPos == 58 ? 'finished' : nextPos > 51 ? 'home_column' : 'path',
      'toPosition': nextPos,
      'steps': steps,
    };

    // Apply move locally
    player.tokens[tokenIndex] = token.copyWith(
      position: nextPos,
      status: nextPos == 58 ? 'finished' : nextPos > 51 ? 'home_column' : 'path',
    );

    debugPrint('♟️ ONLINE ${color.name} token $tokenIndex → pos $nextPos');

    // Capture check
    final movedToken = player.tokens[tokenIndex];
    final absPos = LudoRules.getAbsolutePosition(movedToken);
    bool captured = false;
    Map<String, dynamic>? captureEvent;

    if (absPos is int && !LudoRules.isSafe(absPos)) {
      for (final oc in colorOrder) {
        if (oc == color) continue;
        final otherPlayer = state.players[oc]!;
        for (int i = 0; i < otherPlayer.tokens.length; i++) {
          final ot = otherPlayer.tokens[i];
          if (ot.status == 'path' &&
              LudoRules.getAbsolutePosition(ot) == absPos &&
              !ot.isShielded) {
            captureEvent = {'color': oc.name, 'index': i, 'absPos': absPos};
            otherPlayer.tokens[i] = ot.copyWith(position: -1, status: 'home');
            captured = true;
            debugPrint('💥 ONLINE CAPTURED ${oc.name} token $i!');
          }
        }
      }
    }

    if (captured) player.coins += 1;

    // Check win
    final isWinner = player.tokens.every((t) => t.status == 'finished');

    // Build update
    final update = <String, dynamic>{
      'players': _allPlayersToMap(),
      'lastMove': moveEvent,
    };

    if (captureEvent != null) {
      update['lastCapture'] = captureEvent;
    }

    if (isWinner) {
      update['phase'] = 'gameOver';
      update['winner'] = color.name;
    } else if (steps == 6 || captured) {
      update['phase'] = 'rolling';
    } else {
      // Next turn
      final idx = colorOrder.indexOf(color);
      update['currentTurn'] = colorOrder[(idx + 1) % colorOrder.length].name;
      update['phase'] = 'rolling';
      update['diceValue'] = 0;
    }

    await _roomRef.update(update);
  }

  Future<void> nextTurn() async {
    final idx = colorOrder.indexOf(state.currentTurn);
    await _roomRef.update({
      'currentTurn': colorOrder[(idx + 1) % colorOrder.length].name,
      'phase': 'rolling',
      'diceValue': 0,
    });
  }

  Future<void> activateSuperpower(PlayerColor color, String powerId) async {
    if (state.currentTurn != color || state.phase != GamePhase.rolling) return;
    if (color != mySeat) return;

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
    await _roomRef.update({
      'players': _allPlayersToMap(),
    });

    if (forcedValue != null) {
      rollDice(color, forcedValue: forcedValue);
    }
  }

  // ─── Serialization helpers ───

  Map<String, dynamic> _buildRoomData({
    required String hostUid,
    required Map<String, Map<String, dynamic>> players,
    required String phase,
    required String currentTurn,
    required int diceValue,
  }) {
    return {
      'hostUid': hostUid,
      'players': players,
      'phase': phase,
      'currentTurn': currentTurn,
      'diceValue': diceValue,
      'winner': null,
      'lastCapture': null,
      'lastMove': null,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  Map<String, dynamic> _playerToMap(Player p, {String? uid}) {
    return {
      'name': p.name,
      'isBot': p.isBot,
      'coins': p.coins,
      'uid': uid,
      'tokens': p.tokens.map((t) => _tokenToMap(t)).toList(),
    };
  }

  Map<String, dynamic> _tokenToMap(Token t) {
    return {
      'position': t.position,
      'status': t.status,
      'isShielded': t.isShielded,
      'shieldTurns': t.shieldTurns,
    };
  }

  Map<String, dynamic> _allPlayersToMap() {
    return {
      for (final c in colorOrder)
        c.name: _playerToMap(state.players[c]!,
            uid: state.players[c]!.isBot ? null : myUid),
    };
  }

  GamePhase _parsePhase(String s) {
    switch (s) {
      case 'rolling': return GamePhase.rolling;
      case 'moving': return GamePhase.moving;
      case 'turnEnd': return GamePhase.turnEnd;
      case 'gameOver': return GamePhase.gameOver;
      default: return GamePhase.waiting;
    }
  }

  PlayerColor _parseColor(String s) {
    switch (s) {
      case 'green': return PlayerColor.green;
      case 'yellow': return PlayerColor.yellow;
      case 'blue': return PlayerColor.blue;
      default: return PlayerColor.red;
    }
  }

  bool get isMyTurn => state.currentTurn == mySeat;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
