import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'login_page.dart';

class AppLanguageSelectionPage extends StatefulWidget {
  final Function(Locale) onLanguageSelected;

  const AppLanguageSelectionPage({super.key, required this.onLanguageSelected});

  @override
  State<AppLanguageSelectionPage> createState() => _AppLanguageSelectionPageState();
}

class _AppLanguageSelectionPageState extends State<AppLanguageSelectionPage> {
  String _selectedLanguage = 'en';
  bool _isLoading = false;

  // Modern Color Palette (Emerald / Teal theme)
  final Color _primaryColor = const Color(0xFF059669); // Emerald 600
  final Color _backgroundColor = const Color(0xFFFFFFFF); // Slate 50
  final Color _textColor = const Color(0xFF0F172A); // Slate 900
  final Color _textMutedColor = const Color(0xFF64748B); // Slate 500

  final List<Map<String, dynamic>> _languages = [
    {'code': 'en', 'name': 'English', 'native': 'English', 'image': 'assets/images/english.png'},
    {'code': 'hi', 'name': 'Hindi', 'native': 'हिन्दी', 'image': 'assets/images/hindi.png'},
    {'code': 'mr', 'name': 'Marathi', 'native': 'मराठी', 'image': 'assets/images/marathi.png'},
    {'code': 'kn', 'name': 'Kannada', 'native': 'ಕನ್ನಡ', 'image': 'assets/images/kannada.png'},
    {'code': 'te', 'name': 'Telugu', 'native': 'తెలుగు', 'image': 'assets/images/telugu.png'},
    {'code': 'ta', 'name': 'Tamil', 'native': 'தமிழ்', 'image': 'assets/images/tamil.png'},
    {'code': 'ml', 'name': 'Malayalam', 'native': 'മലയാളം', 'image': 'assets/images/kerala.png'},
    {'code': 'bn', 'name': 'Bengali', 'native': 'বাংলা', 'image': 'assets/images/bengali.png'},
    {'code': 'or', 'name': 'Odia', 'native': 'ଓଡ଼ିଆ', 'image': 'assets/images/odia.png'},
    {'code': 'gu', 'name': 'Gujarati', 'native': 'ગુજરાતી', 'image': 'assets/images/gujarati.png'},
    {'code': 'pa', 'name': 'Punjabi', 'native': 'ਪੰਜਾਬੀ', 'image': 'assets/images/punjabi.png'},
  ];

  Future<void> _saveAndContinue() async {
    setState(() => _isLoading = true);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('app_language', _selectedLanguage);
    await prefs.setBool('has_selected_app_language', true);

    widget.onLanguageSelected(Locale(_selectedLanguage));

    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => LoginPage(onLocaleChanged: widget.onLanguageSelected)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedLang = _languages.firstWhere((l) => l['code'] == _selectedLanguage);

    return Scaffold(
      backgroundColor: _backgroundColor,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // --- Header Section ---
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 16),
              child: Column(
                children: [
                  Image.asset(
                    'assets/images/logomb.png',
                    height: 80, // Slightly smaller for a cleaner look
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) =>
                        Icon(Icons.spa, size: 60, color: _primaryColor), // Fallback
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Choose Language',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: _textColor,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Which language do you speak?',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      color: _textMutedColor,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),

            // --- Scrollable Language List ---
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                physics: const BouncingScrollPhysics(),
                itemCount: _languages.length,
                itemBuilder: (context, index) {
                  final lang = _languages[index];
                  final isSelected = _selectedLanguage == lang['code'];

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: GestureDetector(
                      onTap: () {
                        setState(() {
                          _selectedLanguage = lang['code'];
                        });
                      },
                      // Animated container for smooth selection transitions
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: isSelected ? _primaryColor.withOpacity(0.04) : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isSelected ? _primaryColor : Colors.grey.shade200,
                            width: isSelected ? 2 : 1,
                          ),
                          boxShadow: [
                            if (!isSelected)
                              BoxShadow(
                                color: Colors.black.withOpacity(0.02),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                          ],
                        ),
                        child: Row(
                          children: [
                            // Circular Image / Flag
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                width: 48,
                                height: 48,
                                color: Colors.grey.shade100,
                                child: Image.asset(
                                  lang['image'],
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) => Center(
                                    child: Text(
                                      lang['name'][0],
                                      style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                        color: _primaryColor,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),

                            // Language Names
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    lang['native'],
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: isSelected ? _primaryColor : _textColor,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    lang['name'],
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: isSelected ? _primaryColor.withOpacity(0.8) : _textMutedColor,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Custom Radio Button / Checkmark
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              height: 24,
                              width: 24,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isSelected ? _primaryColor : Colors.transparent,
                                border: Border.all(
                                  color: isSelected ? _primaryColor : Colors.grey.shade300,
                                  width: 2,
                                ),
                              ),
                              child: isSelected
                                  ? const Icon(Icons.check, size: 16, color: Colors.white)
                                  : null,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            // --- Bottom Anchored Button ---
            Container(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              decoration: BoxDecoration(
                color: _backgroundColor,
                // Add a subtle gradient fade above the button
                boxShadow: [
                  BoxShadow(
                    color: _backgroundColor.withOpacity(0.9),
                    blurRadius: 20,
                    offset: const Offset(0, -20),
                  ),
                ],
              ),
              child: SizedBox(
                height: 56, // Modern taller button
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _saveAndContinue,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primaryColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16), // Rounded rectangle instead of pill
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
                      Text(
                        'Continue in ${selectedLang['name']}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.arrow_forward_rounded, size: 20),
                    ],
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