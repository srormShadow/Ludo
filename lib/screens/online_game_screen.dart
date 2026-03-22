import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/types.dart';
import '../core/firestore_engine.dart';
import '../core/ai.dart';
import '../widgets/board_widget.dart';
import '../widgets/dice_widget.dart';
import '../widgets/superpower_hud.dart';

class OnlineGameScreen extends StatefulWidget {
  final String roomCode;
  final bool isHost;
  final String uid;
  final VoidCallback onExit;

  const OnlineGameScreen({
    super.key,
    required this.roomCode,
    required this.isHost,
    required this.uid,
    required this.onExit,
  });

  @override
  State<OnlineGameScreen> createState() => _OnlineGameScreenState();
}

class _OnlineGameScreenState extends State<OnlineGameScreen> {
  late FirestoreEngine _engine;
  bool _loading = true;
  String? _error;
  int _botRollTrigger = 0;
  bool _waitingForBotAnim = false;

  @override
  void initState() {
    super.initState();
    _engine = FirestoreEngine(roomCode: widget.roomCode, myUid: widget.uid);
    _engine.addListener(_onStateChange);
    _initRoom();
  }

  Future<void> _initRoom() async {
    try {
      if (widget.isHost) {
        await _engine.createRoom();
      } else {
        final ok = await _engine.joinRoom();
        if (!ok) {
          setState(() => _error = 'Room not found or full');
          return;
        }
      }
      setState(() => _loading = false);
    } catch (e) {
      setState(() => _error = e.toString());
    }
  }

  @override
  void dispose() {
    _engine.removeListener(_onStateChange);
    _engine.dispose();
    super.dispose();
  }

  void _onStateChange() {
    if (!mounted) return;

    final state = _engine.state;

    // Bot auto-play: only the host runs bots
    if (widget.isHost) {
      final player = state.players[state.currentTurn]!;
      if (player.isBot) {
        if (state.phase == GamePhase.rolling && !_waitingForBotAnim) {
          _waitingForBotAnim = true;
          Future.delayed(const Duration(milliseconds: 600), () {
            if (mounted && _engine.state.phase == GamePhase.rolling) {
              setState(() => _botRollTrigger++);
            }
          });
        } else if (state.phase == GamePhase.moving) {
          Future.delayed(const Duration(milliseconds: 800), () {
            if (mounted && _engine.state.phase == GamePhase.moving) {
              final idx = LudoAI.selectToken(
                _engine.state, state.currentTurn, _engine.state.diceValue,
              );
              if (idx != -1) _engine.moveToken(state.currentTurn, idx);
            }
          });
        }
      }
    }

    setState(() {});
  }

  void _onDiceAnimComplete() {
    _waitingForBotAnim = false;
    final current = _engine.state.currentTurn;
    final player = _engine.state.players[current]!;

    if (player.isBot && widget.isHost) {
      // Host rolls for bots
      _engine.rollDice(current);
    } else if (current == _engine.mySeat) {
      _engine.rollDice(current);
    }
  }

  void _startGame() {
    _engine.startGame();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) return _buildError();
    if (_loading) return _buildLoading();

    final state = _engine.state;

    // Waiting room
    if (state.phase == GamePhase.waiting) {
      return _buildWaitingRoom(state);
    }

    // Game in progress
    final current = state.players[state.currentTurn]!;
    final isMyTurn = state.currentTurn == _engine.mySeat;
    final canRoll = state.phase == GamePhase.rolling && isMyTurn;

    return Scaffold(
      backgroundColor: const Color(0xFF08090C),
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                _buildAppBar(),
                _buildAvatarRow(state),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: SizedBox(
                        width: MediaQuery.of(context).size.width,
                        height: MediaQuery.of(context).size.width,
                        child: BoardWidget(
                          gameState: state,
                          lastCapture: _engine.lastCapture,
                          lastMove: _engine.lastMove,
                          onTokenTap: (color, idx) {
                            if (color == state.currentTurn && color == _engine.mySeat) {
                              _engine.moveToken(color, idx);
                            }
                          },
                        ),
                      ),
                    ),
                  ),
                ),
                _buildDiceRow(state, current, canRoll),
                Container(
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
                    ),
                    color: const Color(0xFF0F1118).withValues(alpha: 0.6),
                  ),
                  child: SuperpowerHUD(
                    coins: isMyTurn ? current.coins : 0,
                    onActivate: (power) {
                      if (_engine.mySeat != null) {
                        _engine.activateSuperpower(_engine.mySeat!, power);
                      }
                    },
                    disabled: state.phase != GamePhase.rolling || !isMyTurn,
                  ),
                ),
              ],
            ),
            if (state.phase == GamePhase.gameOver && state.winner != null)
              _buildGameOverOverlay(state),
          ],
        ),
      ),
    );
  }

  Widget _buildLoading() {
    return Scaffold(
      backgroundColor: const Color(0xFF08090C),
      body: const Center(
        child: CircularProgressIndicator(color: Color(0xFF0A84FF)),
      ),
    );
  }

  Widget _buildError() {
    return Scaffold(
      backgroundColor: const Color(0xFF08090C),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Color(0xFFFF2D55)),
            const SizedBox(height: 16),
            Text(
              _error!,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 14),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: widget.onExit,
              style: ElevatedButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.1)),
              child: const Text('Back to Lobby', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWaitingRoom(GameState state) {
    final humanCount = state.players.values.where((p) => !p.isBot).length;

    return Scaffold(
      backgroundColor: const Color(0xFF08090C),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              // Header
              Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: widget.onExit,
                      child: Icon(Icons.arrow_back, color: Colors.white.withValues(alpha: 0.5), size: 22),
                    ),
                    const Spacer(),
                    Text(
                      'WAITING ROOM',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.5,
                        color: Colors.white.withValues(alpha: 0.5),
                      ),
                    ),
                    const Spacer(),
                    const SizedBox(width: 22),
                  ],
                ),
              ),
              const Spacer(),

              // Room code display
              Text(
                'ROOM CODE',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2,
                  color: Colors.white.withValues(alpha: 0.4),
                ),
              ),
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: widget.roomCode));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Room code copied!'),
                      duration: Duration(seconds: 1),
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A84FF).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFF0A84FF).withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.roomCode,
                        style: const TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: 12,
                          fontFamily: 'monospace',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Icon(Icons.copy, size: 20, color: Colors.white.withValues(alpha: 0.4)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Tap to copy • Share with friends',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.white.withValues(alpha: 0.3),
                ),
              ),
              const SizedBox(height: 32),

              // Player list
              ...colorOrder.map((c) {
                final p = state.players[c]!;
                final hex = playerColors[c]!;
                final isMe = c == _engine.mySeat;

                return Container(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: hex.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isMe ? hex.withValues(alpha: 0.4) : Colors.transparent,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: hex,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        p.name,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      if (isMe) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: hex.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'YOU',
                            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Colors.white),
                          ),
                        ),
                      ],
                      const Spacer(),
                      if (p.isBot)
                        Row(
                          children: [
                            Icon(Icons.smart_toy, size: 14, color: Colors.white.withValues(alpha: 0.3)),
                            const SizedBox(width: 4),
                            Text(
                              'Bot',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.white.withValues(alpha: 0.3),
                              ),
                            ),
                          ],
                        )
                      else
                        Row(
                          children: [
                            const Icon(Icons.person, size: 14, color: Color(0xFF30D158)),
                            const SizedBox(width: 4),
                            Text(
                              'Player',
                              style: TextStyle(
                                fontSize: 12,
                                color: const Color(0xFF30D158).withValues(alpha: 0.8),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                );
              }),

              const SizedBox(height: 8),
              Text(
                '$humanCount/4 players joined • Bots fill empty seats',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.white.withValues(alpha: 0.3),
                ),
              ),

              const Spacer(),

              // Start button (host only)
              if (widget.isHost)
                GestureDetector(
                  onTap: _startGame,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF0A84FF), Color(0xFF0060DF)],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0A84FF).withValues(alpha: 0.3),
                          blurRadius: 20,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Text(
                      'START GAME',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                )
              else
                Text(
                  'Waiting for host to start...',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.white.withValues(alpha: 0.4),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAppBar() {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1118).withValues(alpha: 0.8),
        border: Border(
          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
        ),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: widget.onExit,
            child: Icon(Icons.arrow_back, color: Colors.white.withValues(alpha: 0.5), size: 22),
          ),
          const Spacer(),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'LUDO ROYALE',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                  color: Colors.white.withValues(alpha: 0.5),
                ),
              ),
              Text(
                'Room: ${widget.roomCode}',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF0A84FF).withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
          const Spacer(),
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFF30D158),
            ),
          ),
          const SizedBox(width: 4),
          Text(
            'LIVE',
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF30D158).withValues(alpha: 0.8),
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatarRow(GameState state) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: colorOrder.map((c) => _buildAvatar(state, c)).toList(),
      ),
    );
  }

  Widget _buildAvatar(GameState state, PlayerColor color) {
    final p = state.players[color]!;
    final active = state.currentTurn == color;
    final hex = playerColors[color]!;
    final icon = playerIcons[color]!;
    final isMe = color == _engine.mySeat;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: active ? 44 : 38,
          height: active ? 44 : 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: hex.withValues(alpha: active ? 0.25 : 0.1),
            border: Border.all(
              color: active ? hex : Colors.transparent,
              width: 2,
            ),
            boxShadow: active
                ? [BoxShadow(color: hex.withValues(alpha: 0.4), blurRadius: 12)]
                : [],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(icon, size: 18, color: Colors.white),
              if (p.isBot)
                Positioned(
                  bottom: -1,
                  right: -1,
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      color: hex,
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFF08090C), width: 1.5),
                    ),
                    child: const Icon(Icons.bolt, size: 9, color: Color(0xFF08090C)),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 3),
        Text(
          isMe ? 'You' : p.name,
          style: TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : Colors.white.withValues(alpha: 0.3),
            letterSpacing: 0.5,
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.bolt, size: 9, color: const Color(0xFFFFD60A).withValues(alpha: 0.7)),
            Text(
              '${p.coins}',
              style: TextStyle(
                fontSize: 9,
                fontFamily: 'monospace',
                fontWeight: FontWeight.w700,
                color: const Color(0xFFFFD60A).withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDiceRow(GameState state, Player current, bool canRoll) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: playerColors[state.currentTurn],
                ),
              ),
              const SizedBox(width: 6),
              Text(
                state.currentTurn == _engine.mySeat
                    ? "Your Turn"
                    : "${current.name}'s Turn${current.isBot ? ' (Bot)' : ''}",
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                  color: Colors.white.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          DiceWidget(
            faceValue: state.diceValue > 0 ? state.diceValue : 1,
            enabled: canRoll,
            onRolled: _onDiceAnimComplete,
            borderColor: playerColors[state.currentTurn]!,
            rollTrigger: _botRollTrigger,
          ),
        ],
      ),
    );
  }

  Widget _buildGameOverOverlay(GameState state) {
    final winner = state.winner!;
    final hex = playerColors[winner]!;
    final isMyWin = winner == _engine.mySeat;

    return Container(
      color: const Color(0xFF08090C).withValues(alpha: 0.95),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isMyWin ? Icons.emoji_events : Icons.sentiment_dissatisfied,
              size: 72,
              color: hex,
            ),
            const SizedBox(height: 20),
            Text(
              isMyWin ? 'VICTORY!' : 'DEFEAT',
              style: const TextStyle(
                fontSize: 42,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isMyWin
                  ? 'You won the game!'
                  : '${state.players[winner]!.name} wins the game',
              style: TextStyle(
                fontSize: 16,
                color: Colors.white.withValues(alpha: 0.4),
              ),
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: widget.onExit,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF08090C),
                padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: const Text(
                'BACK TO LOBBY',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
