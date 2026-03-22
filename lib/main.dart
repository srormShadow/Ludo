import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';
import 'screens/splash_screen.dart';
import 'screens/lobby_screen.dart';
import 'screens/game_screen.dart';
import 'screens/online_game_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF08090C),
    ),
  );

  // Initialize Firebase
  bool firebaseReady = false;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    firebaseReady = true;
  } catch (e) {
    debugPrint('⚠️ Firebase init failed: $e');
    debugPrint('Online multiplayer will be unavailable.');
  }

  runApp(LudoRoyaleApp(firebaseReady: firebaseReady));
}

class LudoRoyaleApp extends StatelessWidget {
  final bool firebaseReady;
  const LudoRoyaleApp({super.key, required this.firebaseReady});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ludo Royale',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF08090C),
        colorScheme: const ColorScheme.dark(
          surface: Color(0xFF08090C),
          primary: Color(0xFFFF2D55),
        ),
      ),
      home: AppShell(firebaseReady: firebaseReady),
    );
  }
}

class AppShell extends StatefulWidget {
  final bool firebaseReady;
  const AppShell({super.key, required this.firebaseReady});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  String _screen = 'splash';
  String? _roomId;
  // Online mode
  bool _isOnline = false;
  bool _isHost = false;
  String? _uid;

  Future<String> _getOrCreateUid() async {
    if (_uid != null) return _uid!;
    try {
      final cred = await FirebaseAuth.instance.signInAnonymously();
      _uid = cred.user!.uid;
    } catch (e) {
      // Fallback to random UID
      _uid = 'local_${Random().nextInt(999999)}';
    }
    return _uid!;
  }

  @override
  Widget build(BuildContext context) {
    if (_screen == 'splash') {
      return SplashScreen(
        onComplete: () => setState(() => _screen = 'lobby'),
      );
    }

    if (_screen == 'game' && _roomId != null) {
      if (_isOnline) {
        return OnlineGameScreen(
          roomCode: _roomId!,
          isHost: _isHost,
          uid: _uid!,
          onExit: () => setState(() {
            _screen = 'lobby';
            _roomId = null;
            _isOnline = false;
          }),
        );
      }
      return GameScreen(
        roomId: _roomId!,
        onExit: () => setState(() {
          _screen = 'lobby';
          _roomId = null;
        }),
      );
    }

    return LobbyScreen(
      onStart: (mode) {
        final id = Random().nextInt(9999).toString().padLeft(4, '0');
        setState(() {
          _roomId = id;
          _screen = 'game';
          _isOnline = false;
        });
      },
      onOnlineStart: (roomCode, isHost) async {
        if (!widget.firebaseReady) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Firebase not configured. Set up firebase_options.dart first.'),
                backgroundColor: Color(0xFFFF2D55),
              ),
            );
          }
          return;
        }

        final uid = await _getOrCreateUid();
        setState(() {
          _roomId = roomCode;
          _isHost = isHost;
          _isOnline = true;
          _screen = 'game';
        });
      },
    );
  }
}
