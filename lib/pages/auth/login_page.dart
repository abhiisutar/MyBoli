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

    _peacockScale = Tween<double>(begin: 1.0, end: 0.6).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    _peacockOffset = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(0, -0.3),
    ).animate(CurvedAnimation(parent: _animationController, curve: Curves.easeInOut));

    _cardOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );

    Future.delayed(const Duration(seconds: 1), () {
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
        SnackBar(content: Text(AppLocalizations.of(context)!.allFieldsRequired)),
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

      // Get app language from SharedPreferences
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
        SnackBar(content: Text("${AppLocalizations.of(context)!.loginFailed}: ${e.toString().split(']').last}")),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: const [
              Color(0xFFE8F5E9),
              Color(0xFFC8E6C9),
              Color(0xFFA5D6A7),
            ],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              // Back button for first-time users
              if (_isFirstTime)
                Positioned(
                  top: 16,
                  left: 16,
                  child: GestureDetector(
                    onTap: _goBackToLanguageSelection,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2E7D32).withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.arrow_back,
                        color: Color(0xFF2E7D32),
                        size: 24,
                      ),
                    ),
                  ),
                ),

              AnimatedBuilder(
                animation: _animationController,
                builder: (context, child) {
                  return Positioned(
                    top: MediaQuery.of(context).size.height * 0.15 * (1 - _peacockOffset.value.dy),
                    left: 0,
                    right: 0,
                    child: Transform.scale(
                      scale: _peacockScale.value,
                      child: Center(
                        child: Image.asset(
                          'assets/images/peacock.png',
                          width: 280,
                          height: 280,
                          errorBuilder: (context, error, stackTrace) =>
                          const Icon(Icons.auto_awesome, size: 220, color: Color(0xFF2E7D32)),
                        ),
                      ),
                    ),
                  );
                },
              ),

              AnimatedBuilder(
                animation: _animationController,
                builder: (context, child) {
                  return Opacity(
                    opacity: _cardOpacity.value,
                    child: Transform.translate(
                      offset: Offset(0, 50 * (1 - _cardOpacity.value)),
                      child: Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const SizedBox(height: 180),

                              Image.asset(
                                'assets/images/mybolifont.png',
                                width: 280,
                                height: 90,
                                errorBuilder: (context, error, stackTrace) =>
                                const Text(
                                  'MyBoli',
                                  style: TextStyle(
                                    fontSize: 48,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF2E7D32),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),

                              const SizedBox(height: 30),

                              Card(
                                elevation: 8,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(30),
                                ),
                                color: Colors.white,
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        t.welcomeBack,
                                        style: const TextStyle(
                                          fontSize: 24,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF2E7D32),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        t.loginToContinue,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          color: Colors.grey,
                                        ),
                                      ),
                                      const SizedBox(height: 30),

                                      Container(
                                        decoration: BoxDecoration(
                                          color: Colors.grey.shade50,
                                          borderRadius: BorderRadius.circular(15),
                                        ),
                                        child: TextField(
                                          controller: emailController,
                                          style: const TextStyle(fontSize: 16),
                                          decoration: InputDecoration(
                                            labelText: t.email,
                                            hintText: t.enterEmail,
                                            prefixIcon: const Icon(Icons.email_outlined, color: Color(0xFF2E7D32)),
                                            border: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(15),
                                              borderSide: BorderSide.none,
                                            ),
                                            filled: true,
                                            fillColor: Colors.grey.shade50,
                                            contentPadding: const EdgeInsets.symmetric(vertical: 16),
                                          ),
                                        ),
                                      ),

                                      const SizedBox(height: 16),

                                      Container(
                                        decoration: BoxDecoration(
                                          color: Colors.grey.shade50,
                                          borderRadius: BorderRadius.circular(15),
                                        ),
                                        child: TextField(
                                          controller: passwordController,
                                          obscureText: _obscurePassword,
                                          style: const TextStyle(fontSize: 16),
                                          decoration: InputDecoration(
                                            labelText: t.password,
                                            hintText: t.enterPassword,
                                            prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFF2E7D32)),
                                            suffixIcon: IconButton(
                                              icon: Icon(
                                                _obscurePassword ? Icons.visibility_off : Icons.visibility,
                                                color: Colors.grey,
                                              ),
                                              onPressed: () {
                                                setState(() {
                                                  _obscurePassword = !_obscurePassword;
                                                });
                                              },
                                            ),
                                            border: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(15),
                                              borderSide: BorderSide.none,
                                            ),
                                            filled: true,
                                            fillColor: Colors.grey.shade50,
                                            contentPadding: const EdgeInsets.symmetric(vertical: 16),
                                          ),
                                        ),
                                      ),

                                      const SizedBox(height: 24),

                                      SizedBox(
                                        width: double.infinity,
                                        height: 55,
                                        child: ElevatedButton(
                                          onPressed: _isLoading ? null : login,
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: const Color(0xFF2E7D32),
                                            foregroundColor: Colors.white,
                                            elevation: 0,
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(15),
                                            ),
                                          ),
                                          child: _isLoading
                                              ? const SizedBox(
                                            height: 20,
                                            width: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                            ),
                                          )
                                              : Row(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              const Icon(Icons.login, size: 20),
                                              const SizedBox(width: 8),
                                              Text(t.login, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                            ],
                                          ),
                                        ),
                                      ),

                                      const SizedBox(height: 20),

                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            t.newToMyboli,
                                            style: const TextStyle(color: Colors.grey),
                                          ),
                                          TextButton(
                                            onPressed: () {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(builder: (_) => SignupPage(onLocaleChanged: widget.onLocaleChanged)),
                                              );
                                            },
                                            style: TextButton.styleFrom(
                                              padding: EdgeInsets.zero,
                                            ),
                                            child: Text(
                                              t.createAccount,
                                              style: const TextStyle(
                                                color: Color(0xFF2E7D32),
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              const SizedBox(height: 20),

                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    width: 50,
                                    height: 2,
                                    color: const Color(0xFF2E7D32).withOpacity(0.3),
                                  ),
                                  Container(
                                    margin: const EdgeInsets.symmetric(horizontal: 8),
                                    child: const Icon(Icons.favorite, color: Color(0xFF2E7D32), size: 16),
                                  ),
                                  Container(
                                    width: 50,
                                    height: 2,
                                    color: const Color(0xFF2E7D32).withOpacity(0.3),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 30),
                            ],
                          ),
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
    );
  }
}