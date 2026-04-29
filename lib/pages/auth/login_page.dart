import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../l10n/app_localizations.dart';
import '../home/home_page.dart';
import 'signup_page.dart';
import 'learning_language_selection_page.dart';
import 'app_language_selection_page.dart';

class LoginPage extends StatefulWidget {
  final Function(Locale) onLocaleChanged;

  const LoginPage({super.key, required this.onLocaleChanged});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with SingleTickerProviderStateMixin {
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _isFirstTime = false;

  // Modern Color Theme (Matching the Language Selection Page)
  final Color _primaryColor = const Color(0xFF059669); // Emerald 600
  final Color _backgroundColor = const Color(0xFFF8FAFC); // Slate 50
  final Color _surfaceColor = Colors.white;
  final Color _textColor = const Color(0xFF0F172A); // Slate 900
  final Color _textMutedColor = const Color(0xFF64748B); // Slate 500

  late AnimationController _animationController;
  late Animation<double> _peacockScale;
  late Animation<Offset> _peacockOffset;
  late Animation<double> _cardOpacity;

  @override
  void initState() {
    super.initState();
    _checkIfFirstTime();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    );

    _peacockScale = Tween<double>(begin: 1.0, end: 0.65).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    _peacockOffset = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(0, -0.25),
    ).animate(CurvedAnimation(parent: _animationController, curve: Curves.easeInOut));

    _cardOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );

    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted) {
        _animationController.forward();
      }
    });
  }

  Future<void> _checkIfFirstTime() async {
    final prefs = await SharedPreferences.getInstance();
    final hasSelectedAppLanguage = prefs.getBool('has_selected_app_language') ?? false;
    setState(() {
      _isFirstTime = !hasSelectedAppLanguage;
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  void _goBackToLanguageSelection() {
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
  }

  Future<void> login() async {
    if (emailController.text.trim().isEmpty || passwordController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.allFieldsRequired),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      UserCredential userCredential = await _auth.signInWithEmailAndPassword(
        email: emailController.text.trim(),
        password: passwordController.text.trim(),
      );

      if (!mounted) return;

      final prefs = await SharedPreferences.getInstance();
      final appLanguage = prefs.getString('app_language') ?? 'en';
      final appLanguageCode = appLanguage;

      final userDoc = await _firestore
          .collection('users')
          .doc(userCredential.user!.uid)
          .get();

      final hasSelectedLanguage = userDoc.data()?['hasSelectedLanguage'] ?? false;
      final selectedLanguage = userDoc.data()?['selectedLanguageName'] ?? 'Marathi';
      final languageCode = userDoc.data()?['selectedLanguage'] ?? 'mr';

      if (!hasSelectedLanguage) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => LearningLanguageSelectionPage(onLocaleChanged: widget.onLocaleChanged)),
        );
      } else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => HomePage(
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("${AppLocalizations.of(context)!.loginFailed}: ${e.toString().split(']').last.trim()}"),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: _backgroundColor,
      body: SafeArea(
        child: Stack(
          children: [
            // --- Animated Peacock Header ---
            AnimatedBuilder(
              animation: _animationController,
              builder: (context, child) {
                return Positioned(
                  top: size.height * 0.12 * (1 - _peacockOffset.value.dy),
                  left: 0,
                  right: 0,
                  child: Transform.scale(
                    scale: _peacockScale.value,
                    child: Center(
                      child: Image.asset(
                        'assets/images/peacock.png',
                        width: 260,
                        height: 260,
                        errorBuilder: (context, error, stackTrace) =>
                            Icon(Icons.auto_awesome, size: 200, color: _primaryColor.withOpacity(0.5)),
                      ),
                    ),
                  ),
                );
              },
            ),

            // --- Main Content & Login Card ---
            AnimatedBuilder(
              animation: _animationController,
              builder: (context, child) {
                return Opacity(
                  opacity: _cardOpacity.value,
                  child: Transform.translate(
                    offset: Offset(0, 40 * (1 - _cardOpacity.value)),
                    child: Center(
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(height: size.height * 0.28), // Spacing for peacock


                            const SizedBox(height: 52),

                            // Modern Login Card
                            Container(
                              decoration: BoxDecoration(
                                color: _surfaceColor,
                                borderRadius: BorderRadius.circular(24),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.04),
                                    blurRadius: 24,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              padding: const EdgeInsets.all(28),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    t.welcomeBack,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800,
                                      color: _textColor,
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    t.loginToContinue,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 15,
                                      color: _textMutedColor,
                                    ),
                                  ),
                                  const SizedBox(height: 32),

                                  // Email Field
                                  TextFormField(
                                    controller: emailController,
                                    keyboardType: TextInputType.emailAddress,
                                    style: TextStyle(color: _textColor, fontSize: 16),
                                    decoration: InputDecoration(
                                      labelText: t.email,
                                      hintText: t.enterEmail,
                                      labelStyle: TextStyle(color: _textMutedColor),
                                      prefixIcon: Icon(Icons.email_outlined, color: _primaryColor),
                                      filled: true,
                                      fillColor: _backgroundColor,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(16),
                                        borderSide: BorderSide.none,
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(16),
                                        borderSide: BorderSide(color: _primaryColor, width: 1.5),
                                      ),
                                      contentPadding: const EdgeInsets.symmetric(vertical: 18),
                                    ),
                                  ),
                                  const SizedBox(height: 16),

                                  // Password Field
                                  TextFormField(
                                    controller: passwordController,
                                    obscureText: _obscurePassword,
                                    style: TextStyle(color: _textColor, fontSize: 16),
                                    decoration: InputDecoration(
                                      labelText: t.password,
                                      hintText: t.enterPassword,
                                      labelStyle: TextStyle(color: _textMutedColor),
                                      prefixIcon: Icon(Icons.lock_outline, color: _primaryColor),
                                      suffixIcon: IconButton(
                                        icon: Icon(
                                          _obscurePassword ? Icons.visibility_off : Icons.visibility,
                                          color: _textMutedColor,
                                          size: 20,
                                        ),
                                        onPressed: () {
                                          setState(() {
                                            _obscurePassword = !_obscurePassword;
                                          });
                                        },
                                      ),
                                      filled: true,
                                      fillColor: _backgroundColor,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(16),
                                        borderSide: BorderSide.none,
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(16),
                                        borderSide: BorderSide(color: _primaryColor, width: 1.5),
                                      ),
                                      contentPadding: const EdgeInsets.symmetric(vertical: 18),
                                    ),
                                  ),
                                  const SizedBox(height: 28),

                                  // Login Button
                                  SizedBox(
                                    height: 56,
                                    child: ElevatedButton(
                                      onPressed: _isLoading ? null : login,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: _primaryColor,
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(16),
                                        ),
                                      ),
                                      child: _isLoading
                                          ? const SizedBox(
                                        height: 24,
                                        width: 24,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                        ),
                                      )
                                          : Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          const Icon(Icons.login_rounded, size: 20),
                                          const SizedBox(width: 8),
                                          Text(
                                            t.login,
                                            style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 20),

                                  // Sign Up Link
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        t.newToMyboli,
                                        style: TextStyle(color: _textMutedColor, fontSize: 14),
                                      ),
                                      TextButton(
                                        onPressed: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(builder: (_) => SignupPage(onLocaleChanged: widget.onLocaleChanged)),
                                          );
                                        },
                                        style: TextButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(horizontal: 8),
                                        ),
                                        child: Text(
                                          t.createAccount,
                                          style: TextStyle(
                                            color: _primaryColor,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 40),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),

            // --- Back Button (For First Time Users) ---
            if (_isFirstTime)
              Positioned(
                top: 16,
                left: 16,
                child: GestureDetector(
                  onTap: _goBackToLanguageSelection,
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _primaryColor.withOpacity(0.2)),
                    ),
                    child: Icon(
                      Icons.arrow_back_rounded,
                      color: _primaryColor,
                      size: 24,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}