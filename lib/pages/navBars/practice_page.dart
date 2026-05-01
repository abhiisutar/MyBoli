import 'package:flutter/material.dart';
import '../../screens/letter_selection_screen.dart';
import '../../widgets/word_matching_game.dart';
import '../../l10n/app_localizations.dart';

class PracticePage extends StatefulWidget {
  final String selectedLanguage;
  final String languageCode;
  final String appLanguage;
  final String appLanguageCode;

  const PracticePage({
    super.key,
    required this.selectedLanguage,
    required this.languageCode,
    required this.appLanguage,
    required this.appLanguageCode,
  });

  @override
  State<PracticePage> createState() => _PracticePageState();
}

class _PracticePageState extends State<PracticePage> {
  // Modern Color Theme
  final Color _primaryColor = const Color(0xFF059669); // Emerald 600
  final Color _backgroundColor = const Color(0xFFF8FAFC); // Slate 50
  final Color _surfaceColor = Colors.white;
  final Color _textColor = const Color(0xFF0F172A); // Slate 900
  final Color _textMutedColor = const Color(0xFF64748B); // Slate 500

  void _openLetterSelection() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => LetterSelectionScreen(
          languageCode: widget.languageCode,
          learningLanguage: widget.selectedLanguage,
          appLanguage: widget.appLanguage,
        ),
      ),
    );
  }

  void _openWordMatchingGame() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => WordMatchingGame(
          learningLanguageCode: widget.languageCode,
          learningLanguageName: widget.selectedLanguage,
          appLanguage: widget.appLanguage,
          appLanguageCode: widget.appLanguageCode,
          onGameComplete: () {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text(
                  '🎉 Great job! Keep practicing!',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                backgroundColor: _primaryColor,
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                duration: const Duration(seconds: 2),
              ),
            );
          },
        ),
      ),
    );
  }

  void _showComingSoonSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.orange.shade700,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: AppBar(
        backgroundColor: _surfaceColor,
        elevation: 0,
        scrolledUnderElevation: 2,
        shadowColor: Colors.black.withOpacity(0.1),
        leadingWidth: 140,
        leading: Padding(
          padding: const EdgeInsets.only(left: 20),
          child: Center(
            child: Image.asset(
              'assets/images/mb_logo.png',
              height: 22,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => Text(
                'MyBoli',
                style: TextStyle(
                  color: _primaryColor,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
            ),
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 20),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: _primaryColor.withOpacity(0.1),
                shape: BoxShape.circle,
                border: Border.all(color: _primaryColor.withOpacity(0.2), width: 1.5),
              ),
              child: Center(
                child: Image.asset(
                  'assets/tiger.png',
                  width: 26,
                  height: 26,
                  errorBuilder: (context, error, stackTrace) => Icon(
                    Icons.pets_rounded,
                    color: _primaryColor,
                    size: 20,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 10),
            Text(
              t?.practiceGames ?? 'Practice Games',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: _textColor,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              t?.improveSkills ?? 'Improve your ${widget.selectedLanguage} skills',
              style: TextStyle(
                fontSize: 15,
                color: _textMutedColor,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 32),

            // Word Matching Game Card
            _buildPracticeCard(
              icon: Icons.gamepad_rounded,
              title: 'Word Matching Game',
              description: 'Match words you learned from the chatbot',
              color: const Color(0xFF8B5CF6), // Modern Purple
              onTap: _openWordMatchingGame,
            ),

            const SizedBox(height: 16),

            // Letter Writing Card
            _buildPracticeCard(
              icon: Icons.edit_note_rounded,
              title: t?.letterWriting ?? 'Letter Writing Practice',
              description: t?.letterWritingDesc ?? 'Practice writing ${widget.selectedLanguage} letters by hand',
              color: const Color(0xFFF97316), // Modern Orange
              onTap: _openLetterSelection,
            ),

            const SizedBox(height: 16),

            // Speaking Practice Card
            _buildPracticeCard(
              icon: Icons.record_voice_over_rounded,
              title: t?.speakingPractice ?? 'Speaking Practice',
              description: t?.speakingDesc ?? 'Practice pronunciation with voice recognition',
              color: _primaryColor, // Emerald
              onTap: () => _showComingSoonSnackBar(t?.comingSoon ?? 'Coming Soon! 🚀'),
            ),

            const SizedBox(height: 16),

            // Vocabulary Quiz Card
            _buildPracticeCard(
              icon: Icons.quiz_rounded,
              title: t?.vocabularyQuiz ?? 'Vocabulary Quiz',
              description: t?.vocabularyDesc ?? 'Test your vocabulary with fun quizzes',
              color: const Color(0xFF3B82F6), // Modern Blue
              onTap: () => _showComingSoonSnackBar(t?.comingSoon ?? 'Coming Soon! 🚀'),
            ),

            const SizedBox(height: 16),

            // Daily Challenges Card
            _buildPracticeCard(
              icon: Icons.emoji_events_rounded,
              title: t?.dailyChallenges ?? 'Daily Challenges',
              description: t?.challengesDesc ?? 'Complete daily tasks to earn XP',
              color: const Color(0xFFF59E0B), // Modern Amber
              onTap: () => _showComingSoonSnackBar(t?.comingSoon ?? 'Coming Soon! 🚀'),
            ),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildPracticeCard({
    required IconData icon,
    required String title,
    required String description,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: _surfaceColor,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.08), // Colored shadow matching the icon
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
          border: Border.all(color: color.withOpacity(0.1), width: 1.5),
        ),
        child: Row(
          children: [
            // Modern Icon Container
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(width: 16),

            // Text Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: _textColor,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: TextStyle(
                      fontSize: 13,
                      color: _textMutedColor,
                      height: 1.4,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),

            // Trailing Chevron
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: _backgroundColor,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.chevron_right_rounded,
                color: color.withOpacity(0.5),
                size: 20,
              ),
            ),
          ],
        ),
      ),
    );
  }
}