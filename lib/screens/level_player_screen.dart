import 'package:flutter/material.dart';
import '../services/lesson_service.dart';
import '../services/progress_service.dart';
import 'exercise_screen.dart';
import '../../l10n/app_localizations.dart';
import '../widgets/duolingo_exercise.dart';
import '../models/exercise_model.dart';
import 'package:audioplayers/audioplayers.dart';

class LevelPlayerScreen extends StatefulWidget {
  final String lessonId;
  final String levelId;
  final String levelTitle;
  final String languageCode;
  final String learningLanguage;
  final String appLanguage;
  final Function(int stars) onLevelComplete;  // Changed to pass stars

  const LevelPlayerScreen({
    super.key,
    required this.lessonId,
    required this.levelId,
    required this.levelTitle,
    required this.languageCode,
    required this.learningLanguage,
    required this.appLanguage,
    required this.onLevelComplete,
  });

  @override
  State<LevelPlayerScreen> createState() => _LevelPlayerScreenState();
}

class _LevelPlayerScreenState extends State<LevelPlayerScreen> {
  final LessonService _service = LessonService();
  final ProgressService _progressService = ProgressService();

  List<Map<String, dynamic>> _exercises = [];
  bool _loading = true;
  int _currentExerciseIndex = 0;
  String? _error;
  bool _showCompletionScreen = false;

  int _remainingHearts = 5;
  int _totalAttempts = 0;
  int _mistakesCount = 0;  // Track number of mistakes

  final AudioPlayer _correctSoundPlayer = AudioPlayer();
  final AudioPlayer _wrongSoundPlayer = AudioPlayer();

  Future<void> _playCorrectSound() async {
    try {
      await _correctSoundPlayer.play(AssetSource('sounds/correct.mp3'));
    } catch (e) {
      print("Correct sound error: $e");
    }
  }

  Future<void> _playWrongSound() async {
    try {
      await _wrongSoundPlayer.play(AssetSource('sounds/wrong.mp3'));
    } catch (e) {
      print("Wrong sound error: $e");
    }
  }

  @override
  void initState() {
    super.initState();
    _loadExercises();
    _loadHearts();
  }

  @override
  void didUpdateWidget(LevelPlayerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.appLanguage != widget.appLanguage) {
      setState(() {});
    }
  }

  Future<void> _loadHearts() async {
    final hearts = await _progressService.getHearts(widget.languageCode);
    if (mounted) {
      setState(() {
        _remainingHearts = hearts;
      });
    }
  }

  bool _isDuolingoExercise(Map<String, dynamic> exercise) {
    final type = exercise['type'] as String?;
    return type == 'word_match' ||
        type == 'image_select' ||
        type == 'multiple_choice' ||
        type == 'listening' ||
        type == 'sentence_match';
  }

  ExerciseType _getExerciseType(String type) {
    switch (type) {
      case 'word_match': return ExerciseType.wordMatch;
      case 'image_select': return ExerciseType.imageSelect;
      case 'multiple_choice': return ExerciseType.multipleChoice;
      case 'listening': return ExerciseType.listening;
      case 'sentence_match': return ExerciseType.sentenceMatch;
      default: return ExerciseType.multipleChoice;
    }
  }

  Future<void> _loadExercises() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      print("🔄 Loading exercises for: ${widget.lessonId} / ${widget.levelId}");

      final exercises = await _service.getExercisesForLevel(
          widget.lessonId,
          widget.levelId
      );

      print("📚 Exercises loaded: ${exercises.length}");

      exercises.sort((a, b) => (a['order'] ?? 0).compareTo(b['order'] ?? 0));

      setState(() {
        _exercises = exercises;
        _loading = false;
        _currentExerciseIndex = 0;
        _showCompletionScreen = false;
        _mistakesCount = 0;
        _totalAttempts = 0;
      });

      if (exercises.isEmpty) {
        print("⚠️ No exercises found for level: ${widget.levelId}");
        setState(() {
          _error = "No exercises found for this level";
          _loading = false;
        });
      }
    } catch (e) {
      print("❌ Error loading exercises: $e");
      setState(() {
        _error = "Failed to load exercises: $e";
        _loading = false;
      });
    }
  }

  int _calculateStars() {
    // Calculate stars based on performance
    // 3 stars: 0 mistakes, all correct on first try
    // 2 stars: 1-2 mistakes
    // 1 star: 3+ mistakes but passed
    // 0 stars: not completed (should not happen here)

    if (_mistakesCount == 0) {
      return 3;
    } else if (_mistakesCount <= 2) {
      return 2;
    } else {
      return 1;
    }
  }

  Future<void> _onCorrectAnswer() async {
    await _playCorrectSound();
    await _progressService.addXP(widget.languageCode, 5);
  }

  Future<void> _onWrongAnswer() async {
    await _playWrongSound();
    _totalAttempts++;
    _mistakesCount++;  // Increment mistakes count

    final used = await _progressService.useHeart(widget.languageCode);
    await _loadHearts();

    if (!used || _remainingHearts <= 0) {
      _showNoHeartsAndExit();
    } else {
      setState(() {});
    }
  }

  void _showNoHeartsAndExit() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A2A30),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('No Hearts Left!', style: TextStyle(color: Colors.white)),
        content: const Text(
          'You have run out of hearts. Come back later when hearts refill!',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: const Text('Exit', style: TextStyle(color: Colors.orange)),
          ),
        ],
      ),
    );
  }

  void _nextExercise() async {
    if (_currentExerciseIndex < _exercises.length - 1) {
      setState(() {
        _currentExerciseIndex++;
      });
    } else {
      // Calculate stars based on performance
      final starsEarned = _calculateStars();

      await _progressService.addXP(widget.languageCode, 20);
      await _progressService.completeLevel(
          widget.languageCode,
          widget.levelId,
          100,
          _totalAttempts + 1
      );

      setState(() {
        _showCompletionScreen = true;
      });
    }
  }

  void _completeLevel() {
    final starsEarned = _calculateStars();
    widget.onLevelComplete(starsEarned);  // Pass stars back to lessons page
    Navigator.pop(context);
  }

  String _getCompletionTitle() {
    final t = AppLocalizations.of(context);
    switch (widget.appLanguage) {
      case 'mr': return 'स्तर पूर्ण!';
      case 'hi': return 'स्तर पूरा!';
      case 'ta': return 'நிலை முடிந்தது!';
      case 'te': return 'స్థాయి పూర్తయింది!';
      case 'kn': return 'ಮಟ್ಟ ಪೂರ್ಣಗೊಂಡಿದೆ!';
      case 'ml': return 'ലെവൽ പൂർത്തിയായി!';
      case 'bn': return 'লেভেল সম্পূর্ণ!';
      case 'gu': return 'લેવલ પૂર્ણ!';
      case 'pa': return 'ਪੱਧਰ ਪੂਰਾ!';
      case 'or': return 'ସ୍ତର ସମ୍ପୂର୍ଣ୍ଣ!';
      default: return t?.levelComplete ?? 'Level Complete!';
    }
  }

  String _getCompletionMessage() {
    final starsEarned = _calculateStars();
    final starText = starsEarned == 3 ? 'Perfect! 🌟🌟🌟' :
    starsEarned == 2 ? 'Good job! 🌟🌟' : 'Well done! 🌟';

    final t = AppLocalizations.of(context);
    switch (widget.appLanguage) {
      case 'mr': return 'तुम्ही स्तर यशस्वीरित्या पूर्ण केला! $starText 🎉';
      case 'hi': return 'आपने स्तर सफलतापूर्वक पूरा कर लिया! $starText 🎉';
      case 'ta': return 'நிலையை வெற்றிகரமாக முடித்துவிட்டீர்கள்! $starText 🎉';
      case 'te': return 'మీరు స్థాయిని విజయవంతంగా పూర్తి చేశారు! $starText 🎉';
      case 'kn': return 'ನೀವು ಮಟ್ಟವನ್ನು ಯಶಸ್ವಿಯಾಗಿ ಪೂರ್ಣಗೊಳಿಸಿದ್ದೀರಿ! $starText 🎉';
      case 'ml': return 'നിങ്ങൾ ലെവൽ വിജയകരമായി പൂർത്തിയാക്കി! $starText 🎉';
      case 'bn': return 'আপনি সফলভাবে লেভেল সম্পূর্ণ করেছেন! $starText 🎉';
      case 'gu': return 'તમે સફળતાપૂર્વક લેવલ પૂર્ણ કર્યું! $starText 🎉';
      case 'pa': return 'ਤੁਸੀਂ ਸਫਲਤਾਪੂਰਵਕ ਪੱਧਰ ਪੂਰਾ ਕਰ ਲਿਆ ਹੈ! $starText 🎉';
      case 'or': return 'ଆପଣ ସଫଳତାର ସହିତ ସ୍ତର ସମ୍ପୂର୍ଣ୍ଣ କରିଛନ୍ତି! $starText 🎉';
      default: return 'You have successfully completed this level! $starText 🎉';
    }
  }

  String _getContinueButtonText() {
    final t = AppLocalizations.of(context);
    switch (widget.appLanguage) {
      case 'mr': return 'पुढील स्तरावर जा';
      case 'hi': return 'अगले स्तर पर जाएं';
      case 'ta': return 'அடுத்த நிலைக்குச் செல்லுங்கள்';
      case 'te': return 'తదుపరి స్థాయికి వెళ్ళండి';
      case 'kn': return 'ಮುಂದಿನ ಮಟ್ಟಕ್ಕೆ ಹೋಗಿ';
      case 'ml': return 'അടുത്ത ലെവലിലേക്ക് പോകുക';
      case 'bn': return 'পরবর্তী স্তরে যান';
      case 'gu': return 'આગલા સ્તર પર જાઓ';
      case 'pa': return 'ਅਗਲੇ ਪੱਧਰ ਤੇ ਜਾਓ';
      case 'or': return 'ପରବର୍ତ୍ତୀ ସ୍ତରକୁ ଯାଆନ୍ତୁ';
      default: return t?.goToNextLevel ?? 'Go to Next Level';
    }
  }

  @override
  void dispose() {
    _correctSoundPlayer.dispose();
    _wrongSoundPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);

    if (_showCompletionScreen) {
      final starsEarned = _calculateStars();

      return Scaffold(
        backgroundColor: const Color(0xFF0A0F0D),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.emoji_events, size: 70, color: Colors.amber),
                ),
                const SizedBox(height: 30),
                Text(_getCompletionTitle(), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white), textAlign: TextAlign.center),
                const SizedBox(height: 16),
                // Stars earned display
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(3, (index) {
                    return Icon(
                      index < starsEarned ? Icons.star : Icons.star_border,
                      color: Colors.amber,
                      size: 40,
                    );
                  }),
                ),
                const SizedBox(height: 16),
                Text(_getCompletionMessage(), style: const TextStyle(fontSize: 18, color: Colors.white70), textAlign: TextAlign.center),
                const SizedBox(height: 40),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(color: const Color(0xFF1A2A30), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.orange.withOpacity(0.3))),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      Column(children: [const Icon(Icons.school, color: Colors.orange, size: 30), const SizedBox(height: 8), Text('${_exercises.length}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)), Text(t?.exercises ?? 'Exercises', style: TextStyle(color: Colors.grey.shade400, fontSize: 12))]),
                      Column(children: [const Icon(Icons.star, color: Colors.amber, size: 30), const SizedBox(height: 8), Text('$starsEarned', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)), Text('Stars', style: TextStyle(color: Colors.grey.shade400, fontSize: 12))]),
                      Column(children: [const Icon(Icons.emoji_events, color: Colors.orange, size: 30), const SizedBox(height: 8), Text('${(_exercises.length * 5) + 20}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)), Text(t?.xpEarned ?? 'XP Earned', style: TextStyle(color: Colors.grey.shade400, fontSize: 12))]),
                    ],
                  ),
                ),
                const SizedBox(height: 40),
                SizedBox(
                  width: double.infinity,
                  height: 55,
                  child: ElevatedButton(
                    onPressed: _completeLevel,
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30))),
                    child: Text(_getContinueButtonText(), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_loading) {
      return Scaffold(
        backgroundColor: const Color(0xFF0A0F0D),
        appBar: AppBar(
          title: Text(widget.levelTitle, style: const TextStyle(color: Colors.white)),
          backgroundColor: const Color(0xFF1A2A30),
          leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white), onPressed: () => Navigator.pop(context)),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_error != null) {
      return Scaffold(
        backgroundColor: const Color(0xFF0A0F0D),
        appBar: AppBar(
          title: Text(widget.levelTitle, style: const TextStyle(color: Colors.white)),
          backgroundColor: const Color(0xFF1A2A30),
          leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white), onPressed: () => Navigator.pop(context)),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 60, color: Colors.red),
              const SizedBox(height: 16),
              Text(_error!, style: const TextStyle(color: Colors.white), textAlign: TextAlign.center),
              const SizedBox(height: 20),
              ElevatedButton(onPressed: _loadExercises, style: ElevatedButton.styleFrom(backgroundColor: Colors.orange), child: Text(t?.retry ?? 'Retry')),
            ],
          ),
        ),
      );
    }

    if (_exercises.isEmpty) {
      return Scaffold(
        backgroundColor: const Color(0xFF0A0F0D),
        appBar: AppBar(
          title: Text(widget.levelTitle, style: const TextStyle(color: Colors.white)),
          backgroundColor: const Color(0xFF1A2A30),
          leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white), onPressed: () => Navigator.pop(context)),
        ),
        body: Center(child: Text(t?.noExercisesFound ?? 'No exercises found', style: const TextStyle(color: Colors.white))),
      );
    }

    final currentExercise = _exercises[_currentExerciseIndex];
    final totalExercises = _exercises.length;
    final progress = (_currentExerciseIndex + 1) / totalExercises;

    Widget exerciseWidget;

    if (_isDuolingoExercise(currentExercise)) {
      final options = List<String>.from(currentExercise['options'] ?? []);

      final exercise = Exercise(
        id: currentExercise['id'],
        type: _getExerciseType(currentExercise['type']),
        question: currentExercise['question'] ?? '',
        wordId: currentExercise['wordId'],
        wordText: currentExercise['wordText'],
        imageUrl: currentExercise['imageUrl'],
        options: options,
        audioText: currentExercise['audioText'],
        sentenceId: currentExercise['sentenceId'],
        correctAnswer: currentExercise['correctAnswer'] ?? '',
      );

      exerciseWidget = DuolingoExercise(
        key: ValueKey('${_currentExerciseIndex}_${currentExercise['id']}'),
        exercise: exercise,
        languageCode: widget.languageCode,
        appLanguage: widget.appLanguage,
        onCorrect: _onCorrectAnswer,
        onWrong: _onWrongAnswer,
        onComplete: _nextExercise,
      );
    } else {
      exerciseWidget = ExerciseScreen(
        key: ValueKey('${_currentExerciseIndex}_${widget.appLanguage}'),
        exercise: currentExercise,
        languageCode: widget.languageCode,
        appLanguage: widget.appLanguage,
        onCorrect: _onCorrectAnswer,
        onWrong: _onWrongAnswer,
        onComplete: _nextExercise,
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF0A0F0D),
      appBar: AppBar(
        title: Row(
          children: [
            Expanded(
              child: Text(
                '${widget.levelTitle} - ${(_currentExerciseIndex + 1).toString().padLeft(2, '0')}/$totalExercises',
                style: const TextStyle(color: Colors.white, fontSize: 14),
              ),
            ),
            Row(
              children: [
                Icon(Icons.favorite, color: _remainingHearts > 0 ? Colors.red : Colors.grey, size: 18),
                const SizedBox(width: 4),
                Text('$_remainingHearts', style: const TextStyle(color: Colors.white, fontSize: 14)),
              ],
            ),
          ],
        ),
        backgroundColor: const Color(0xFF1A2A30),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Column(
        children: [
          LinearProgressIndicator(
            value: progress.clamp(0.0, 1.0),
            backgroundColor: Colors.grey.shade800,
            valueColor: const AlwaysStoppedAnimation<Color>(Colors.orange),
          ),
          Expanded(child: exerciseWidget),
        ],
      ),
    );
  }
}