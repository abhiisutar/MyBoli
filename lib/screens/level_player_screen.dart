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
  final Function(int stars) onLevelComplete;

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

  // Modern Color Theme
  final Color _primaryColor = const Color(0xFF059669); // Emerald 600
  final Color _backgroundColor = const Color(0xFFF8FAFC); // Slate 50
  final Color _surfaceColor = Colors.white;
  final Color _textColor = const Color(0xFF0F172A); // Slate 900
  final Color _textMutedColor = const Color(0xFF64748B); // Slate 500

  List<Map<String, dynamic>> _exercises = [];
  bool _loading = true;
  int _currentExerciseIndex = 0;
  String? _error;
  bool _showCompletionScreen = false;

  int _remainingHearts = 5;
  int _totalAttempts = 0;
  int _mistakesCount = 0;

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
      final exercises = await _service.getExercisesForLevel(
          widget.lessonId,
          widget.levelId
      );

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
        setState(() {
          _error = "No exercises found for this level";
          _loading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = "Failed to load exercises: ${e.toString().split(']').last}";
        _loading = false;
      });
    }
  }

  int _calculateStars() {
    if (_mistakesCount == 0) return 3;
    if (_mistakesCount <= 2) return 2;
    return 1;
  }

  Future<void> _onCorrectAnswer() async {
    await _playCorrectSound();
    await _progressService.addXP(widget.languageCode, 5);
  }

  Future<void> _onWrongAnswer() async {
    await _playWrongSound();
    _totalAttempts++;
    _mistakesCount++;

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
        backgroundColor: _surfaceColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('No Hearts Left!', style: TextStyle(color: _textColor, fontWeight: FontWeight.bold)),
        content: Text(
          'You have run out of hearts. Come back later when your hearts refill!',
          style: TextStyle(color: _textMutedColor, fontSize: 15),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context); // Close dialog
              Navigator.pop(context); // Exit level
            },
            child: const Text('Exit', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 16)),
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
    widget.onLevelComplete(starsEarned);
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
      default: return t?.goToNextLevel ?? 'Continue';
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

    // --- COMPLETION SCREEN ---
    if (_showCompletionScreen) {
      final starsEarned = _calculateStars();

      return Scaffold(
        backgroundColor: _backgroundColor,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Trophy/Award Icon
                Container(
                  width: 140,
                  height: 140,
                  decoration: BoxDecoration(
                      color: Colors.amber.withOpacity(0.15),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(color: Colors.amber.withOpacity(0.2), blurRadius: 24, offset: const Offset(0, 8)),
                      ]
                  ),
                  child: const Center(child: Icon(Icons.emoji_events_rounded, size: 80, color: Colors.amber)),
                ),
                const SizedBox(height: 32),

                Text(
                    _getCompletionTitle(),
                    style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: _textColor, letterSpacing: -0.5),
                    textAlign: TextAlign.center
                ),
                const SizedBox(height: 16),

                // Stars display
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(3, (index) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Icon(
                        index < starsEarned ? Icons.star_rounded : Icons.star_outline_rounded,
                        color: Colors.amber,
                        size: 48,
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 16),

                Text(
                    _getCompletionMessage(),
                    style: TextStyle(fontSize: 16, color: _textMutedColor, fontWeight: FontWeight.w500, height: 1.4),
                    textAlign: TextAlign.center
                ),
                const SizedBox(height: 40),

                // Stats Card
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                      color: _surfaceColor,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.grey.shade200, width: 2),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 16, offset: const Offset(0, 8))
                      ]
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      Column(
                          children: [
                            Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(color: _primaryColor.withOpacity(0.1), shape: BoxShape.circle),
                                child: Icon(Icons.school_rounded, color: _primaryColor, size: 28)
                            ),
                            const SizedBox(height: 12),
                            Text('${_exercises.length}', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: _textColor)),
                            Text(t?.exercises ?? 'Exercises', style: TextStyle(color: _textMutedColor, fontSize: 13, fontWeight: FontWeight.w600))
                          ]
                      ),
                      Column(
                          children: [
                            Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(color: Colors.amber.withOpacity(0.15), shape: BoxShape.circle),
                                child: const Icon(Icons.star_rounded, color: Colors.amber, size: 28)
                            ),
                            const SizedBox(height: 12),
                            Text('$starsEarned', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: _textColor)),
                            Text('Stars', style: TextStyle(color: _textMutedColor, fontSize: 13, fontWeight: FontWeight.w600))
                          ]
                      ),
                      Column(
                          children: [
                            Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(color: Colors.blue.withOpacity(0.1), shape: BoxShape.circle),
                                child: Icon(Icons.bolt_rounded, color: Colors.blue.shade600, size: 28)
                            ),
                            const SizedBox(height: 12),
                            Text('${(_exercises.length * 5) + 20}', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: _textColor)),
                            Text(t?.xpEarned ?? 'XP Earned', style: TextStyle(color: _textMutedColor, fontSize: 13, fontWeight: FontWeight.w600))
                          ]
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 48),

                SizedBox(
                  width: double.infinity,
                  height: 60,
                  child: ElevatedButton(
                    onPressed: _completeLevel,
                    style: ElevatedButton.styleFrom(
                        backgroundColor: _primaryColor,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))
                    ),
                    child: Text(
                        _getContinueButtonText(),
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, letterSpacing: 0.5)
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // --- LOADING SCREEN ---
    if (_loading) {
      return Scaffold(
        backgroundColor: _backgroundColor,
        appBar: AppBar(
          title: Text(widget.levelTitle, style: TextStyle(color: _textColor, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
          backgroundColor: _surfaceColor,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 2,
          iconTheme: IconThemeData(color: _textColor),
          centerTitle: true,
        ),
        body: Center(child: CircularProgressIndicator(color: _primaryColor)),
      );
    }

    // --- ERROR SCREEN ---
    if (_error != null) {
      return Scaffold(
        backgroundColor: _backgroundColor,
        appBar: AppBar(
          title: Text(widget.levelTitle, style: TextStyle(color: _textColor, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
          backgroundColor: _surfaceColor,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 2,
          iconTheme: IconThemeData(color: _textColor),
          centerTitle: true,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.error_outline_rounded, size: 72, color: Colors.red.shade400),
                const SizedBox(height: 20),
                Text(
                    _error!,
                    style: TextStyle(color: _textColor, fontSize: 16, fontWeight: FontWeight.w600),
                    textAlign: TextAlign.center
                ),
                const SizedBox(height: 32),
                ElevatedButton(
                    onPressed: _loadExercises,
                    style: ElevatedButton.styleFrom(
                        backgroundColor: _primaryColor,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14)
                    ),
                    child: Text(t?.retry ?? 'Retry', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))
                ),
              ],
            ),
          ),
        ),
      );
    }

    // --- EMPTY SCREEN ---
    if (_exercises.isEmpty) {
      return Scaffold(
        backgroundColor: _backgroundColor,
        appBar: AppBar(
          title: Text(widget.levelTitle, style: TextStyle(color: _textColor, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
          backgroundColor: _surfaceColor,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          iconTheme: IconThemeData(color: _textColor),
          centerTitle: true,
        ),
        body: Center(
            child: Text(
                t?.noExercisesFound ?? 'No exercises found',
                style: TextStyle(color: _textMutedColor, fontSize: 16, fontWeight: FontWeight.w600)
            )
        ),
      );
    }

    // --- EXERCISE ACTIVE SCREEN ---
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
      backgroundColor: _backgroundColor,
      appBar: AppBar(
        surfaceTintColor: Colors.transparent,
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                '${widget.levelTitle} - ${(_currentExerciseIndex + 1).toString().padLeft(2, '0')}/$totalExercises',
                style: TextStyle(color: _textColor, fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: -0.5),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            // Modern Hearts Pill
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.red.shade100, width: 1.5),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                      _remainingHearts > 0 ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      color: Colors.red.shade600,
                      size: 18
                  ),
                  const SizedBox(width: 4),
                  Text(
                      '$_remainingHearts',
                      style: TextStyle(color: Colors.red.shade700, fontSize: 14, fontWeight: FontWeight.bold)
                  ),
                ],
              ),
            ),
          ],
        ),
        backgroundColor: _surfaceColor,
        elevation: 0,
        scrolledUnderElevation: 2,
        shadowColor: Colors.black.withOpacity(0.1),
        iconTheme: IconThemeData(color: _textColor),
      ),
      body: Column(
        children: [
          // Modern Progress Bar
          Container(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            color: _surfaceColor,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress.clamp(0.0, 1.0),
                backgroundColor: Colors.grey.shade200,
                valueColor: AlwaysStoppedAnimation<Color>(_primaryColor),
                minHeight: 8,
              ),
            ),
          ),
          // Exercise View
          Expanded(child: exerciseWidget),
        ],
      ),
    );
  }
}