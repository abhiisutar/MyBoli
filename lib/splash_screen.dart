import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'pages/auth/login_page.dart';
import 'pages/auth/app_language_selection_page.dart';
import 'pages/auth/learning_language_selection_page.dart';
import 'pages/home/home_page.dart';

class SplashScreen extends StatefulWidget {
  final Function(Locale) onLocaleChanged;

  const SplashScreen({super.key, required this.onLocaleChanged});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _zoomAnimation;

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    );

    _zoomAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Curves.easeOutCubic,
      ),
    );

    _animationController.forward();

    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        _navigateAfterDelay();
      }
    });
  }

  void _navigateAfterDelay() async {
    final prefs = await SharedPreferences.getInstance();
    final hasSelectedAppLanguage = prefs.getBool('has_selected_app_language') ?? false;

    // Get app language from SharedPreferences
    final appLanguage = prefs.getString('app_language') ?? 'en';
    final appLanguageCode = appLanguage;

    if (!hasSelectedAppLanguage) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => AppLanguageSelectionPage(
            onLanguageSelected: (locale) {
              widget.onLocaleChanged(locale);
            },
          ),
        ),
      );
      return;
    }

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => LoginPage(onLocaleChanged: widget.onLocaleChanged)),
      );
      return;
    }

    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();

    final hasSelectedLanguage = userDoc.data()?['hasSelectedLanguage'] ?? false;
    final selectedLanguage = userDoc.data()?['selectedLanguageName'] ?? 'Marathi';
    final languageCode = userDoc.data()?['selectedLanguage'] ?? 'mr';

    if (!hasSelectedLanguage) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => LearningLanguageSelectionPage(
            onLocaleChanged: widget.onLocaleChanged,
          ),
        ),
      );
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => HomePage(
            selectedLanguage: selectedLanguage,
            languageCode: languageCode,
            appLanguage: appLanguage,
            appLanguageCode: appLanguageCode,
            onLocaleChanged: widget.onLocaleChanged,
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: AnimatedBuilder(
          animation: _zoomAnimation,
          builder: (context, child) {
            return Transform.scale(
              scale: _zoomAnimation.value,
              child: Opacity(
                opacity: _zoomAnimation.value,
                child: child,
              ),
            );
          },
          child: Image.asset(
            'assets/images/logomb.png',
            width: 500,
            height: 500,
            errorBuilder: (context, error, stackTrace) => const Icon(
              Icons.school,
              size: 150,
              color: Color(0xFFFF9800),
            ),
          ),
        ),
      ),
    );
  }
}