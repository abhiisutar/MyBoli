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
      ChatbotPage(
        selectedLanguage: widget.selectedLanguage,
        languageCode: widget.languageCode,
        appLanguage: widget.appLanguage,
        appLanguageCode: widget.appLanguageCode,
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: pages[currentIndex],
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF131F24),
          border: Border(
            top: BorderSide(color: Colors.grey.shade200, width: 1),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.05),
              blurRadius: 4,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: BottomNavigationBar(
          backgroundColor: Colors.transparent,
          currentIndex: currentIndex,
          type: BottomNavigationBarType.fixed,
          showSelectedLabels: false,
          showUnselectedLabels: false,
          selectedItemColor: const Color(0xFF2E7D32),
          unselectedItemColor: Colors.grey,
          elevation: 0,
          onTap: (index) {
            setState(() {
              currentIndex = index;
            });
          },
          items: const [
            BottomNavigationBarItem(
              icon: Padding(
                padding: EdgeInsets.only(top: 8),
                child: Icon(Icons.menu_book, size: 24),
              ),
              label: "",
            ),
            BottomNavigationBarItem(
              icon: Padding(
                padding: EdgeInsets.only(top: 8),
                child: Icon(Icons.auto_awesome, size: 24),
              ),
              label: "",
            ),
            BottomNavigationBarItem(
              icon: Padding(
                padding: EdgeInsets.only(top: 8),
                child: Icon(Icons.chat_bubble_outline, size: 24),
              ),
              label: "",
            ),
            BottomNavigationBarItem(
              icon: Padding(
                padding: EdgeInsets.only(top: 8),
                child: Icon(Icons.translate, size: 24),
              ),
              label: "",
            ),
            BottomNavigationBarItem(
              icon: Padding(
                padding: EdgeInsets.only(top: 8),
                child: Icon(Icons.person_outline, size: 24),
              ),
              label: "",
            ),
          ],
        ),
      ),
    );
  }
}