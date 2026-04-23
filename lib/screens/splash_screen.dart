import 'dart:async';
import 'package:flutter/material.dart';
import '../utils/theme.dart'; // Import ThemeNotifier
import 'login_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  // Logo controllers
  late AnimationController _logoController;
  late Animation<double> _logoScale;
  late Animation<double> _logoFade;
  late Animation<double> _logoRotate;

  // Text controllers - one by one
  late AnimationController _text1Controller;
  late AnimationController _text2Controller;
  late AnimationController _text3Controller;

  late Animation<double> _text1Fade;
  late Animation<Offset> _text1Slide;

  late Animation<double> _text2Fade;
  late Animation<Offset> _text2Slide;

  late Animation<double> _text3Fade;
  late Animation<Offset> _text3Slide;

  // Theme-aware gradients
  static const _darkGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0D47A1), Color(0xFF6A1B9A), Color(0xFF1A237E)],
  );
  static const _lightGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFE3F2FD), Color(0xFFF3E5F5), Color(0xFFEDE7F6)],
  );

  @override
  void initState() {
    super.initState();

    // ── Logo animation ─────────────────────────────────
    _logoController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _logoFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _logoController, curve: Curves.easeIn),
    );

    _logoScale = Tween<double>(begin: 0.3, end: 1.0).animate(
      CurvedAnimation(parent: _logoController, curve: Curves.elasticOut),
    );

    _logoRotate = Tween<double>(begin: -0.2, end: 0.0).animate(
      CurvedAnimation(parent: _logoController, curve: Curves.easeOut),
    );

    // ── Text 1 — "Traffic Safety AI" ──────────────────
    _text1Controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _text1Fade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _text1Controller, curve: Curves.easeIn),
    );
    _text1Slide = Tween<Offset>(
      begin: const Offset(0, 0.4),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _text1Controller, curve: Curves.easeOut));

    // ── Text 2 — subtitle ─────────────────────────────
    _text2Controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _text2Fade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _text2Controller, curve: Curves.easeIn),
    );
    _text2Slide = Tween<Offset>(
      begin: const Offset(0, 0.4),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _text2Controller, curve: Curves.easeOut));

    // ── Text 3 — tagline ──────────────────────────────
    _text3Controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _text3Fade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _text3Controller, curve: Curves.easeIn),
    );
    _text3Slide = Tween<Offset>(
      begin: const Offset(0, 0.4),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _text3Controller, curve: Curves.easeOut));

    _startSequence();
  }

  Future<void> _startSequence() async {
    // Logo animates in
    await _logoController.forward();
    await Future.delayed(const Duration(milliseconds: 200));

    // Text appears one by one
    await _text1Controller.forward();
    await Future.delayed(const Duration(milliseconds: 150));

    await _text2Controller.forward();
    await Future.delayed(const Duration(milliseconds: 150));

    await _text3Controller.forward();

    // Wait then navigate
    await Future.delayed(const Duration(milliseconds: 1500));
    _navigateToLogin();
  }

  void _navigateToLogin() {
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const LoginScreen(),
        transitionDuration: const Duration(milliseconds: 700),
        transitionsBuilder: (_, animation, __, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  void dispose() {
    _logoController.dispose();
    _text1Controller.dispose();
    _text2Controller.dispose();
    _text3Controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeNotifier.instance,
      builder: (context, themeMode, _) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final gradient = isDark ? _darkGradient : _lightGradient;
        final textColor = isDark ? Colors.white : Colors.black87;
        final textSecondary = isDark ? Colors.white.withOpacity(0.75) : Colors.black54;
        final logoBorderColor = isDark ? Colors.white.withOpacity(0.35) : Colors.grey.shade500;
        final logoBgColor = isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.04);
        final shadowColor = isDark
            ? Colors.blue.shade300.withOpacity(0.5)
            : Colors.blue.shade700.withOpacity(0.2);
        final secondaryShadow = isDark
            ? Colors.purple.shade400.withOpacity(0.3)
            : Colors.purple.shade800.withOpacity(0.15);

        return Scaffold(
          body: Container(
            decoration: BoxDecoration(gradient: gradient),
            child: SafeArea(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Spacer(flex: 3),

                    // ── Animated circular logo ──────────────────────
                    AnimatedBuilder(
                      animation: _logoController,
                      builder: (_, child) {
                        return FadeTransition(
                          opacity: _logoFade,
                          child: Transform.rotate(
                            angle: _logoRotate.value,
                            child: ScaleTransition(
                              scale: _logoScale,
                              child: child,
                            ),
                          ),
                        );
                      },
                      child: Container(
                        width: 250,
                        height: 250,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: logoBgColor,
                          border: Border.all(
                            color: logoBorderColor,
                            width: 2.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: shadowColor,
                              blurRadius: 40,
                              spreadRadius: 12,
                            ),
                            BoxShadow(
                              color: secondaryShadow,
                              blurRadius: 60,
                              spreadRadius: 5,
                            ),
                          ],
                        ),
                        child: ClipOval(
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Image.asset(
                              'assets/images/logo_road.png',
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 48),

                    // ── Text 1: App name ────────────────────────────
                    FadeTransition(
                      opacity: _text1Fade,
                      child: SlideTransition(
                        position: _text1Slide,
                        child: Text(
                          'Traffic Safety AI',
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: textColor,
                            letterSpacing: 2,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 10),

                    // ── Text 2: Subtitle ────────────────────────────
                    FadeTransition(
                      opacity: _text2Fade,
                      child: SlideTransition(
                        position: _text2Slide,
                        child: Text(
                          'Real-Time Risk Prediction System',
                          style: TextStyle(
                            fontSize: 14,
                            color: textSecondary,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 14),
                    const Spacer(flex: 3),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}