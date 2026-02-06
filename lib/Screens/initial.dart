import 'dart:async';
import 'dart:math';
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
  List<Particle> particles = [];
  final Random _random = Random();

  @override
  void initState() {
    super.initState();
    
    // Initialize particles
    for (int i = 0; i < 20; i++) {
      particles.add(Particle(_random));
    }

    // Setup animations loop for particles
    _controller = AnimationController(
      duration: const Duration(seconds: 10),
      vsync: this,
    )..repeat();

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
        initA2HSListener(onInstalled: () {
          Hive.box('settings').put('a2hs_installed', true);
        });
      } else if (Platform.isAndroid) {
        setOptimalDisplayMode();
      }
      
      // Wait minimum 3 seconds for splash animation
      await Future.delayed(const Duration(seconds: 3));
    } catch (e) {
      debugPrint('Initialization error: $e');
    } finally {
      if (mounted) {
        // ALWAYS navigate to home, skipping Auth as requested
        Navigator.of(context).pushReplacementNamed('/home');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF030105),
      body: Stack(
        children: [
          // 1. Particle System
          AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              return CustomPaint(
                painter: ParticlePainter(particles, _controller.value),
                size: Size.infinite,
              );
            },
          ),

          // 2. Bottom Glow (Radial Gradient)
          Positioned(
            left: 0,
            right: 0,
            bottom: -100,
            height: MediaQuery.of(context).size.height * 0.6,
            child: Container(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.bottomCenter,
                  radius: 0.8,
                  colors: [
                    const Color(0xFF3C1E5A).withOpacity(0.25), // Accent glow
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // 3. Center Content
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Title
                const Text(
                  'SOUL',
                  style: TextStyle(
                    fontSize: 76,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                    letterSpacing: 10, // 0.25em approx
                    height: 1.0,
                    shadows: [
                      Shadow(
                        blurRadius: 20,
                        color: Color.fromARGB(13, 255, 255, 255),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                // Subtitle
                Text(
                  'DEEP EMOTION IN EVERY BEAT',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w300,
                    color: Colors.white.withOpacity(0.35),
                    letterSpacing: 4, // 0.75em approx
                  ),
                ),
              ],
            ),
          ),

          // 4. Loading Line (Bottom)
          Positioned(
            bottom: 80,
            left: 0,
            right: 0,
            child: Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(2),
                 child: Container(
                  width: 100,
                  height: 1,
                  color: Colors.white.withOpacity(0.1),
                  child: Stack(
                    children: [
                      AnimatedBuilder(
                        animation: _controller,
                        builder: (context, child) {
                          // Simulate the loading animation from CSS
                          // animation: loading 3s cubic-bezier(0.65, 0, 0.35, 1) infinite;
                          final t = (_controller.value * 3.33) % 1.0; 
                          final xPos = (t * 200) - 100; // Move from -100 to 100
                          
                          return Transform.translate(
                            offset: Offset(xPos, 0),
                            child: Container(
                              width: 100, 
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.transparent,
                                    const Color(0xFFA06EFF).withOpacity(0.6),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class Particle {
  late double x;
  late double y;
  late double size;
  late double speedY;
  late double opacity;
  final Random random;

  Particle(this.random) {
    reset(startup: true);
  }

  void reset({bool startup = false}) {
    x = random.nextDouble(); // 0.0 to 1.0
    y = startup ? random.nextDouble() : 1.1; // Start randomly or at bottom
    size = random.nextDouble() * 2 + 1; // 1 to 3
    speedY = (random.nextDouble() * 0.002 + 0.0005);
    opacity = random.nextDouble() * 0.5 + 0.1;
  }

  void update() {
    y -= speedY;
    if (y < -0.1) {
      reset();
    }
  }
}

class ParticlePainter extends CustomPainter {
  final List<Particle> particles;
  final double animationValue;

  ParticlePainter(this.particles, this.animationValue);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();

    for (var particle in particles) {
      particle.update();
      
      paint.color = Color(0xFFDCD2FF).withOpacity(particle.opacity);
      canvas.drawCircle(
        Offset(particle.x * size.width, particle.y * size.height),
        particle.size,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
