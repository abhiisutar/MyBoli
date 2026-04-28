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

class _ExerciseScreenState extends State<ExerciseScreen>
    with TickerProviderStateMixin {
  final WordService _wordService = WordService();
  final FlutterTts _flutterTts = FlutterTts();
  final AudioPlayer _audioPlayer = AudioPlayer();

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

    // Only set language for non-Marathi languages (flutter_tts handles them)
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
      'or': 'or-IN',  // Odia works with flutter_tts
      'en': 'en-US',
    };
    final ttsLang = ttsLanguages[widget.languageCode] ?? 'en-US';
    await _flutterTts.setLanguage(ttsLang);
    print("✅ TTS language set to: $ttsLang for ${widget.languageCode}");
  }

  Future<void> _speakWord(String word) async {
    if (_isSpeaking) {
      // Stop any ongoing speech
      if (widget.languageCode == 'mr') {
        await _audioPlayer.stop();
      } else {
        await _flutterTts.stop();
      }
      setState(() => _isSpeaking = false);
      return;
    }

    setState(() => _isSpeaking = true);

    // 🎯 MARATHI: Use Google TTS
    if (widget.languageCode == 'mr') {
      try {
        final url = _getGoogleTtsUrl(word);
        print("🎤 Marathi Google TTS: $word");

        await _audioPlayer.play(UrlSource(url));

        // Reset speaking flag when audio completes
        _audioPlayer.onPlayerComplete.listen((event) {
          if (mounted) setState(() => _isSpeaking = false);
        });

        // Fallback: auto-reset after 3 seconds
        Future.delayed(const Duration(seconds: 3), () {
          if (mounted && _isSpeaking) {
            setState(() => _isSpeaking = false);
          }
        });

      } catch (e) {
        print("❌ Google TTS Exception: $e");
        if (mounted) setState(() => _isSpeaking = false);
      }
    }
    // 🎯 ALL OTHER LANGUAGES: Use flutter_tts
    else {
      String textToSpeak = widget.languageCode == 'en' ? word : word;
      await _flutterTts.speak(textToSpeak);

      // Reset speaking flag after audio completes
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

    final others = allMeanings
        .where((m) => m != correctMeaning)
        .toList();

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

    if (exerciseType == 'learn_sentence' && sentenceId != null && sentenceId.isNotEmpty) {
      await _loadSentenceData(sentenceId, exerciseType);
      return;
    }

    if (exerciseType == 'quiz' && sentenceId != null && sentenceId.isNotEmpty) {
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

      var learningTranslation = word.translations[widget.languageCode];
      if (learningTranslation == null) {
        learningTranslation = word.translations['en'];
      }

      var appTranslation = word.translations[widget.appLanguage];
      if (appTranslation == null) {
        appTranslation = word.translations['en'];
      }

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
      print("❌ Error loading word: $e");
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

      var learningTranslation = sentence.translations[widget.languageCode];
      if (learningTranslation == null) {
        learningTranslation = sentence.translations['en'];
      }

      var appTranslation = sentence.translations[widget.appLanguage];
      if (appTranslation == null) {
        appTranslation = sentence.translations['en'];
      }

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
      print("❌ Error loading sentence: $e");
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
      return const Scaffold(
        backgroundColor: Color(0xFF0A0F0D),
        body: Center(child: CircularProgressIndicator(color: Colors.orange)),
      );
    }

    if (_errorMessage.isNotEmpty) {
      return Scaffold(
        backgroundColor: const Color(0xFF0A0F0D),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 60, color: Colors.red),
              const SizedBox(height: 20),
              Text(_errorMessage, style: const TextStyle(color: Colors.white)),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _loadWordData,
                style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
                child: Text(t?.retry ?? 'Retry'),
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
      backgroundColor: const Color(0xFF0A0F0D),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(height: 20),

                if (hasImage)
                  GestureDetector(
                    onTap: () => _speakWord(_wordText),
                    child: Container(
                      width: 180,
                      height: 180,
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          ClipOval(
                            child: Image.asset(
                              'assets/images/$idToUse.png',
                              width: 160,
                              height: 160,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) => Icon(
                                Icons.image_not_supported,
                                size: 80,
                                color: Colors.grey,
                              ),
                            ),
                          ),
                          Container(
                            margin: const EdgeInsets.all(8),
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.orange,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.volume_up, size: 20, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),

                const SizedBox(height: 20),

                Text(
                  _wordText,
                  style: const TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 12),

                if (_transliteration.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _transliteration,
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.orange.shade300,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),

                const SizedBox(height: 20),

                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade800,
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Text(
                    _meaningInAppLanguage,
                    style: const TextStyle(
                      fontSize: 16,
                      color: Colors.white70,
                    ),
                  ),
                ),

                const SizedBox(height: 30),

                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    GestureDetector(
                      onTap: _isSpeaking ? _stopSpeaking : () => _speakWord(_wordText),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.orange.withOpacity(0.2),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _isSpeaking ? Icons.stop : Icons.volume_up,
                          color: Colors.orange,
                          size: 28,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _nextExercise,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                    ),
                    child: Text(
                      t?.next ?? 'Next',
                      style: const TextStyle(fontSize: 16, color: Colors.white),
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
                  width: 140,
                  height: 140,
                  decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      ClipOval(
                        child: Image.asset(
                          'assets/images/${images[0]}',
                          width: 130,
                          height: 130,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Icon(
                            Icons.image_not_supported,
                            size: 70,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.all(4),
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.orange,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.volume_up, size: 16, color: Colors.white),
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
                          margin: const EdgeInsets.symmetric(horizontal: 8),
                          width: 100,
                          height: 100,
                          decoration: BoxDecoration(
                            color: Colors.orange.withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Stack(
                            alignment: Alignment.bottomRight,
                            children: [
                              ClipOval(
                                child: Image.asset(
                                  'assets/images/$img',
                                  width: 90,
                                  height: 90,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) => Icon(
                                    Icons.image_not_supported,
                                    size: 50,
                                    color: Colors.grey,
                                  ),
                                ),
                              ),
                              Container(
                                margin: const EdgeInsets.all(4),
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: Colors.orange,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.volume_up, size: 12, color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  GestureDetector(
                    onTap: () => _speakWord(_wordText),
                    child: Text(
                      _wordText,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.orange,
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
                          fontSize: 12,
                          color: Colors.orange.shade300,
                          fontStyle: FontStyle.italic,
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
        width: 140,
        height: 140,
        decoration: BoxDecoration(
          color: Colors.orange.withOpacity(0.1),
          shape: BoxShape.circle,
        ),
        child: Stack(
          alignment: Alignment.bottomRight,
          children: [
            ClipOval(
              child: Image.asset(
                imagePath,
                width: 130,
                height: 130,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Icon(
                  Icons.image_not_supported,
                  size: 70,
                  color: Colors.grey,
                ),
              ),
            ),
            Container(
              margin: const EdgeInsets.all(4),
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.orange,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.volume_up, size: 16, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuizScreen(AppLocalizations? t) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0F0D),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(height: 20),

                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.quiz, color: Colors.orange, size: 18),
                          const SizedBox(width: 6),
                          Text(
                            t?.quiz?.toUpperCase() ?? 'QUIZ',
                            style: const TextStyle(color: Colors.orange, fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    GestureDetector(
                      onTap: () => _speakWord(_wordText),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.orange.withOpacity(0.2),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _isSpeaking ? Icons.stop : Icons.volume_up,
                          color: Colors.orange,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                _buildQuestionImages(),

                const SizedBox(height: 16),

                if (_transliteration.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _transliteration,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.orange.shade300,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),

                const SizedBox(height: 8),

                Text(
                  t?.whatIsThis ?? 'What does this mean?',
                  style: const TextStyle(fontSize: 16, color: Colors.white70),
                ),

                const SizedBox(height: 16),

                if (_quizOptions.isEmpty)
                  const Center(
                    child: Text(
                      'Loading options...',
                      style: TextStyle(color: Colors.white70),
                    ),
                  )
                else
                  ..._quizOptions.asMap().entries.map((entry) {
                    final index = entry.key;
                    final option = entry.value;
                    bool isSelected = _selectedAnswer == option;
                    bool isCorrectOption = option == _correctAnswer;

                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.only(bottom: 10),
                      transform: Matrix4.translationValues(
                        _showResult && isSelected && !_isCorrect ? _shakeAnimation.value : 0,
                        0,
                        0,
                      ),
                      child: ElevatedButton(
                        onPressed: _showResult || isSelected
                            ? null
                            : () => _checkAnswer(option),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _showResult && isSelected
                              ? (isCorrectOption ? Colors.green : Colors.red)
                              : const Color(0xFF1A2A30),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(
                              color: _showResult && isSelected
                                  ? (isCorrectOption ? Colors.green : Colors.red)
                                  : Colors.grey.shade800,
                              width: 1,
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              option,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                              ),
                            ),
                            if (_showResult && isSelected)
                              Padding(
                                padding: const EdgeInsets.only(left: 8),
                                child: Icon(
                                  isCorrectOption ? Icons.check_circle : Icons.cancel,
                                  color: Colors.white,
                                  size: 18,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  }),

                if (_showResult && !_isCorrect)
                  Container(
                    margin: const EdgeInsets.only(top: 16),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.red),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.cancel, color: Colors.red, size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '❌ ${t?.wrongAnswerSimple ?? 'Wrong!'} ${t?.correctAnswerIs ?? 'The correct answer is'} "$_correctAnswer"',
                                style: const TextStyle(color: Colors.white, fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _resetQuiz,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.orange,
                              minimumSize: const Size(double.infinity, 40),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                            ),
                            child: Text(
                              t?.tryAgain ?? 'Try Again',
                              style: const TextStyle(fontSize: 14, color: Colors.white),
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
                      margin: const EdgeInsets.only(top: 16),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.green.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.green),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.check_circle, color: Colors.green, size: 20),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Text(
                                  '🎉 Correct! Well done!',
                                  style: TextStyle(color: Colors.white, fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: _nextExercise,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.orange,
                                minimumSize: const Size(double.infinity, 40),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                              ),
                              child: Text(
                                t?.next ?? 'Next',
                                style: const TextStyle(fontSize: 14, color: Colors.white),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}