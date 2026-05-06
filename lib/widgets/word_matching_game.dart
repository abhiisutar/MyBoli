import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:audioplayers/audioplayers.dart';
import '../pages/navBars/chatbot_page.dart';
import '../services/word_matching_service.dart';

class WordMatchingGame extends StatefulWidget {
  final String learningLanguageCode;
  final String learningLanguageName;
  final String appLanguage;
  final String appLanguageCode;
  final VoidCallback onGameComplete;

  const WordMatchingGame({
    super.key,
    required this.learningLanguageCode,
    required this.learningLanguageName,
    required this.appLanguage,
    required this.appLanguageCode,
    required this.onGameComplete,
  });

  @override
  State<WordMatchingGame> createState() => _WordMatchingGameState();
}

class _WordMatchingGameState extends State<WordMatchingGame> with TickerProviderStateMixin {
  final WordMatchingService _service = WordMatchingService();
  final AudioPlayer _audioPlayer = AudioPlayer();
  final FlutterTts _flutterTts = FlutterTts();

  // Modern Duolingo Color Theme
  final Color _primaryColor = const Color(0xFF58CC71); // Duolingo Green
  final Color _secondaryColor = const Color(0xFF1CB0F6); // Duolingo Blue
  final Color _accentColor = const Color(0xFFFF9600); // Duolingo Orange
  final Color _errorColor = const Color(0xFFFF4B4B); // Duolingo Red
  final Color _backgroundColor = const Color(0xFFF7F9FA);
  final Color _surfaceColor = Colors.white;
  final Color _textColor = const Color(0xFF1F1F1F);
  final Color _textMutedColor = const Color(0xFF6B7280);

  List<Map<String, dynamic>> _allWords = [];
  List<Map<String, dynamic>> _gameWords = [];
  List<Map<String, dynamic>> _shuffledMeanings = [];
  Set<String> _matchedWords = {};
  bool _isLoading = true;
  bool _gameCompleted = false;
  int _score = 0;
  int _attempts = 0;
  String? _selectedWordId;
  String? _selectedMeaning;
  bool _isSpeaking = false;
  bool _showCelebration = false;
  List<int> _matchedIndices = [];

  late AnimationController _celebrationController;
  late Animation<double> _celebrationAnimation;

  // Confetti-like animations
  late List<AnimationController> _starControllers;
  late List<Animation<double>> _starAnimations;

  static const int _maxWordsPerGame = 6;

  @override
  void initState() {
    super.initState();
    _initTts();
    _loadWords();
    _initAnimations();
  }

  void _initAnimations() {
    _celebrationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _celebrationAnimation = CurvedAnimation(
      parent: _celebrationController,
      curve: Curves.elasticOut,
    );

    _starControllers = List.generate(
      20,
          (i) => AnimationController(
        vsync: this,
        duration: Duration(milliseconds: 500 + (i * 50)),
      ),
    );
    _starAnimations = _starControllers.map((c) => CurvedAnimation(
      parent: c,
      curve: Curves.easeOut,
    )).toList();
  }

  Future<void> _initTts() async {
    await _flutterTts.setVolume(1.0);
    await _flutterTts.setSpeechRate(0.45);
    await _flutterTts.setPitch(1.0);
    await _setTtsLanguage();
    _flutterTts.setCompletionHandler(() {
      if (mounted) setState(() => _isSpeaking = false);
    });
  }

  Future<void> _setTtsLanguage() async {
    final Map<String, String> ttsLanguages = {
      'bn': 'bn-IN', 'hi': 'hi-IN', 'mr': 'hi-IN',
      'ta': 'ta-IN', 'te': 'te-IN', 'kn': 'kn-IN',
      'ml': 'ml-IN', 'gu': 'gu-IN', 'pa': 'pa-IN',
      'or': 'or-IN', 'en': 'en-US',
    };
    final ttsLang = ttsLanguages[widget.learningLanguageCode] ?? 'en-US';
    await _flutterTts.setLanguage(ttsLang);
  }

  Future<void> _speakWord(String word) async {
    if (_isSpeaking) {
      await _flutterTts.stop();
      setState(() => _isSpeaking = false);
      return;
    }
    setState(() => _isSpeaking = true);
    await _flutterTts.speak(word);
  }

  Future<void> _loadWords() async {
    setState(() => _isLoading = true);
    final all = await _service.getLearnedWords(widget.learningLanguageCode);
    _allWords = all;

    final shuffled = List.of(_allWords)..shuffle();
    _gameWords = shuffled.take(_maxWordsPerGame).toList();

    _shuffledMeanings = _gameWords.map((w) => ({
      'id': w['id'],
      'meaning': w['meaning'],
    })).toList()..shuffle();

    setState(() => _isLoading = false);
  }

  Future<void> _playSound(String sound, {bool isCorrect = true}) async {
    try {
      if (isCorrect) {
        await _audioPlayer.play(AssetSource('sounds/correct.mp3'));
      } else {
        await _audioPlayer.play(AssetSource('sounds/wrong.mp3'));
      }
    } catch (_) {}
  }

  void _showSuccessPopup() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
        elevation: 0,
        backgroundColor: Colors.transparent,
        child: TweenAnimationBuilder(
          tween: Tween<double>(begin: 0, end: 1),
          duration: const Duration(milliseconds: 400),
          curve: Curves.elasticOut,
          builder: (context, value, child) {
            return Transform.scale(
              scale: value,
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [_primaryColor, const Color(0xFF3B9E4E)],
                  ),
                  borderRadius: BorderRadius.circular(32),
                  boxShadow: [
                    BoxShadow(
                      color: _primaryColor.withOpacity(0.4),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.emoji_emotions, size: 48, color: Color(0xFF58CC71)),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Correct! 🎉',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '+10 points',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.white.withOpacity(0.9),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      height: 4,
                      width: 60,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(2),
                      ),
                      child: TweenAnimationBuilder(
                        tween: Tween<double>(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 1500),
                        builder: (context, value, child) {
                          return Container(
                            width: 60 * value,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );

    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) Navigator.pop(context);
    });
  }

  void _showPerfectPopup() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
        elevation: 0,
        backgroundColor: Colors.transparent,
        child: TweenAnimationBuilder(
          tween: Tween<double>(begin: 0, end: 1),
          duration: const Duration(milliseconds: 500),
          curve: Curves.elasticOut,
          builder: (context, value, child) {
            return Transform.scale(
              scale: value,
              child: Container(
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [const Color(0xFFFF9600), const Color(0xFFFF6B00)],
                  ),
                  borderRadius: BorderRadius.circular(32),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFF9600).withOpacity(0.4),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TweenAnimationBuilder(
                      tween: Tween<double>(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 800),
                      builder: (context, value, child) {
                        return Transform.scale(
                          scale: value,
                          child: Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.emoji_events,
                              size: 56,
                              color: Color(0xFFFF9600),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'PERFECT! 🌟',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'You matched all $_maxWordsPerGame words!',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.white.withOpacity(0.9),
                      ),
                    ),
                    const SizedBox(height: 32),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              Navigator.pop(context);
                              _resetGame();
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white, width: 2),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: const Text('Play Again', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () => Navigator.pop(context),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: const Color(0xFFFF9600),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: const Text('Continue', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _selectAndSpeak(String wordId, String wordText) {
    if (_matchedWords.contains(wordId)) return;
    setState(() {
      _selectedWordId = _selectedWordId == wordId ? null : wordId;
      _selectedMeaning = null;
    });
    _speakWord(wordText);
  }

  void _selectMeaning(String meaningId, String meaningText) {
    if (_selectedWordId == null) return;
    if (_matchedWords.contains(meaningId)) return;

    setState(() {
      _selectedMeaning = meaningText;
      _attempts++;
    });

    Future.delayed(const Duration(milliseconds: 200), () {
      _checkMatch(_selectedWordId!, meaningText);
    });
  }

  void _checkMatch(String wordId, String selectedMeaning) {
    final originalWord = _gameWords.firstWhere((w) => w['id'] == wordId);
    final isCorrect = originalWord['meaning'] == selectedMeaning;

    if (isCorrect) {
      setState(() {
        _matchedWords.add(wordId);
        _score++;
        _selectedWordId = null;
        _selectedMeaning = null;
      });

      _playSound('correct', isCorrect: true);
      _service.updateWordStrength(wordId, true);
      _showSuccessPopup();

      // Animate progress
      _celebrationController.forward(from: 0);

      final remainingWords = _gameWords.where((w) => !_matchedWords.contains(w['id'])).toList();
      setState(() {
        _shuffledMeanings = remainingWords.map((w) => ({
          'id': w['id'],
          'meaning': w['meaning'],
        })).toList()..shuffle();
      });

      if (_matchedWords.length == _gameWords.length) {
        _showPerfectPopup();
        setState(() => _gameCompleted = true);
        widget.onGameComplete();
      }
    } else {
      _playSound('wrong', isCorrect: false);
      _service.updateWordStrength(wordId, false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.sentiment_very_dissatisfied, color: Colors.white),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Oops! The correct meaning is: ${originalWord['meaning']}',
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
          duration: const Duration(seconds: 2),
          backgroundColor: _errorColor,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );

      setState(() {
        _selectedWordId = null;
        _selectedMeaning = null;
      });
    }
  }

  void _resetGame() {
    final shuffled = List.of(_allWords)..shuffle();
    _gameWords = shuffled.take(_maxWordsPerGame).toList();
    setState(() {
      _matchedWords.clear();
      _score = 0;
      _attempts = 0;
      _selectedWordId = null;
      _selectedMeaning = null;
      _shuffledMeanings = _gameWords.map((w) => ({
        'id': w['id'],
        'meaning': w['meaning'],
      })).toList()..shuffle();
      _gameCompleted = false;
    });
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    _flutterTts.stop();
    _celebrationController.dispose();
    for (var c in _starControllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: _backgroundColor,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(color: Color(0xFF58CC71)),
              const SizedBox(height: 16),
              Text(
                'Loading your words...',
                style: TextStyle(color: _textMutedColor),
              ),
            ],
          ),
        ),
      );
    }

    if (_gameWords.isEmpty) {
      return Scaffold(
        backgroundColor: _backgroundColor,
        appBar: AppBar(
          title: Text(
            'Word Matching',
            style: TextStyle(color: _textColor, fontWeight: FontWeight.w800),
          ),
          backgroundColor: _surfaceColor,
          elevation: 0,
          centerTitle: true,
        ),
        body: Center(
          child: Container(
            margin: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.psychology_rounded, size: 64, color: Color(0xFF58CC71)),
                ),
                const SizedBox(height: 32),
                Text(
                  'Ready to learn?',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: _textColor),
                ),
                const SizedBox(height: 12),
                Text(
                  'Chat with your tutor first to learn new ${widget.learningLanguageName} words!',
                  style: TextStyle(color: _textMutedColor, fontSize: 16),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 40),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ChatbotPage(
                          learningLanguage: widget.learningLanguageName,
                          learningLanguageCode: widget.learningLanguageCode,
                          appLanguage: widget.appLanguage,
                          appLanguageCode: widget.appLanguageCode,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.chat_rounded),
                    label: const Text('Start Learning', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_gameCompleted) {
      return Scaffold(
        backgroundColor: _backgroundColor,
        body: Center(
          child: Container(
            margin: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TweenAnimationBuilder(
                  tween: Tween<double>(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 800),
                  builder: (context, value, child) {
                    return Transform.scale(
                      scale: value,
                      child: Container(
                        padding: const EdgeInsets.all(32),
                        decoration: BoxDecoration(
                          color: _primaryColor.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.emoji_events, size: 80, color: Color(0xFFFF9600)),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 32),
                Text(
                  '${_score == _maxWordsPerGame ? "Perfect Score! 🏆" : "Great Job! 🎉"}',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: _textColor),
                ),
                const SizedBox(height: 12),
                Text(
                  'You got $_score out of $_maxWordsPerGame correct!',
                  style: TextStyle(fontSize: 18, color: _textMutedColor),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'Attempts: $_attempts',
                    style: TextStyle(color: _primaryColor, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 48),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _resetGame,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          side: BorderSide(color: _primaryColor),
                        ),
                        child: const Text('Play Again', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _primaryColor,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        child: const Text('Exit'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: AppBar(
        title: Text(
          'Match the Words',
          style: TextStyle(color: _textColor, fontSize: 20, fontWeight: FontWeight.bold),
        ),
        backgroundColor: _surfaceColor,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Column(
        children: [
          // Progress Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Progress',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _textMutedColor),
                    ),
                    Text(
                      '$_score / ${_gameWords.length}',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _primaryColor),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: _score / _gameWords.length,
                    backgroundColor: Colors.grey.shade200,
                    valueColor: const AlwaysStoppedAnimation(Color(0xFF58CC71)),
                    minHeight: 10,
                  ),
                ),
              ],
            ),
          ),

          // Hearts/Streak
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Icon(Icons.favorite, color: _errorColor, size: 20),
                const SizedBox(width: 4),
                Text(
                  '${_maxWordsPerGame - _score} remaining',
                  style: TextStyle(fontSize: 13, color: _textMutedColor),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _secondaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.star, color: _accentColor, size: 16),
                      const SizedBox(width: 4),
                      Text(
                        '$_score',
                        style: TextStyle(color: _accentColor, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Game Board
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Left column - Words
                  Expanded(
                    child: ListView.builder(
                      itemCount: _gameWords.length,
                      physics: const BouncingScrollPhysics(),
                      itemBuilder: (context, index) {
                        final word = _gameWords[index];
                        final isMatched = _matchedWords.contains(word['id']);
                        final isSelected = _selectedWordId == word['id'];

                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.only(bottom: 12),
                          child: Material(
                            elevation: isSelected ? 4 : 0,
                            borderRadius: BorderRadius.circular(16),
                            child: InkWell(
                              onTap: isMatched ? null : () => _selectAndSpeak(word['id'], word['word']),
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                                decoration: BoxDecoration(
                                  color: isMatched ? Colors.grey.shade50 : _surfaceColor,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: isSelected ? _primaryColor : Colors.grey.shade200,
                                    width: isSelected ? 2 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: isSelected ? _primaryColor : _primaryColor.withOpacity(0.1),
                                        shape: BoxShape.circle,
                                      ),
                                      child: IconButton(
                                        padding: EdgeInsets.zero,
                                        icon: Icon(
                                          _isSpeaking && isSelected ? Icons.stop : Icons.volume_up,
                                          color: isSelected ? Colors.white : _primaryColor,
                                          size: 20,
                                        ),
                                        onPressed: isMatched ? null : () => _speakWord(word['word']),
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Text(
                                        word['word'],
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                          color: isMatched ? Colors.grey : _textColor,
                                          decoration: isMatched ? TextDecoration.lineThrough : null,
                                        ),
                                      ),
                                    ),
                                    if (isMatched)
                                      const Icon(Icons.check_circle, color: Color(0xFF58CC71), size: 28),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  const SizedBox(width: 16),

                  // Right column - Meanings
                  Expanded(
                    child: ListView.builder(
                      itemCount: _shuffledMeanings.length,
                      physics: const BouncingScrollPhysics(),
                      itemBuilder: (context, index) {
                        final meaningItem = _shuffledMeanings[index];
                        final isUsed = _matchedWords.contains(meaningItem['id']);
                        final isSelected = _selectedMeaning == meaningItem['meaning'];

                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.only(bottom: 12),
                          child: Material(
                            elevation: isSelected ? 4 : 0,
                            borderRadius: BorderRadius.circular(16),
                            child: InkWell(
                              onTap: (isUsed || _selectedWordId == null) ? null : () => _selectMeaning(meaningItem['id'], meaningItem['meaning']),
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                                decoration: BoxDecoration(
                                  color: isUsed ? Colors.grey.shade50 : _surfaceColor,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: isSelected ? _primaryColor : Colors.grey.shade200,
                                    width: isSelected ? 2 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: isUsed ? Colors.grey.shade200 : _secondaryColor.withOpacity(0.1),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Center(
                                        child: Text(
                                          '${index + 1}',
                                          style: TextStyle(
                                            color: isUsed ? Colors.grey : _secondaryColor,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Text(
                                        meaningItem['meaning'],
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w500,
                                          color: isUsed ? Colors.grey : _textColor,
                                          decoration: isUsed ? TextDecoration.lineThrough : null,
                                        ),
                                      ),
                                    ),
                                    if (isUsed)
                                      const Icon(Icons.check_circle, color: Color(0xFF58CC71), size: 24),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Hint
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _secondaryColor.withOpacity(0.05),
              border: Border(top: BorderSide(color: Colors.grey.shade100)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.tips_and_updates, color: _secondaryColor, size: 20),
                const SizedBox(width: 12),
                Text(
                  'Tap a word to hear it, then tap its matching meaning!',
                  style: TextStyle(color: _textMutedColor, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}