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
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFFE8F5E9),
              const Color(0xFFC8E6C9),
              const Color(0xFFA5D6A7),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Header with Peacock
              Container(
                padding: const EdgeInsets.only(top: 20),
                child: Column(
                  children: [

                    const SizedBox(height: 8),
                    Image.asset(
                      'assets/images/logomb.png',
                      width: 300,
                      height: 150,
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2E7D32).withOpacity(0.15),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'Choose your language',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF2E7D32),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Language Grid
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: GridView.builder(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 0.9,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                    ),
                    itemCount: _languages.length,
                    itemBuilder: (context, index) {
                      final lang = _languages[index];
                      final isSelected = _selectedLanguage == lang['code'];

                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            _selectedLanguage = lang['code'];
                          });
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: isSelected
                                    ? const Color(0xFF2E7D32).withOpacity(0.4)
                                    : Colors.black.withOpacity(0.1),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              // Background Image
                              ClipRRect(
                                borderRadius: BorderRadius.circular(20),
                                child: Image.asset(
                                  lang['image'],
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) => Container(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          const Color(0xFF2E7D32).withOpacity(0.7),
                                          const Color(0xFF4CAF50).withOpacity(0.5),
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Center(
                                      child: Text(
                                        lang['name'][0],
                                        style: const TextStyle(fontSize: 50, color: Colors.white, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              // Dark Overlay for better text readability
                              Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(20),
                                  color: Colors.black.withOpacity(isSelected ? 0.3 : 0.5),
                                ),
                              ),
                              // Selected Border
                              if (isSelected)
                                Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: Colors.white, width: 3),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF2E7D32).withOpacity(0.5),
                                        blurRadius: 12,
                                      ),
                                    ],
                                  ),
                                ),
                              // Content
                              Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  // Language Name
                                  Text(
                                    lang['name'],
                                    style: TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                      shadows: [
                                        Shadow(
                                          offset: const Offset(1, 1),
                                          blurRadius: 4,
                                          color: Colors.black.withOpacity(0.5),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  // Native Script
                                  Text(
                                    lang['native'],
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.white.withOpacity(0.9),
                                      shadows: [
                                        Shadow(
                                          offset: const Offset(1, 1),
                                          blurRadius: 3,
                                          color: Colors.black.withOpacity(0.5),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              // Selected Checkmark
                              if (isSelected)
                                Positioned(
                                  top: 8,
                                  right: 8,
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFFFFFFF),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.check,
                                      color: Colors.black,
                                      size: 16,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),

              // Continue Button
              Padding(
                padding: const EdgeInsets.all(20),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _saveAndContinue,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2E7D32),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                      elevation: 5,
                    ),
                    child: _isLoading
                        ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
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
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.arrow_forward, size: 20),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}