import 'package:flutter/material.dart';
import '../core/types.dart';
import '../core/game_engine.dart';
import '../core/ai.dart';
import '../widgets/board_widget.dart';
import '../widgets/dice_widget.dart';
import '../widgets/superpower_hud.dart';

class GameScreen extends StatefulWidget {
  final String roomId;
  final VoidCallback onExit;

  const GameScreen({super.key, required this.roomId, required this.onExit});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late GameEngine _engine;
  int _botRollTrigger = 0;
  bool _waitingForBotAnim = false;

  @override
  void initState() {
    super.initState();
    _engine = GameEngine(widget.roomId);
    _engine.addListener(_onStateChange);
    // Auto-start
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _engine.startGame();
    });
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

    // Bot auto-play
    final player = state.players[state.currentTurn]!;
    if (player.isBot) {
      if (state.phase == GamePhase.rolling && !_waitingForBotAnim) {
        _waitingForBotAnim = true;
        // Trigger the dice animation, then roll on completion
        Future.delayed(const Duration(milliseconds: 600), () {
          if (mounted && _engine.state.phase == GamePhase.rolling) {
            setState(() {
              _botRollTrigger++;
            });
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

    setState(() {});
  }

  void _onDiceAnimComplete() {
    _waitingForBotAnim = false;
    _engine.rollDice(_engine.state.currentTurn);
  }

  @override
  Widget build(BuildContext context) {
    final state = _engine.state;
    final current = state.players[state.currentTurn]!;
    final isHumanTurn = !current.isBot;
    final canRoll = state.phase == GamePhase.rolling && isHumanTurn;

    return Scaffold(
      backgroundColor: const Color(0xFF08090C),
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                // App bar
                _buildAppBar(),
                // Avatars
                _buildAvatarRow(state),
                // Board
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
                            if (color == state.currentTurn) {
                              _engine.moveToken(color, idx);
                            }
                          },
                        ),
                      ),
                    ),
                  ),
                ),
                // Turn indicator + dice
                _buildDiceRow(state, current, canRoll),
                // Superpowers
                Container(
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
                    ),
                    color: const Color(0xFF0F1118).withValues(alpha: 0.6),
                  ),
                  child: SuperpowerHUD(
                    coins: current.coins,
                    onActivate: (power) =>
                        _engine.activateSuperpower(state.currentTurn, power),
                    disabled: state.phase != GamePhase.rolling ||
                        current.isBot,
                  ),
                ),
              ],
            ),

            // Game over
            if (state.phase == GamePhase.gameOver && state.winner != null)
              _buildGameOverOverlay(state),
          ],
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
          Text(
            'LUDO ROYALE',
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
          p.name,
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
                "${current.name}'s Turn${current.isBot ? ' (Bot)' : ''}",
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

    return Container(
      color: const Color(0xFF08090C).withValues(alpha: 0.95),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.emoji_events, size: 72, color: hex),
            const SizedBox(height: 20),
            const Text(
              'VICTORY!',
              style: TextStyle(
                fontSize: 42,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${state.players[winner]!.name} wins the game',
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
