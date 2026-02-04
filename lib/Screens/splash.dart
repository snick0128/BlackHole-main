import 'package:flutter/material.dart';
import 'package:hive/hive.dart';

class SplashScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // Navigate to the next screen after a delay
    Future.delayed(const Duration(seconds: 3), () {
      final userId = Hive.box('settings').get('userId');
      final route = userId != null ? '/home' : '/Auth';
      Navigator.pushReplacementNamed(context, route);
    });

    return Scaffold(
      backgroundColor: const Color(0xFF231F20), // Background color
      body: Center(
        child: Image.asset(
          'assets/splash.gif', // Replace with your GIF path
          width: 300, // Optional: set a width
          height: 300, // Optional: set a height
        ),
      ),
    );
  }
}
