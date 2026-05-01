import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:audioplayers/audioplayers.dart';
import '../services/word_service.dart';
import '../../l10n/app_localizations.dart';

class ExerciseScreen extends StatefulWidget {
  final Map<String, dynamic> exercise;
  final String languageCode;
  final String appLanguage;
  final VoidCallback onComplete;
  final VoidCallback? onCorrect;
  final VoidCallback? onWrong;

  const ExerciseScreen({
    super.key,
    required this.exercise,
    required this.languageCode,
    required this.appLanguage,
    required this.onComplete,
    this.onCorrect,
    this.onWrong,
  });

  @override
  State<ExerciseScreen> createState() => _ExerciseScreenState();
}

class _ExerciseScreenState extends State<ExerciseScreen> with TickerProviderStateMixin {
  final WordService _wordService = WordService();
  final FlutterTts _flutterTts = FlutterTts();
  final AudioPlayer _audioPlayer = AudioPlayer();

  // Modern Color Theme
  final Color _primaryColor = const Color(0xFF059669); // Emerald 600
  final Color _backgroundColor = const Color(0xFFF8FAFC); // Slate 50
  final Color _surfaceColor = Colors.white;
  final Color _textColor = const Color(0xFF0F172A); // Slate 900
  final Color _textMutedColor = const Color(0xFF64748B); // Slate 500

  String _wordText = "";
  String _transliteration = "";
  String _meaningInAppLanguage = "";
  String _correctAnswer = "";
  bool _loading = true;
  bool _isSpeaking = false;
  bool _hasAutoPlayed = false;
  bool _hasAutoPlayedQuiz = false;
  String _errorMessage = "";

  String? _selectedAnswer;
  bool _showResult = false;
  bool _isCorrect = false;
  List<String> _quizOptions = [];
  List<Map<String, String>> _allWordsData = [];
  List<Map<String, String>> _allSentencesData = [];

  late AnimationController _shakeController;
  late AnimationController _celebrationController;
  late Animation<double> _shakeAnimation;
  late Animation<double> _celebrationAnimation;

  // Google TTS URL for Marathi only
  String _getGoogleTtsUrl(String text) {
    final encodedText = Uri.encodeComponent(text);
    return 'https://translate.google.com/translate_tts?ie=UTF-8&q=$encodedText&tl=mr&client=tw-ob';
  }

  @override
  void initState() {
    super.initState();
    _initTts();
    _loadWordData();
    _initAnimations();
  }

  void _initAnimations() {
    _shakeController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );
    _shakeAnimation = Tween<double>(begin: 0, end: 10).animate(
      CurvedAnimation(parent: _shakeController, curve: Curves.elasticIn),
    );

    _celebrationController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _celebrationAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _celebrationController, curve: Curves.elasticOut),
    );
  }

  Future<void> _initTts() async {
    await _flutterTts.setVolume(1.0);
    await _flutterTts.setSpeechRate(0.45);
    await _flutterTts.setPitch(1.0);

    if (widget.languageCode != 'mr') {
      await _setTtsLanguage();
    }

    _flutterTts.setCompletionHandler(() {
      if (mounted) setState(() => _isSpeaking = false);
    });

    _flutterTts.setErrorHandler((msg) {
      print("TTS Error: $msg");
      if (mounted) setState(() => _isSpeaking = false);
    });
  }

  Future<void> _setTtsLanguage() async {
    final Map<String, String> ttsLanguages = {
      'hi': 'hi-IN',
      'ta': 'ta-IN',
      'te': 'te-IN',
      'kn': 'kn-IN',
      'ml': 'ml-IN',
      'bn': 'bn-IN',
      'gu': 'gu-IN',
      'pa': 'pa-IN',
      'or': 'or-IN',
      'en': 'en-US',
    };
    final ttsLang = ttsLanguages[widget.languageCode] ?? 'en-US';
    await _flutterTts.setLanguage(ttsLang);
  }

  Future<void> _speakWord(String word) async {
    if (_isSpeaking) {
      if (widget.languageCode == 'mr') {
        await _audioPlayer.stop();
      } else {
        await _flutterTts.stop();
      }
      setState(() => _isSpeaking = false);
      return;
    }

    setState(() => _isSpeaking = true);

    if (widget.languageCode == 'mr') {
      try {
        final url = _getGoogleTtsUrl(word);
        await _audioPlayer.play(UrlSource(url));

        _audioPlayer.onPlayerComplete.listen((event) {
          if (mounted) setState(() => _isSpeaking = false);
        });

        Future.delayed(const Duration(seconds: 3), () {
          if (mounted && _isSpeaking) {
            setState(() => _isSpeaking = false);
          }
        });
      } catch (e) {
        if (mounted) setState(() => _isSpeaking = false);
      }
    } else {
      String textToSpeak = widget.languageCode == 'en' ? word : word;
      await _flutterTts.speak(textToSpeak);

      _flutterTts.setCompletionHandler(() {
        if (mounted) setState(() => _isSpeaking = false);
      });
    }
  }

  Future<void> _stopSpeaking() async {
    if (widget.languageCode == 'mr') {
      await _audioPlayer.stop();
    } else {
      await _flutterTts.stop();
    }
    if (mounted) setState(() => _isSpeaking = false);
  }

  Future<void> _autoPlayPronunciation() async {
    if (_hasAutoPlayed) return;
    if (_wordText.isEmpty) return;
    _hasAutoPlayed = true;
    await Future.delayed(const Duration(milliseconds: 500));
    if (mounted) await _speakWord(_wordText);
  }

  Future<void> _autoPlayQuizPronunciation() async {
    if (_hasAutoPlayedQuiz) return;
    if (_wordText.isEmpty) return;
    _hasAutoPlayedQuiz = true;
    await Future.delayed(const Duration(milliseconds: 500));
    if (mounted) await _speakWord(_wordText);
  }

  Future<void> _loadAllWordsData() async {
    final words = ['cat', 'dog', 'boy', 'hello', 'i', 'am', 'girl', 'and', 'mother', 'father', 'you', 'are', 'or'];
    _allWordsData.clear();

    for (var wordId in words) {
      final word = await _wordService.getWord(wordId);
      if (word != null) {
        final appTranslation = word.translations[widget.appLanguage];
        _allWordsData.add({
          'id': wordId,
          'meaning': appTranslation?.text ?? wordId,
        });
      }
    }
  }

  Future<void> _loadAllSentencesData() async {
    final sentenceIds = [
      'i_am_boy', 'i_am_girl', 'i_am_cat', 'i_am_dog',
      'dog_and_cat', 'boy_and_girl',
      'hello_mother', 'hello_father', 'mother_and_father',
      'you_are_mother', 'you_are_father', 'hello_you_are_father',
      'boy_or_girl', 'mother_or_father', 'you_are_boy',
      'hello_i_am_boy', 'hello_you_are_girl', 'father_and_mother',
      'father_or_mother', 'i_am_father_you_are_mother', 'i_am_cat_you_are_dog'
    ];
    _allSentencesData.clear();

    for (var sentenceId in sentenceIds) {
      final sentence = await _wordService.getSentence(sentenceId);
      if (sentence != null) {
        final appTranslation = sentence.translations[widget.appLanguage];
        _allSentencesData.add({
          'id': sentenceId,
          'meaning': appTranslation?.text ?? sentenceId,
        });
      }
    }
  }

  void _generateQuizOptions(String correctMeaning) {
    List<String> allMeanings = [];

    for (var word in _allWordsData) {
      allMeanings.add(word['meaning']!);
    }
    for (var sentence in _allSentencesData) {
      allMeanings.add(sentence['meaning']!);
    }

    final others = allMeanings.where((m) => m != correctMeaning).toList();

    others.shuffle();
    _quizOptions = [correctMeaning, ...others.take(3)];
    _quizOptions.shuffle();
  }

  void _checkAnswer(String answer) async {
    final isAnswerCorrect = answer == _correctAnswer;

    setState(() {
      _selectedAnswer = answer;
      _isCorrect = isAnswerCorrect;
      _showResult = true;
    });

    if (isAnswerCorrect) {
      widget.onCorrect?.call();
      _celebrationController.forward();
    } else {
      widget.onWrong?.call();
      _shakeController.forward();
    }

    if (_isSpeaking) {
      _stopSpeaking();
    }
  }

  void _resetQuiz() {
    setState(() {
      _selectedAnswer = null;
      _showResult = false;
      _isCorrect = false;
    });
    _autoPlayQuizPronunciation();
  }

  Future<void> _loadWordData() async {
    if (!mounted) return;

    final wordId = widget.exercise['wordId'];
    final sentenceId = widget.exercise['sentenceId'];
    final exerciseType = widget.exercise['type'];

    if ((exerciseType == 'learn_sentence' || exerciseType == 'quiz') && sentenceId != null && sentenceId.isNotEmpty) {
      await _loadSentenceData(sentenceId, exerciseType);
      return;
    }

    if (sentenceId != null && sentenceId.isNotEmpty) {
      await _loadSentenceData(sentenceId, exerciseType);
      return;
    }

    if (wordId == null || wordId.isEmpty) {
      setState(() {
        _errorMessage = "No word ID found";
        _loading = false;
      });
      return;
    }

    try {
      final word = await _wordService.getWord(wordId);

      if (word == null) {
        setState(() {
          _errorMessage = "Word '$wordId' not found";
          _loading = false;
        });
        return;
      }

      var learningTranslation = word.translations[widget.languageCode] ?? word.translations['en'];
      var appTranslation = word.translations[widget.appLanguage] ?? word.translations['en'];

      if (mounted) {
        setState(() {
          _wordText = learningTranslation?.text ?? wordId;
          _transliteration = learningTranslation?.pronunciation ?? "";
          _meaningInAppLanguage = appTranslation?.text ?? wordId;
          _correctAnswer = appTranslation?.text ?? wordId;
          _loading = false;
          _errorMessage = "";
        });
      }

      if (exerciseType == 'quiz') {
        await _loadAllWordsData();
        await _loadAllSentencesData();
        _generateQuizOptions(_correctAnswer);
        await _autoPlayQuizPronunciation();
      } else {
        await _autoPlayPronunciation();
      }

    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = "Error loading word";
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadSentenceData(String sentenceId, String exerciseType) async {
    try {
      final sentence = await _wordService.getSentence(sentenceId);

      if (sentence == null) {
        setState(() {
          _errorMessage = "Sentence '$sentenceId' not found";
          _loading = false;
        });
        return;
      }

      var learningTranslation = sentence.translations[widget.languageCode] ?? sentence.translations['en'];
      var appTranslation = sentence.translations[widget.appLanguage] ?? sentence.translations['en'];

      if (mounted) {
        setState(() {
          _wordText = learningTranslation?.text ?? sentenceId;
          _transliteration = learningTranslation?.pronunciation ?? "";
          _meaningInAppLanguage = appTranslation?.text ?? sentenceId;
          _correctAnswer = appTranslation?.text ?? sentenceId;
          _loading = false;
          _errorMessage = "";
        });
      }

      if (exerciseType == 'quiz') {
        await _loadAllWordsData();
        await _loadAllSentencesData();
        _generateQuizOptions(_correctAnswer);
        await _autoPlayQuizPronunciation();
      } else {
        await _autoPlayPronunciation();
      }

    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = "Error loading sentence";
          _loading = false;
        });
      }
    }
  }

  void _nextExercise() {
    if (_isSpeaking) {
      _stopSpeaking();
    }
    _hasAutoPlayed = false;
    _hasAutoPlayedQuiz = false;
    widget.onComplete();
  }

  @override
  void dispose() {
    _flutterTts.stop();
    _audioPlayer.dispose();
    _shakeController.dispose();
    _celebrationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final exerciseType = widget.exercise['type'];

    if (_loading) {
      return Scaffold(
        backgroundColor: _backgroundColor,
        body: Center(child: CircularProgressIndicator(color: _primaryColor)),
      );
    }

    if (_errorMessage.isNotEmpty) {
      return Scaffold(
        backgroundColor: _backgroundColor,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline_rounded, size: 64, color: Colors.red.shade400),
              const SizedBox(height: 20),
              Text(_errorMessage, style: TextStyle(color: _textColor, fontSize: 16, fontWeight: FontWeight.w600)),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _loadWordData,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                ),
                child: Text(t?.retry ?? 'Retry', style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      );
    }

    if (exerciseType == 'quiz') {
      return _buildQuizScreen(t);
    }

    return _buildLearnScreen(t);
  }

  Widget _buildLearnScreen(AppLocalizations? t) {
    final wordId = widget.exercise['wordId'];
    final sentenceId = widget.exercise['sentenceId'];
    final isSentence = sentenceId != null && sentenceId.isNotEmpty;
    final idToUse = isSentence ? sentenceId! : wordId!;
    final noImageWords = ['i', 'am', 'and', 'I', 'are', 'you', 'or'];
    final hasImage = !isSentence && !noImageWords.contains(idToUse);

    return Scaffold(
      backgroundColor: _backgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Image Card
                if (hasImage)
                  GestureDetector(
                    onTap: () => _speakWord(_wordText),
                    child: Container(
                      width: 200,
                      height: 200,
                      decoration: BoxDecoration(
                        color: _surfaceColor,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 24, offset: const Offset(0, 12))
                        ],
                      ),
                      child: Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          ClipOval(
                            child: Image.asset(
                              'assets/images/$idToUse.png',
                              width: 200,
                              height: 200,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) => Icon(
                                Icons.image_not_supported_rounded,
                                size: 80,
                                color: Colors.grey.shade300,
                              ),
                            ),
                          ),
                          Container(
                            margin: const EdgeInsets.all(8),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: _primaryColor,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(color: _primaryColor.withOpacity(0.4), blurRadius: 8, offset: const Offset(0, 4))
                              ],
                            ),
                            child: const Icon(Icons.volume_up_rounded, size: 24, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),

                const SizedBox(height: 40),

                // Main Text
                Text(
                  _wordText,
                  style: TextStyle(
                    fontSize: 42,
                    fontWeight: FontWeight.w800,
                    color: _textColor,
                    letterSpacing: -0.5,
                  ),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 16),

                // Transliteration
                if (_transliteration.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    decoration: BoxDecoration(
                      color: _primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _transliteration,
                      style: TextStyle(
                        fontSize: 16,
                        color: _primaryColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),

                const SizedBox(height: 24),

                // Meaning translated to App Language
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                  decoration: BoxDecoration(
                    color: _surfaceColor,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.grey.shade200, width: 2),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8, offset: const Offset(0, 4))
                    ],
                  ),
                  child: Text(
                    _meaningInAppLanguage,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: _textMutedColor,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),

                const SizedBox(height: 40),

                // Main Audio Button
                GestureDetector(
                  onTap: _isSpeaking ? _stopSpeaking : () => _speakWord(_wordText),
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: _primaryColor.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _isSpeaking ? Icons.stop_rounded : Icons.volume_up_rounded,
                      color: _primaryColor,
                      size: 36,
                    ),
                  ),
                ),

                const SizedBox(height: 40),

                // Next Button
                SizedBox(
                  width: double.infinity,
                  height: 60,
                  child: ElevatedButton(
                    onPressed: _nextExercise,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    child: Text(
                      t?.next ?? 'Next',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuestionImages() {
    final sentenceId = widget.exercise['sentenceId'];
    final wordId = widget.exercise['wordId'];

    final noImageWords = ['i', 'am', 'and', 'I', 'are', 'you', 'or'];
    final isNoImageWord = wordId != null && noImageWords.contains(wordId);

    if (isNoImageWord) {
      return const SizedBox.shrink();
    }

    if (sentenceId != null && sentenceId.isNotEmpty) {
      return FutureBuilder<SentenceData?>(
        future: _wordService.getSentence(sentenceId),
        builder: (context, snapshot) {
          if (snapshot.hasData && snapshot.data!.images.isNotEmpty) {
            final images = snapshot.data!.images;
            if (images.length == 1) {
              return GestureDetector(
                onTap: () => _speakWord(_wordText),
                child: Container(
                  width: 160,
                  height: 160,
                  decoration: BoxDecoration(
                    color: _surfaceColor,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 20, offset: const Offset(0, 8))
                    ],
                  ),
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      ClipOval(
                        child: Image.asset(
                          'assets/images/${images[0]}',
                          width: 160,
                          height: 160,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Icon(
                            Icons.image_not_supported_rounded,
                            size: 60,
                            color: Colors.grey.shade300,
                          ),
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.all(4),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: _primaryColor,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(color: _primaryColor.withOpacity(0.4), blurRadius: 6, offset: const Offset(0, 2))
                          ],
                        ),
                        child: const Icon(Icons.volume_up_rounded, size: 20, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              );
            } else {
              return Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: images.map((img) {
                      return GestureDetector(
                        onTap: () => _speakWord(_wordText),
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 10),
                          width: 120,
                          height: 120,
                          decoration: BoxDecoration(
                            color: _surfaceColor,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 16, offset: const Offset(0, 6))
                            ],
                          ),
                          child: Stack(
                            alignment: Alignment.bottomRight,
                            children: [
                              ClipOval(
                                child: Image.asset(
                                  'assets/images/$img',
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
                              Container(
                                margin: const EdgeInsets.all(2),
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: _primaryColor,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.volume_up_rounded, size: 16, color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 24),
                  GestureDetector(
                    onTap: () => _speakWord(_wordText),
                    child: Text(
                      _wordText,
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: _textColor,
                        letterSpacing: -0.5,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  if (_transliteration.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        _transliteration,
                        style: TextStyle(
                          fontSize: 14,
                          color: _primaryColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              );
            }
          }
          return _buildFallbackImage();
        },
      );
    } else {
      return _buildFallbackImage();
    }
  }

  Widget _buildFallbackImage() {
    final wordId = widget.exercise['wordId'];
    final imagePath = 'assets/images/${wordId ?? 'placeholder'}.png';
    return GestureDetector(
      onTap: () => _speakWord(_wordText),
      child: Container(
        width: 160,
        height: 160,
        decoration: BoxDecoration(
          color: _surfaceColor,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 20, offset: const Offset(0, 8))
          ],
        ),
        child: Stack(
          alignment: Alignment.bottomRight,
          children: [
            ClipOval(
              child: Image.asset(
                imagePath,
                width: 160,
                height: 160,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Icon(
                  Icons.image_not_supported_rounded,
                  size: 60,
                  color: Colors.grey.shade300,
                ),
              ),
            ),
            Container(
              margin: const EdgeInsets.all(4),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _primaryColor,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(color: _primaryColor.withOpacity(0.4), blurRadius: 6, offset: const Offset(0, 2))
                ],
              ),
              child: const Icon(Icons.volume_up_rounded, size: 20, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuizScreen(AppLocalizations? t) {
    return Scaffold(
      backgroundColor: _backgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Top Badges
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: _primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.quiz_rounded, color: _primaryColor, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            t?.quiz?.toUpperCase() ?? 'QUIZ',
                            style: TextStyle(color: _primaryColor, fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    GestureDetector(
                      onTap: () => _speakWord(_wordText),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: _primaryColor.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _isSpeaking ? Icons.stop_rounded : Icons.volume_up_rounded,
                          color: _primaryColor,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 32),

                _buildQuestionImages(),

                const SizedBox(height: 24),

                if (_transliteration.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: _primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _transliteration,
                      style: TextStyle(
                        fontSize: 16,
                        color: _primaryColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),

                Text(
                  t?.whatIsThis ?? 'What does this mean?',
                  style: TextStyle(fontSize: 18, color: _textColor, fontWeight: FontWeight.w700),
                ),

                const SizedBox(height: 24),

                if (_quizOptions.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: CircularProgressIndicator(color: _primaryColor),
                  )
                else
                  ..._quizOptions.map((option) {
                    bool isSelected = _selectedAnswer == option;
                    bool isCorrectOption = option == _correctAnswer;

                    Color bgColor = _surfaceColor;
                    Color borderColor = Colors.grey.shade300;
                    Color fontColor = _textColor;

                    if (_showResult && isSelected) {
                      bgColor = isCorrectOption ? Colors.green.shade600 : Colors.red.shade500;
                      borderColor = isCorrectOption ? Colors.green.shade600 : Colors.red.shade500;
                      fontColor = Colors.white;
                    } else if (_showResult && isCorrectOption) {
                      // Highlight the correct answer if the user got it wrong
                      borderColor = Colors.green.shade500;
                      fontColor = Colors.green.shade700;
                    }

                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.only(bottom: 12),
                      transform: Matrix4.translationValues(
                        _showResult && isSelected && !_isCorrect ? _shakeAnimation.value : 0,
                        0,
                        0,
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        height: 64,
                        child: ElevatedButton(
                          onPressed: _showResult || isSelected
                              ? null
                              : () => _checkAnswer(option),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: bgColor,
                            foregroundColor: fontColor,
                            elevation: 0,
                            shadowColor: Colors.black.withOpacity(0.1),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                              side: BorderSide(color: borderColor, width: 2),
                            ),
                            disabledBackgroundColor: bgColor, // Keep color when disabled (showing result)
                            disabledForegroundColor: fontColor,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                option,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (_showResult && isSelected)
                                Padding(
                                  padding: const EdgeInsets.only(left: 12),
                                  child: Icon(
                                    isCorrectOption ? Icons.check_circle_rounded : Icons.cancel_rounded,
                                    color: Colors.white,
                                    size: 24,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),

                if (_showResult && !_isCorrect)
                  Container(
                    margin: const EdgeInsets.only(top: 24),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.red.shade200, width: 2),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(color: Colors.red.shade100, shape: BoxShape.circle),
                              child: Icon(Icons.cancel_rounded, color: Colors.red.shade700, size: 24),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                '${t?.wrongAnswerSimple ?? 'Incorrect.'} ${t?.correctAnswerIs ?? 'The correct answer is'} "$_correctAnswer"',
                                style: TextStyle(color: Colors.red.shade800, fontSize: 15, fontWeight: FontWeight.bold, height: 1.4),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: ElevatedButton(
                            onPressed: _resetQuiz,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: Colors.red.shade700,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                                side: BorderSide(color: Colors.red.shade200, width: 2),
                              ),
                            ),
                            child: Text(
                              t?.tryAgain ?? 'Try Again',
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                if (_showResult && _isCorrect)
                  ScaleTransition(
                    scale: _celebrationAnimation,
                    child: Container(
                      margin: const EdgeInsets.only(top: 24),
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: Colors.green.shade200, width: 2),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(color: Colors.green.shade100, shape: BoxShape.circle),
                                child: Icon(Icons.check_circle_rounded, color: Colors.green.shade700, size: 24),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  '🎉 Correct! Well done!',
                                  style: TextStyle(color: Colors.green.shade800, fontSize: 16, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          SizedBox(
                            width: double.infinity,
                            height: 52,
                            child: ElevatedButton(
                              onPressed: _nextExercise,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _primaryColor,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: Text(
                                t?.next ?? 'Next',
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}