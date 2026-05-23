import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';// 🚀 MAKE SURE THIS PATH IS CORRECT
import 'auth/signup_screen.dart';
import '../root_navigation.dart';

class BootloaderScreen extends StatefulWidget {
  const BootloaderScreen({super.key});

  @override
  State<BootloaderScreen> createState() => _BootloaderScreenState();
}

// 🚀 Added SingleTickerProviderStateMixin to handle the animation
class _BootloaderScreenState extends State<BootloaderScreen> with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();

    // 🚀 1. SETUP THE HEARTBEAT ANIMATION
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700), // Speed of the heartbeat
    )..repeat(reverse: true); // Loops back and forth smoothly

    // 🚀 2. DEFINE HOW MUCH IT ZOOMS IN AND OUT (1.0 = normal size, 1.15 = 15% bigger)
    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.15).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOut),
    );

    // 3. Start the auth check process
    _initializeSafetiDing();
  }

  Future<void> _initializeSafetiDing() async {
    // Give the user 2 seconds to admire your logo animation!
    await Future.delayed(const Duration(seconds: 2));

    if (!mounted) return;

    // 🚀 THE AUTO-LOGIN CHECK
    final session = Supabase.instance.client.auth.currentSession;

    if (session != null) {
      // Session exists! Route straight to Home.
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const RootNavigation()),
      );
    } else {
      // No session. Route to Signup/Login.
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const SignupScreen()),
      );
    }
  }

  @override
  void dispose() {
    // 🚀 ALWAYS dispose animations to prevent memory leaks!
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 🚀 WRAP YOUR IMAGE IN A SCALETRANSITION
            ScaleTransition(
              scale: _scaleAnimation,
              child: Image.asset(
                'assets/logo-trans.png',
                width: 150,
                height: 150,
                errorBuilder: (context, error, stackTrace) => const Icon(
                  Icons.security,
                  size: 100,
                  color: Color(0xFF00C853), // Fallback if logo is missing
                ),
              ),
            ),
            const SizedBox(height: 24),
            // 🚀 CLEAN, SMALL WHITE TEXT AS REQUESTED
            const Text(
              'SafetiDing',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Colors.white70, // Slightly faded white for elegance
                letterSpacing: 2.0, // Spaced out letters look very premium
              ),
            ),
          ],
        ),
      ),
    );
  }
}