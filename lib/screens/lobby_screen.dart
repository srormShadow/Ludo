import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class LobbyScreen extends StatefulWidget {
  final void Function(String mode) onStart;
  final void Function(String roomCode, bool isHost) onOnlineStart;

  const LobbyScreen({
    super.key,
    required this.onStart,
    required this.onOnlineStart,
  });

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  final _codeController = TextEditingController();
  bool _showOnlineMenu = false;
  bool _showJoinField = false;
  bool _joining = false;
  String? _error;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  void _createRoom() {
    // Generate a 4-digit room code
    final code = (1000 + DateTime.now().millisecondsSinceEpoch % 9000).toString();
    widget.onOnlineStart(code, true);
  }

  void _joinRoom() {
    final code = _codeController.text.trim();
    if (code.length < 4) {
      setState(() => _error = 'Enter a valid room code');
      return;
    }
    setState(() {
      _joining = true;
      _error = null;
    });
    widget.onOnlineStart(code, false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF08090C),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Logo
                const Icon(Icons.workspace_premium, size: 40, color: Color(0xFFFFD60A)),
                const SizedBox(height: 16),
                ShaderMask(
                  shaderCallback: (bounds) => const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.white, Color(0x66FFFFFF)],
                  ).createShader(bounds),
                  child: const Text(
                    'LUDO\nROYALE',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 48,
                      fontWeight: FontWeight.w900,
                      height: 0.95,
                      color: Colors.white,
                      letterSpacing: -1,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.bolt, size: 14, color: const Color(0xFFFFD60A).withValues(alpha: 0.6)),
                    const SizedBox(width: 4),
                    Text(
                      'SUPERPOWER EDITION',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 3,
                        color: const Color(0xFFFFD60A).withValues(alpha: 0.6),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.bolt, size: 14, color: const Color(0xFFFFD60A).withValues(alpha: 0.6)),
                  ],
                ),
                const SizedBox(height: 48),

                // Practice vs Bots
                _buildCard(
                  icon: Icons.smart_toy,
                  iconColor: const Color(0xFFFF2D55),
                  title: 'Practice vs Bots',
                  subtitle: 'Play instantly against AI opponents',
                  onTap: () => widget.onStart('local'),
                ),
                const SizedBox(height: 12),

                // Play Online
                _buildCard(
                  icon: Icons.people,
                  iconColor: const Color(0xFF0A84FF),
                  title: 'Play Online',
                  subtitle: 'Create or join a multiplayer room',
                  onTap: () => setState(() {
                    _showOnlineMenu = !_showOnlineMenu;
                    _showJoinField = false;
                    _error = null;
                  }),
                ),

                // Online sub-menu
                if (_showOnlineMenu) ...[
                  const SizedBox(height: 12),
                  _buildOnlineMenu(),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOnlineMenu() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0A84FF).withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF0A84FF).withValues(alpha: 0.15)),
      ),
      child: Column(
        children: [
          // Create Room
          GestureDetector(
            onTap: _createRoom,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: const Color(0xFF0A84FF).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add_circle_outline, color: Color(0xFF0A84FF), size: 20),
                  SizedBox(width: 8),
                  Text(
                    'Create Room',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0A84FF),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Join Room
          if (!_showJoinField)
            GestureDetector(
              onTap: () => setState(() => _showJoinField = true),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.login, color: Colors.white.withValues(alpha: 0.6), size: 20),
                    const SizedBox(width: 8),
                    Text(
                      'Join Room',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.white.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          if (_showJoinField) ...[
            Row(
              children: [
                Expanded(
                  child: Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: TextField(
                      controller: _codeController,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: 8,
                      ),
                      decoration: InputDecoration(
                        counterText: '',
                        border: InputBorder.none,
                        hintText: '_ _ _ _',
                        hintStyle: TextStyle(
                          fontSize: 20,
                          color: Colors.white.withValues(alpha: 0.15),
                          letterSpacing: 8,
                        ),
                      ),
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: _joining ? null : _joinRoom,
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFF30D158),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: _joining
                        ? const Padding(
                            padding: EdgeInsets.all(14),
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.arrow_forward, color: Colors.white),
                  ),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: const TextStyle(fontSize: 12, color: Color(0xFFFF2D55)),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback? onTap,
    bool dimmed = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: dimmed ? 0.4 : 1.0,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: iconColor, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.3),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios,
                size: 14,
                color: Colors.white.withValues(alpha: 0.15),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
