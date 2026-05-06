import 'package:flutter/material.dart';
import '../navBars/chatbot_page.dart';
import '../navBars/lessons_page.dart';
import '../navBars/practice_page.dart';
import '../navBars/profile_page.dart';
import '../navBars/translator_page.dart';

class HomePage extends StatefulWidget {
  final String selectedLanguage;      // Learning language (e.g., Kannada)
  final String languageCode;          // Learning language code
  final String appLanguage;           // App UI language (e.g., Marathi)
  final String appLanguageCode;       // App UI language code
  final Function(Locale) onLocaleChanged;

  const HomePage({
    super.key,
    required this.selectedLanguage,
    required this.languageCode,
    required this.appLanguage,
    required this.appLanguageCode,
    required this.onLocaleChanged,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int currentIndex = 0;
  late List<Widget> pages;

  // Modern Color Palette
  final Color _primaryColor = const Color(0xFF059669); // Emerald 600
  final Color _surfaceColor = Colors.white;
  final Color _unselectedColor = const Color(0xFF94A3B8); // Slate 400

  @override
  void initState() {
    super.initState();
    _buildPages();
  }

  void _buildPages() {
    pages = [
      LessonsPage(
        selectedLanguage: widget.selectedLanguage,
        languageCode: widget.languageCode,
        appLanguage: widget.appLanguage,
        appLanguageCode: widget.appLanguageCode,
        onLocaleChanged: widget.onLocaleChanged,
      ),
      PracticePage(
        selectedLanguage: widget.selectedLanguage,
        languageCode: widget.languageCode,
        appLanguage: widget.appLanguage,
        appLanguageCode: widget.appLanguageCode,
      ),
      // FIXED: Updated ChatbotPage parameters
      ChatbotPage(
        learningLanguage: widget.selectedLanguage,      // Language to LEARN
        learningLanguageCode: widget.languageCode,      // Learning language code
        appLanguage: widget.appLanguage,                // Bot speaks THIS
        appLanguageCode: widget.appLanguageCode,        // App language code
        onLocaleChanged: widget.onLocaleChanged,
      ),
      TranslatorPage(
        selectedLanguage: widget.selectedLanguage,
        languageCode: widget.languageCode,
        appLanguage: widget.appLanguage,
        appLanguageCode: widget.appLanguageCode,
      ),
      ProfilePage(
        selectedLanguage: widget.selectedLanguage,
        languageCode: widget.languageCode,
        appLanguage: widget.appLanguage,
        appLanguageCode: widget.appLanguageCode,
        onLocaleChanged: widget.onLocaleChanged,
      ),
    ];
  }

  @override
  void didUpdateWidget(HomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.appLanguage != widget.appLanguage ||
        oldWidget.selectedLanguage != widget.selectedLanguage) {
      _buildPages();
      setState(() {});
    }
  }

  // Helper widget to create the modern active tab indicator
  Widget _buildActiveIcon(IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      decoration: BoxDecoration(
        color: _primaryColor.withOpacity(0.12), // Soft emerald background pill
        borderRadius: BorderRadius.circular(20),
      ),
      child: Icon(icon, color: _primaryColor, size: 26),
    );
  }

  // Helper widget for standard unselected icons
  Widget _buildIcon(IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Icon(icon, size: 26),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: pages[currentIndex],
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: _surfaceColor,
          // Subtle top border instead of harsh lines
          border: Border(
            top: BorderSide(color: Colors.grey.shade100, width: 1.5),
          ),
          // Large soft shadow bleeding upward into the page
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 24,
              offset: const Offset(0, -8),
            ),
          ],
        ),
        child: SafeArea(
          child: BottomNavigationBar(
            backgroundColor: Colors.transparent,
            currentIndex: currentIndex,
            type: BottomNavigationBarType.fixed,
            showSelectedLabels: false,
            showUnselectedLabels: false,
            selectedItemColor: _primaryColor,
            unselectedItemColor: _unselectedColor,
            elevation: 0,
            onTap: (index) {
              setState(() {
                currentIndex = index;
              });
            },
            items: [
              BottomNavigationBarItem(
                icon: _buildIcon(Icons.menu_book_rounded),
                activeIcon: _buildActiveIcon(Icons.menu_book_rounded),
                label: "Lessons",
              ),
              BottomNavigationBarItem(
                icon: _buildIcon(Icons.auto_awesome_rounded),
                activeIcon: _buildActiveIcon(Icons.auto_awesome_rounded),
                label: "Practice",
              ),
              BottomNavigationBarItem(
                icon: _buildIcon(Icons.chat_bubble_outline_rounded),
                activeIcon: _buildActiveIcon(Icons.chat_bubble_rounded),
                label: "Chat",
              ),
              BottomNavigationBarItem(
                icon: _buildIcon(Icons.translate_rounded),
                activeIcon: _buildActiveIcon(Icons.translate_rounded),
                label: "Translate",
              ),
              BottomNavigationBarItem(
                icon: _buildIcon(Icons.person_outline_rounded),
                activeIcon: _buildActiveIcon(Icons.person_rounded),
                label: "Profile",
              ),
            ],
          ),
        ),
      ),
    );
  }
}