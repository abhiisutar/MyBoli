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

class _DuolingoExerciseState extends State<DuolingoExercise> with TickerProviderStateMixin {
  final WordService _wordService = WordService();
  late FlutterTts _flutterTts;

  // Modern Color Theme
  final Color _primaryColor = const Color(0xFF059669); // Emerald 600
  final Color _backgroundColor = const Color(0xFFF8FAFC); // Slate 50
  final Color _surfaceColor = Colors.white;
  final Color _textColor = const Color(0xFF0F172A); // Slate 900
  final Color _textMutedColor = const Color(0xFF64748B); // Slate 500

  String? _selectedAnswer;
  bool _showResult = false;
  bool _isCorrect = false;
  bool _isPlaying = false;
  bool _showConfirmationBar = false;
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
  late Animation<double> _shakeAnimation;

  late AnimationController _celebrationController;
  late Animation<double> _celebrationAnimation;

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
    // Shake Animation for Wrong Answers
    _shakeController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );
    _shakeAnimation = Tween<double>(begin: 0, end: 8).animate(
      CurvedAnimation(parent: _shakeController, curve: Curves.elasticIn),
    );

    // Pop/Scale Animation for Correct Answers
    _celebrationController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _celebrationAnimation = Tween<double>(begin: 1.0, end: 1.05).animate(
      CurvedAnimation(parent: _celebrationController, curve: Curves.elasticOut),
    );

    // Bottom Bar Slide Animation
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
      Future.delayed(const Duration(milliseconds: 1200), () {
        if (mounted) widget.onComplete();
      });
    } else {
      _shakeController.forward();
      widget.onWrong();
      Future.delayed(const Duration(milliseconds: 500), () {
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
    _celebrationController.reset();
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
      return Scaffold(
        backgroundColor: _backgroundColor,
        body: Center(child: CircularProgressIndicator(color: _primaryColor)),
      );
    }

    return Scaffold(
      backgroundColor: _backgroundColor,
      body: Stack(
        children: [
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Modern Progress Bar
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: 0.5, // You can make this dynamic if tracked
                      backgroundColor: Colors.grey.shade200,
                      valueColor: AlwaysStoppedAnimation<Color>(_primaryColor),
                      minHeight: 8,
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Single Image Card
                  if (_imagePath.isNotEmpty)
                    Container(
                      width: double.infinity,
                      height: 180,
                      margin: const EdgeInsets.only(bottom: 24),
                      decoration: BoxDecoration(
                        color: _surfaceColor,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.04),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: Image.asset(
                          _imagePath,
                          width: double.infinity,
                          height: 180,
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) => Center(
                            child: Icon(Icons.image_not_supported_rounded, size: 50, color: Colors.grey.shade300),
                          ),
                        ),
                      ),
                    ),

                  // Multiple Images Card
                  if (_multipleImages.isNotEmpty)
                    Container(
                      width: double.infinity,
                      height: 140,
                      margin: const EdgeInsets.only(bottom: 24),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: _multipleImages.map((img) {
                          return Container(
                            width: 120,
                            height: 120,
                            margin: const EdgeInsets.symmetric(horizontal: 8),
                            decoration: BoxDecoration(
                              color: _surfaceColor,
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.04),
                                  blurRadius: 16,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(24),
                              child: Image.asset(
                                img,
                                width: 120,
                                height: 120,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) => Icon(
                                  Icons.image_not_supported_rounded,
                                  size: 40,
                                  color: Colors.grey.shade300,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),

                  // Question Text Card
                  if (_questionWord.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                      margin: const EdgeInsets.only(bottom: 24),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [_primaryColor, const Color(0xFF047857)],
                        ),
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: _primaryColor.withOpacity(0.3),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(
                          _questionWord,
                          style: const TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: -0.5,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),

                  // Prompt text
                  Text(
                    widget.exercise.question,
                    style: TextStyle(
                      fontSize: 16,
                      color: _textMutedColor,
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: 24),

                  // Options Grid
                  Expanded(
                    child: GridView.builder(
                      physics: const BouncingScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        childAspectRatio: 1.2, // Slightly taller for modern look
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                      ),
                      itemCount: _options.length,
                      itemBuilder: (context, index) {
                        final option = _options[index];
                        final isSelected = _selectedIndex == index;
                        final isCorrectOption = _optionIds[index] == widget.exercise.correctAnswer;

                        // Determine colors based on state
                        Color bgColor = _surfaceColor;
                        Color borderColor = Colors.grey.shade200;
                        Color fontColor = _textColor;

                        if (_showResult && isSelected) {
                          bgColor = isCorrectOption ? Colors.green.shade50 : Colors.red.shade50;
                          borderColor = isCorrectOption ? Colors.green.shade400 : Colors.red.shade400;
                          fontColor = isCorrectOption ? Colors.green.shade800 : Colors.red.shade800;
                        } else if (_showConfirmationBar && isSelected) {
                          bgColor = _primaryColor.withOpacity(0.05);
                          borderColor = _primaryColor;
                          fontColor = _primaryColor;
                        }

                        return AnimatedBuilder(
                          animation: Listenable.merge([_shakeController, _celebrationController]),
                          builder: (context, child) {
                            double offsetX = 0;
                            double scale = 1.0;

                            if (_showResult && isSelected) {
                              if (!isCorrectOption) offsetX = _shakeAnimation.value;
                              if (isCorrectOption) scale = _celebrationAnimation.value;
                            }

                            return Transform.translate(
                              offset: Offset(offsetX, 0),
                              child: Transform.scale(
                                scale: scale,
                                child: GestureDetector(
                                  onTap: (_showResult || _selectedAnswer != null)
                                      ? null
                                      : () => _showConfirmationBarMethod(index, option),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    decoration: BoxDecoration(
                                      color: bgColor,
                                      borderRadius: BorderRadius.circular(24),
                                      border: Border.all(color: borderColor, width: isSelected ? 2 : 1.5),
                                      boxShadow: [
                                        if (isSelected && !_showResult)
                                          BoxShadow(
                                            color: _primaryColor.withOpacity(0.15),
                                            blurRadius: 12,
                                            offset: const Offset(0, 4),
                                          )
                                        else if (!isSelected && !_showResult)
                                          BoxShadow(
                                            color: Colors.black.withOpacity(0.02),
                                            blurRadius: 8,
                                            offset: const Offset(0, 4),
                                          )
                                      ],
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        // Audio Button
                                        GestureDetector(
                                          onTap: () => _playAudio(option),
                                          child: Container(
                                            padding: const EdgeInsets.all(10),
                                            decoration: BoxDecoration(
                                              color: isSelected && _showResult
                                                  ? fontColor.withOpacity(0.1)
                                                  : _primaryColor.withOpacity(0.1),
                                              shape: BoxShape.circle,
                                            ),
                                            child: Icon(
                                              _isPlaying ? Icons.stop_rounded : Icons.volume_up_rounded,
                                              color: isSelected && _showResult ? fontColor : _primaryColor,
                                              size: 20,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        // Text Label
                                        Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 12),
                                          child: Text(
                                            option,
                                            style: TextStyle(
                                              color: fontColor,
                                              fontSize: 15,
                                              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                                            ),
                                            textAlign: TextAlign.center,
                                          ),
                                        ),
                                        // Status Icon
                                        if (_showResult && isSelected)
                                          Padding(
                                            padding: const EdgeInsets.only(top: 8),
                                            child: Icon(
                                              isCorrectOption ? Icons.check_circle_rounded : Icons.cancel_rounded,
                                              color: fontColor,
                                              size: 22,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),

                  // Result Actions (Try Again / Continue)
                  if (_showResult && _isCorrect)
                    Container(
                      margin: const EdgeInsets.only(top: 16),
                      height: 56,
                      child: ElevatedButton(
                        onPressed: widget.onComplete,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green.shade600,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        child: const Text('CONTINUE', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1)),
                      ),
                    ),

                  if (_showResult && !_isCorrect)
                    Container(
                      margin: const EdgeInsets.only(top: 16),
                      height: 56,
                      child: ElevatedButton(
                        onPressed: _resetQuiz,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red.shade50,
                          foregroundColor: Colors.red.shade700,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(color: Colors.red.shade200, width: 2),
                          ),
                        ),
                        child: const Text('TRY AGAIN', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1)),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Sliding Confirmation Bar
          if (_showConfirmationBar)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: SlideTransition(
                position: _bottomBarAnimation,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 32), // Extra bottom padding for safe area
                  decoration: BoxDecoration(
                    color: _surfaceColor,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 24,
                        offset: const Offset(0, -8),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _pendingAnswer,
                              style: TextStyle(
                                color: _textColor,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Is this correct?',
                              style: TextStyle(
                                color: _textMutedColor,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      TextButton(
                        onPressed: _cancelConfirmation,
                        style: TextButton.styleFrom(
                          foregroundColor: _textMutedColor,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        ),
                        child: const Text('No', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: _confirmAnswer,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _primaryColor,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        child: const Text('Yes', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}