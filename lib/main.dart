import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:google_fonts/google_fonts.dart';
import 'firebase_options.dart';
import 'l10n/app_localizations.dart';
import 'splash_screen.dart';

void main() async {
  try {
    WidgetsFlutterBinding.ensureInitialized();
    print('Starting MyBoli initialization...');

    // Check for missing environment variables
    const String apiKey = String.fromEnvironment('FIREBASE_ANDROID_API_KEY');
    if (apiKey.isEmpty) {
      print('WARNING: Firebase API key is missing. Ensure you are running with --dart-define or --dart-define-from-file.');
    }

    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    ).timeout(const Duration(seconds: 5));
    print('Firebase initialized');
  } catch (e) {
    print('MyBoli initialization error: $e');
  } finally {
    runApp(const MyBoliApp());
  }
}

class MyBoliApp extends StatefulWidget {
  const MyBoliApp({super.key});

  @override
  State<MyBoliApp> createState() => _MyBoliAppState();
}

class _MyBoliAppState extends State<MyBoliApp> {
  Locale _locale = const Locale('en');
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSavedLanguage();
  }

  Future<void> _loadSavedLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final savedLanguage = prefs.getString('app_language') ?? 'en';
    setState(() {
      _locale = Locale(savedLanguage);
      _isLoading = false;
    });
  }

  void _setLocale(Locale locale) {
    setState(() {
      _locale = locale;
    });
    SharedPreferences.getInstance().then((prefs) {
      prefs.setString('app_language', locale.languageCode);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const MaterialApp(
        home: Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    return MaterialApp(
      title: 'MyBoli',
      debugShowCheckedModeBanner: false,
      locale: _locale,
      theme: ThemeData(
        brightness: Brightness.light,
        primaryColor: const Color(0xFF2E7D32),
        scaffoldBackgroundColor: const Color(0xFFF1F8E9),
        // ✅ Google Fonts - supports all Indian scripts (Tamil, Telugu, Kannada, Malayalam, etc.)
        textTheme: GoogleFonts.notoSansTextTheme(),
        colorScheme: const ColorScheme.light(
          primary: Color(0xFF2E7D32),
          secondary: Color(0xFF4CAF50),
          surface: Colors.white,
          background: Color(0xFFF1F8E9),
        ),
        appBarTheme: const AppBarTheme(
          elevation: 0,
          centerTitle: true,
          backgroundColor: Color(0xFF2E7D32),
          foregroundColor: Colors.white,
        ),
        bottomNavigationBarTheme: const BottomNavigationBarThemeData(
          backgroundColor: Colors.white,
          selectedItemColor: Color(0xFF2E7D32),
          unselectedItemColor: Colors.grey,
          type: BottomNavigationBarType.fixed,
        ),
      ),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('en'),
        Locale('hi'),
        Locale('mr'),
        Locale('ta'),
        Locale('te'),
        Locale('kn'),
        Locale('ml'),
        Locale('bn'),
        Locale('gu'),
        Locale('pa'),
      ],
      home: SplashScreen(onLocaleChanged: _setLocale),
    );
  }
}