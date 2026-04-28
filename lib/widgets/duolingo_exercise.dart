import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../models/exercise_model.dart';
import '../services/word_service.dart';
import '../../l10n/app_localizations.dart';

class DuolingoExercise extends StatefulWidget {
  final Exercise exercise;
  final String languageCode;
  final String appLanguage;
  final VoidCallback onCorrect;
  final VoidCallback onWrong;
  final VoidCallback onComplete;

  const DuolingoExercise({
    super.key,
    required this.exercise,
    required this.languageCode,
    required this.appLanguage,
    required this.onCorrect,
    required this.onWrong,
    required this.onComplete,
  });

  @override
  State<DuolingoExercise> createState() => _DuolingoExerciseState();
}

class _DuolingoExerciseState extends State<DuolingoExercise>
    with TickerProviderStateMixin {
  final WordService _wordService = WordService();
  late FlutterTts _flutterTts;

  String? _selectedAnswer;
  bool _showResult = false;
  bool _isCorrect = false;
  bool _isPlaying = false;
  bool _showConfirmationBar = false;  // ✅ Renamed to avoid conflict
  String _pendingAnswer = "";
  int _selectedIndex = -1;

  String _questionWord = "";
  String _correctMeaning = "";
  List<String> _options = [];
  List<String> _optionIds = [];
  String _imagePath = "";
  List<String> _multipleImages = [];

  bool _isLoading = true;

  late AnimationController _shakeController;
  late AnimationController _celebrationController;
  late AnimationController _bottomBarController;
  late Animation<Offset> _bottomBarAnimation;

  @override
  void initState() {
    super.initState();
    _initTts();
    _initAnimations();
    _loadContent();
  }

  void _initAnimations() {
    _shakeController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );
    _celebrationController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _bottomBarController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _bottomBarAnimation = Tween<Offset>(
      begin: const Offset(0, 1),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _bottomBarController,
      curve: Curves.easeOutCubic,
    ));
  }

  Future<void> _initTts() async {
    _flutterTts = FlutterTts();
    await _flutterTts.setVolume(1.0);
    await _flutterTts.setSpeechRate(0.45);
    await _flutterTts.setPitch(1.0);

    final Map<String, String> ttsLanguages = {
      'hi': 'hi-IN', 'mr': 'hi-IN', 'ta': 'ta-IN', 'te': 'te-IN',
      'kn': 'kn-IN', 'ml': 'ml-IN', 'bn': 'bn-IN', 'gu': 'gu-IN',
      'pa': 'pa-IN', 'or': 'or-IN', 'en': 'en-US',
    };
    final ttsLang = ttsLanguages[widget.languageCode] ?? 'en-US';
    await _flutterTts.setLanguage(ttsLang);

    _flutterTts.setCompletionHandler(() {
      if (mounted) setState(() => _isPlaying = false);
    });
  }

  Future<void> _playAudio(String text) async {
    if (_isPlaying) {
      await _flutterTts.stop();
      setState(() => _isPlaying = false);
      return;
    }
    setState(() => _isPlaying = true);
    await _flutterTts.speak(text);
  }

  Future<void> _loadContent() async {
    setState(() => _isLoading = true);

    final wordId = widget.exercise.wordId;
    final sentenceId = widget.exercise.sentenceId;
    final isImageSelect = widget.exercise.type == ExerciseType.imageSelect;

    if (isImageSelect && wordId != null && wordId.isNotEmpty) {
      _imagePath = 'assets/images/$wordId.png';
      _questionWord = "";
    } else if (sentenceId != null && sentenceId.isNotEmpty) {
      final sentence = await _wordService.getSentence(sentenceId);
      if (sentence != null) {
        final translation = sentence.translations[widget.languageCode];
        _questionWord = translation?.text ?? sentenceId;
        _multipleImages = sentence.images.map((img) => 'assets/images/$img').toList();
      }
    } else if (wordId != null && wordId.isNotEmpty) {
      final word = await _wordService.getWord(wordId);
      if (word != null) {
        final translation = word.translations[widget.languageCode];
        _questionWord = translation?.text ?? wordId;
        _imagePath = 'assets/images/$wordId.png';
      }
    }

    if (sentenceId != null && sentenceId.isNotEmpty) {
      final sentence = await _wordService.getSentence(sentenceId);
      if (sentence != null) {
        final translation = sentence.translations[widget.languageCode];
        _correctMeaning = translation?.text ?? sentenceId;
      }
    } else if (wordId != null && wordId.isNotEmpty) {
      final word = await _wordService.getWord(wordId);
      if (word != null) {
        final translation = word.translations[widget.languageCode];
        _correctMeaning = translation?.text ?? wordId;
      }
    }

    _options = [];
    _optionIds = [];
    for (var option in widget.exercise.options) {
      String displayText = option;
      String originalId = option;

      final sentence = await _wordService.getSentence(option);
      if (sentence != null) {
        final translation = sentence.translations[widget.languageCode];
        displayText = translation?.text ?? option;
        originalId = option;
      } else {
        final word = await _wordService.getWord(option);
        if (word != null) {
          final translation = word.translations[widget.languageCode];
          displayText = translation?.text ?? option;
          originalId = option;
        }
      }
      _options.add(displayText);
      _optionIds.add(originalId);
    }

    setState(() => _isLoading = false);
  }

  void _showConfirmationBarMethod(int index, String answerText) {
    setState(() {
      _selectedIndex = index;
      _pendingAnswer = answerText;
      _showConfirmationBar = true;
    });
    _bottomBarController.forward();
  }

  void _confirmAnswer() {
    final selectedOptionId = _optionIds[_selectedIndex];
    final isAnswerCorrect = selectedOptionId == widget.exercise.correctAnswer;

    _bottomBarController.reverse();
    setState(() {
      _showConfirmationBar = false;
      _selectedAnswer = _pendingAnswer;
      _isCorrect = isAnswerCorrect;
      _showResult = true;
    });

    if (isAnswerCorrect) {
      _celebrationController.forward();
      widget.onCorrect();
      Future.delayed(const Duration(milliseconds: 800), () {
        if (mounted) widget.onComplete();
      });
    } else {
      _shakeController.forward();
      widget.onWrong();
      Future.delayed(const Duration(milliseconds: 400), () {
        _shakeController.reset();
      });
    }
  }

  void _cancelConfirmation() {
    _bottomBarController.reverse();
    setState(() {
      _showConfirmationBar = false;
      _pendingAnswer = "";
      _selectedIndex = -1;
    });
  }

  void _resetQuiz() {
    setState(() {
      _selectedAnswer = null;
      _showResult = false;
      _isCorrect = false;
      _selectedIndex = -1;
    });
  }

  @override
  void dispose() {
    _flutterTts.stop();
    _shakeController.dispose();
    _celebrationController.dispose();
    _bottomBarController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.orange),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF0A0F0D),
      body: Stack(
        children: [
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LinearProgressIndicator(
                    value: 0.5,
                    backgroundColor: Colors.grey.shade800,
                    color: Colors.orange,
                    minHeight: 4,
                  ),
                  const SizedBox(height: 20),

                  if (_imagePath.isNotEmpty)
                    Container(
                      width: double.infinity,
                      height: 200,
                      margin: const EdgeInsets.only(bottom: 20),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A2A30),
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.orange.withOpacity(0.2),
                            blurRadius: 20,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: Image.asset(
                          _imagePath,
                          width: double.infinity,
                          height: 200,
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) => Center(
                            child: Icon(Icons.image_not_supported, size: 50, color: Colors.grey),
                          ),
                        ),
                      ),
                    ),

                  if (_multipleImages.isNotEmpty)
                    Container(
                      width: double.infinity,
                      height: 200,
                      margin: const EdgeInsets.only(bottom: 20),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: _multipleImages.map((img) {
                          return Container(
                            width: 120,
                            height: 120,
                            margin: const EdgeInsets.symmetric(horizontal: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1A2A30),
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.orange.withOpacity(0.2),
                                  blurRadius: 10,
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(20),
                              child: Image.asset(
                                img,
                                width: 120,
                                height: 120,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) => Icon(
                                  Icons.image_not_supported,
                                  size: 40,
                                  color: Colors.grey,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),

                  if (_questionWord.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.all(20),
                      margin: const EdgeInsets.only(bottom: 20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.orange.shade800, Colors.orange.shade600],
                        ),
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.orange.withOpacity(0.3),
                            blurRadius: 20,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(
                          _questionWord,
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),

                  const SizedBox(height: 16),

                  Text(
                    widget.exercise.question,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Colors.grey,
                      letterSpacing: 1,
                    ),
                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: 24),

                  Expanded(
                    child: GridView.builder(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        childAspectRatio: 1.5,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                      ),
                      itemCount: _options.length,
                      itemBuilder: (context, index) {
                        final option = _options[index];
                        final isSelected = _selectedIndex == index;
                        final isCorrectOption = _optionIds[index] == widget.exercise.correctAnswer;

                        return GestureDetector(
                          onTap: (_showResult || _selectedAnswer != null)
                              ? null
                              : () {
                            _showConfirmationBarMethod(index, option);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            decoration: BoxDecoration(
                              gradient: _showResult && isSelected
                                  ? (isCorrectOption
                                  ? const LinearGradient(
                                colors: [Colors.green, Colors.green],
                              )
                                  : const LinearGradient(
                                colors: [Colors.red, Colors.red],
                              ))
                                  : const LinearGradient(
                                colors: [Color(0xFF1A2A30), Color(0xFF1E2E35)],
                              ),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: _showResult && isSelected
                                    ? (isCorrectOption ? Colors.green : Colors.red)
                                    : Colors.orange.withOpacity(0.3),
                                width: 1,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: (_showResult && isSelected && isCorrectOption)
                                      ? Colors.green.withOpacity(0.3)
                                      : Colors.black.withOpacity(0.2),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                GestureDetector(
                                  onTap: () => _playAudio(option),
                                  child: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.orange.withOpacity(0.2),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      _isPlaying ? Icons.stop : Icons.volume_up,
                                      color: Colors.orange,
                                      size: 20,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 8),
                                  child: Text(
                                    option,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                if (_showResult && isSelected && isCorrectOption)
                                  const Padding(
                                    padding: EdgeInsets.only(top: 8),
                                    child: Icon(Icons.check_circle, color: Colors.white, size: 20),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 16),

                  if (_showResult && _isCorrect)
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: widget.onComplete,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(30),
                          ),
                        ),
                        child: const Text(
                          'CONTINUE ➡',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),

                  if (_showResult && !_isCorrect)
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _resetQuiz,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(30),
                          ),
                        ),
                        child: const Text(
                          'TRY AGAIN 🔄',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          if (_showConfirmationBar)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: SlideTransition(
                position: _bottomBarAnimation,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1A2A30),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.3),
                        blurRadius: 10,
                        offset: const Offset(0, -2),
                      ),
                    ],
                  ),
                  child: SafeArea(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _pendingAnswer,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Is this correct?',
                                style: TextStyle(
                                  color: Colors.grey.shade400,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        TextButton(
                          onPressed: _cancelConfirmation,
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.grey,
                          ),
                          child: const Text('No', style: TextStyle(fontSize: 14)),
                        ),
                        ElevatedButton(
                          onPressed: _confirmAnswer,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30),
                            ),
                          ),
                          child: const Text('Yes', style: TextStyle(fontSize: 14)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}