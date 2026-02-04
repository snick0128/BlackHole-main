import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:soul/Helpers/config.dart';
import 'package:soul/main.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:soul/Screens/Player/audioplayer.dart';
import 'package:soul/Helpers/a2hs_helper.dart';

// Platform-specific imports - use stub for web
import 'dart:io' if (dart.library.html) 'package:soul/Helpers/platform_stub.dart';

class InitialScreen extends StatefulWidget {
  const InitialScreen({super.key});

  @override
  _InitialScreenState createState() => _InitialScreenState();
}

class _InitialScreenState extends State<InitialScreen> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    
    // Setup animations
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeIn),
    );
    
    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );
    
    _controller.forward();
    _initialize();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _initialize() async {
    try {
      // Open Hive boxes before starting service
      if (!Hive.isBoxOpen('downloads')) await openHiveBox('downloads');
      if (!Hive.isBoxOpen('Favorite Songs')) await openHiveBox('Favorite Songs');
      if (!Hive.isBoxOpen('cache')) await openHiveBox('cache', limit: true);
      if (!GetIt.I.isRegistered<AudioPlayerHandler>()) await startService();

      if (kIsWeb) {
        initA2HSListener();
      } else if (Platform.isAndroid) {
        setOptimalDisplayMode();
      }
      
      // Wait minimum 2 seconds for splash animation
      await Future.delayed(const Duration(seconds: 2));
    } catch (e) {
      debugPrint('Initialization error: $e');
    } finally {
      if (mounted) {
        // Use pushReplacementNamed to prevent back button
        Navigator.of(context).pushReplacementNamed('/home');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F161E),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF0F161E),
              const Color(0xFF1A2332),
              const Color(0xFF0F161E),
            ],
          ),
        ),
        child: Center(
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: ScaleTransition(
              scale: _scaleAnimation,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Logo with glow effect
                  Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF2EF2C7).withOpacity(0.3),
                          blurRadius: 40,
                          spreadRadius: 10,
                        ),
                      ],
                    ),
                    child: Image.asset(
                      'assets/logoImg.png',
                      width: 140,
                      height: 140,
                    ),
                  ),
                  const SizedBox(height: 40),
                  // App name
                  const Text(
                    'Soul',
                    style: TextStyle(
                      fontSize: 42,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Tagline
                  Text(
                    'Your Music, Your Control',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.white.withOpacity(0.6),
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 50),
                  // Loading indicator
                  SizedBox(
                    width: 40,
                    height: 40,
                    child: CircularProgressIndicator(
                      valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF2EF2C7)),
                      strokeWidth: 3,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
