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
          onGameComplete: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('🎉 Great job! Keep practicing!'),
                backgroundColor: Colors.green,
                duration: Duration(seconds: 2),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFF131F24),
      appBar: AppBar(
        scrolledUnderElevation: 0,
        backgroundColor: Colors.transparent,
        title: Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Image.asset(
                'assets/mybolifont.png',
                width: 100,
                errorBuilder: (context, error, stackTrace) => const Text('MyBoli', style: TextStyle(color: Colors.white, fontSize: 18)),
              ),
              Image.asset(
                'assets/tiger.png',
                width: 40,
                height: 40,
                errorBuilder: (context, error, stackTrace) => const Icon(Icons.pets, color: Colors.white, size: 32),
              ),
              const SizedBox(width: 100),
            ],
          ),
        ),
        centerTitle: true,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF131F24), Color(0xFF1A2A30)],
          ),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 10),
              Text(
                t?.practiceGames ?? 'Practice Games',
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
              ),
              const SizedBox(height: 4),
              Text(
                t?.improveSkills ?? 'Improve your ${widget.selectedLanguage} skills',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade400),
              ),
              const SizedBox(height: 24),

              // Word Matching Game Card
              _buildPracticeCard(
                icon: Icons.gamepad,
                title: 'Word Matching Game',
                description: 'Match words you learned from the chatbot',
                color: Colors.purple,
                onTap: _openWordMatchingGame,
              ),

              const SizedBox(height: 12),

              // Letter Writing Card
              _buildPracticeCard(
                icon: Icons.edit_note,
                title: t?.letterWriting ?? 'Letter Writing Practice',
                description: t?.letterWritingDesc ?? 'Practice writing ${widget.selectedLanguage} letters by hand',
                color: Colors.orange,
                onTap: _openLetterSelection,
              ),

              const SizedBox(height: 12),

              // Speaking Practice Card
              _buildPracticeCard(
                icon: Icons.record_voice_over,
                title: t?.speakingPractice ?? 'Speaking Practice',
                description: t?.speakingDesc ?? 'Practice pronunciation with voice recognition',
                color: Colors.green,
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(t?.comingSoon ?? 'Coming Soon! 🚀'), backgroundColor: Colors.orange),
                  );
                },
              ),

              const SizedBox(height: 12),

              // Vocabulary Quiz Card
              _buildPracticeCard(
                icon: Icons.quiz,
                title: t?.vocabularyQuiz ?? 'Vocabulary Quiz',
                description: t?.vocabularyDesc ?? 'Test your vocabulary with fun quizzes',
                color: Colors.blue,
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(t?.comingSoon ?? 'Coming Soon! 🚀'), backgroundColor: Colors.orange),
                  );
                },
              ),

              const SizedBox(height: 12),

              // Daily Challenges Card
              _buildPracticeCard(
                icon: Icons.emoji_events,
                title: t?.dailyChallenges ?? 'Daily Challenges',
                description: t?.challengesDesc ?? 'Complete daily tasks to earn XP',
                color: Colors.amber,
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(t?.comingSoon ?? 'Coming Soon! 🚀'), backgroundColor: Colors.orange),
                  );
                },
              ),

              const SizedBox(height: 20),
            ],
          ),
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
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF1A2A30),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white)),
                  const SizedBox(height: 2),
                  Text(description, style: TextStyle(fontSize: 12, color: Colors.grey.shade500), maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.grey, size: 20),
          ],
        ),
      ),
    );
  }
}