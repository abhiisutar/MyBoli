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

    print('MyBoli SplashScreen: Starting navigation timer');
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        _navigateAfterDelay();
      }
    });

    // Safety timeout: if navigation hasn't happened in 7 seconds, force it
    Future.delayed(const Duration(seconds: 7), () {
      if (mounted) {
        print('MyBoli SplashScreen: Safety timeout triggered');
        _navigateAfterDelay();
      }
    });
  }

  void _navigateAfterDelay() async {
    try {
      print('MyBoli SplashScreen: Starting navigation logic');
      final prefs = await SharedPreferences.getInstance().timeout(const Duration(seconds: 3));
      print('MyBoli SplashScreen: SharedPreferences loaded');
      final hasSelectedAppLanguage = prefs.getBool('has_selected_app_language') ?? false;

      // Get app language from SharedPreferences
      final appLanguage = prefs.getString('app_language') ?? 'en';
      final appLanguageCode = appLanguage;

      if (!hasSelectedAppLanguage) {
        print('MyBoli SplashScreen: Language not selected, navigating to selection page');
        if (!mounted) return;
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
      print('MyBoli SplashScreen: Current user: ${user?.uid}');

      if (user == null) {
        print('MyBoli SplashScreen: User not logged in, navigating to login');
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => LoginPage(onLocaleChanged: widget.onLocaleChanged)),
        );
        return;
      }

      print('MyBoli SplashScreen: Fetching user document');
      // Add timeout to Firestore read
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get()
          .timeout(const Duration(seconds: 5));
      print('MyBoli SplashScreen: User document fetched');

      final hasSelectedLanguage = userDoc.data()?['hasSelectedLanguage'] ?? false;
      final selectedLanguage = userDoc.data()?['selectedLanguageName'] ?? 'Marathi';
      final languageCode = userDoc.data()?['selectedLanguage'] ?? 'mr';

      if (!mounted) return;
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
    } catch (e) {
      print('MyBoli SplashScreen Error: $e');
      if (!mounted) return;
      // Fallback: if something fails, go to login
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => LoginPage(onLocaleChanged: widget.onLocaleChanged)),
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