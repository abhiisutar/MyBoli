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

class _WordMatchingGameState extends State<WordMatchingGame> {
  final WordMatchingService _service = WordMatchingService();
  final AudioPlayer _audioPlayer = AudioPlayer();
  final FlutterTts _flutterTts = FlutterTts();

  // Modern Color Theme
  final Color _primaryColor = const Color(0xFF059669); // Emerald 600
  final Color _backgroundColor = const Color(0xFFF8FAFC); // Slate 50
  final Color _surfaceColor = Colors.white;
  final Color _textColor = const Color(0xFF0F172A); // Slate 900
  final Color _textMutedColor = const Color(0xFF64748B); // Slate 500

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

  static const int _maxWordsPerGame = 6;  // Limit to 6 words per session

  @override
  void initState() {
    super.initState();
    _initTts();
    _loadWords();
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

    // Pick random subset (up to _maxWordsPerGame)
    final shuffled = List.of(_allWords)..shuffle();
    _gameWords = shuffled.take(_maxWordsPerGame).toList();

    _shuffledMeanings = _gameWords.map((w) => ({
      'id': w['id'],
      'meaning': w['meaning'],
    })).toList()..shuffle();

    setState(() => _isLoading = false);
  }

  void _playCorrectSound() async {
    try { await _audioPlayer.play(AssetSource('sounds/correct.mp3')); } catch (_) {}
  }

  void _playWrongSound() async {
    try { await _audioPlayer.play(AssetSource('sounds/wrong.mp3')); } catch (_) {}
  }

  // select word AND play sound
  void _selectAndSpeak(String wordId, String wordText) {
    if (_matchedWords.contains(wordId)) return;
    setState(() {
      _selectedWordId = _selectedWordId == wordId ? null : wordId;
      _selectedMeaning = null;
    });
    _speakWord(wordText);   // Play pronunciation
  }

  void _selectMeaning(String meaningId, String meaningText) {
    if (_selectedWordId == null) return;
    setState(() {
      _selectedMeaning = meaningText;
      _attempts++;
    });
    Future.delayed(const Duration(milliseconds: 300), () {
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
      _playCorrectSound();
      _service.updateWordStrength(wordId, true);

      final remainingWords = _gameWords.where((w) => !_matchedWords.contains(w['id'])).toList();
      setState(() {
        _shuffledMeanings = remainingWords.map((w) => ({
          'id': w['id'],
          'meaning': w['meaning'],
        })).toList()..shuffle();
      });

      if (_matchedWords.length == _gameWords.length) {
        setState(() => _gameCompleted = true);
        widget.onGameComplete();
      }
    } else {
      _playWrongSound();
      _service.updateWordStrength(wordId, false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '❌ Correct meaning is: ${originalWord['meaning']}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          duration: const Duration(seconds: 2),
          backgroundColor: Colors.redAccent,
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
    // Reshuffle a new random subset of words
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

    if (_gameWords.isEmpty) {
      return Scaffold(
        backgroundColor: _backgroundColor,
        appBar: AppBar(
          title: Text(
              'Word Matching',
              style: TextStyle(color: _textColor, fontWeight: FontWeight.w800, letterSpacing: -0.5)
          ),
          backgroundColor: _surfaceColor,
          elevation: 0,
          scrolledUnderElevation: 2,
          iconTheme: IconThemeData(color: _textColor),
          centerTitle: true,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                      color: _primaryColor.withOpacity(0.1),
                      shape: BoxShape.circle
                  ),
                  child: Icon(Icons.chat_bubble_outline_rounded, size: 64, color: _primaryColor),
                ),
                const SizedBox(height: 32),
                Text(
                  'No words learned yet!',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: _textColor),
                ),
                const SizedBox(height: 12),
                Text(
                  'Chat with the tutor to learn new ${widget.learningLanguageName} words before playing.',
                  style: TextStyle(color: _textMutedColor, fontSize: 16, height: 1.4),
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
                          selectedLanguage: widget.learningLanguageName,
                          languageCode: widget.learningLanguageCode,
                          appLanguage: widget.appLanguage,
                          appLanguageCode: widget.appLanguageCode,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.chat_rounded, size: 20),
                    label: const Text('Go to Chatbot', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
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
        appBar: AppBar(
          title: Text(
              'Word Matching',
              style: TextStyle(color: _textColor, fontWeight: FontWeight.w800, letterSpacing: -0.5)
          ),
          backgroundColor: _surfaceColor,
          elevation: 0,
          iconTheme: IconThemeData(color: _textColor),
          centerTitle: true,
        ),
        body: Center(
          child: Container(
            margin: const EdgeInsets.all(24),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_primaryColor, const Color(0xFF047857)],
              ),
              borderRadius: BorderRadius.circular(32),
              boxShadow: [
                BoxShadow(
                  color: _primaryColor.withOpacity(0.3),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                )
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.emoji_events_rounded, size: 72, color: Colors.white),
                ),
                const SizedBox(height: 24),
                const Text(
                    '🎉 Perfect! 🎉',
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: -0.5)
                ),
                const SizedBox(height: 12),
                Text(
                    'You matched $_score words correctly!',
                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w500)
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                      'Attempts: $_attempts',
                      style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)
                  ),
                ),
                const SizedBox(height: 40),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _resetGame,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white, width: 2),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        child: const Text('Play Again', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: _primaryColor,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        child: const Text('Exit', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ChatbotPage(
                          selectedLanguage: widget.learningLanguageName,
                          languageCode: widget.learningLanguageCode,
                          appLanguage: widget.appLanguage,
                          appLanguageCode: widget.appLanguageCode,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.chat_rounded, color: Colors.white70),
                    label: const Text(
                      'Chat with Tutor to learn more',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                  ),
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
            'Match ${widget.learningLanguageName} Words',
            style: TextStyle(color: _textColor, fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.5)
        ),
        backgroundColor: _surfaceColor,
        elevation: 0,
        scrolledUnderElevation: 2,
        shadowColor: Colors.black.withOpacity(0.1),
        iconTheme: IconThemeData(color: _textColor),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Progress Section
          Container(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            decoration: BoxDecoration(
              color: _surfaceColor,
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))
              ],
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                        'Match the words',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _textMutedColor)
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                          color: _primaryColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20)
                      ),
                      child: Text(
                          '$_score / ${_gameWords.length}',
                          style: TextStyle(color: _primaryColor, fontWeight: FontWeight.w800, fontSize: 13)
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: _score / _gameWords.length,
                    backgroundColor: Colors.grey.shade200,
                    valueColor: AlwaysStoppedAnimation<Color>(_primaryColor),
                    minHeight: 8,
                  ),
                ),
              ],
            ),
          ),

          // Game Board
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Left column – words (tappable to select AND hear)
                  Expanded(
                    child: ListView.builder(
                      itemCount: _gameWords.length,
                      physics: const BouncingScrollPhysics(),
                      padding: EdgeInsets.zero,
                      itemBuilder: (context, index) {
                        final word = _gameWords[index];
                        final isMatched = _matchedWords.contains(word['id']);
                        final isSelected = _selectedWordId == word['id'];

                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: isMatched ? Colors.green.shade50 : (isSelected ? _primaryColor.withOpacity(0.1) : _surfaceColor),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isMatched ? Colors.green.shade300 : (isSelected ? _primaryColor : Colors.grey.shade200),
                              width: isSelected || isMatched ? 2 : 1.5,
                            ),
                            boxShadow: isMatched || isSelected ? [] : [
                              BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8, offset: const Offset(0, 2))
                            ],
                          ),
                          child: InkWell(
                            onTap: isMatched ? null : () => _selectAndSpeak(word['id'], word['word']),
                            borderRadius: BorderRadius.circular(16),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                              child: Row(
                                children: [
                                  if (!isMatched)
                                    GestureDetector(
                                      onTap: () => _speakWord(word['word']),
                                      child: Container(
                                        width: 36, height: 36,
                                        decoration: BoxDecoration(
                                            color: isSelected ? _primaryColor : _primaryColor.withOpacity(0.1),
                                            shape: BoxShape.circle
                                        ),
                                        child: Icon(
                                            _isSpeaking && isSelected ? Icons.stop_rounded : Icons.volume_up_rounded,
                                            size: 18,
                                            color: isSelected ? Colors.white : _primaryColor
                                        ),
                                      ),
                                    ),
                                  if (isMatched)
                                    const Padding(
                                      padding: EdgeInsets.only(left: 6, right: 8),
                                      child: Icon(Icons.check_circle_rounded, color: Colors.green, size: 24),
                                    ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      word['word'],
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: isMatched || isSelected ? FontWeight.w700 : FontWeight.w600,
                                        color: isMatched ? Colors.green.shade700 : _textColor,
                                        decoration: isMatched ? TextDecoration.lineThrough : null,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 16),

                  // Right column – meanings
                  Expanded(
                    child: ListView.builder(
                      itemCount: _shuffledMeanings.length,
                      physics: const BouncingScrollPhysics(),
                      padding: EdgeInsets.zero,
                      itemBuilder: (context, index) {
                        final meaningItem = _shuffledMeanings[index];
                        final isUsed = _matchedWords.contains(meaningItem['id']);
                        final isSelected = _selectedMeaning == meaningItem['meaning'];

                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: isUsed ? Colors.grey.shade100 : (isSelected ? _primaryColor.withOpacity(0.1) : _surfaceColor),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isUsed ? Colors.grey.shade300 : (isSelected ? _primaryColor : Colors.grey.shade200),
                              width: isSelected ? 2 : 1.5,
                            ),
                            boxShadow: isUsed || isSelected ? [] : [
                              BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8, offset: const Offset(0, 2))
                            ],
                          ),
                          child: InkWell(
                            onTap: isUsed || _selectedWordId == null ? null : () => _selectMeaning(meaningItem['id'], meaningItem['meaning']),
                            borderRadius: BorderRadius.circular(16),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                              child: Row(
                                children: [
                                  Container(
                                    width: 36, height: 36,
                                    decoration: BoxDecoration(
                                        color: isUsed ? Colors.grey.shade200 : (isSelected ? _primaryColor : _primaryColor.withOpacity(0.1)),
                                        shape: BoxShape.circle
                                    ),
                                    child: Center(
                                        child: Text(
                                            String.fromCharCode(65 + index),
                                            style: TextStyle(
                                                color: isUsed ? Colors.grey.shade500 : (isSelected ? Colors.white : _primaryColor),
                                                fontSize: 14,
                                                fontWeight: FontWeight.w800
                                            )
                                        )
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                      child: Text(
                                          meaningItem['meaning'],
                                          style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: isUsed || isSelected ? FontWeight.w600 : FontWeight.w500,
                                              color: isUsed ? Colors.grey.shade400 : _textColor,
                                              decoration: isUsed ? TextDecoration.lineThrough : null
                                          )
                                      )
                                  ),
                                  if (isUsed)
                                    const Icon(Icons.check_circle_rounded, color: Colors.green, size: 20),
                                ],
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

          // Bottom Hint Bar
          Container(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
            decoration: BoxDecoration(
              color: _surfaceColor,
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 16, offset: const Offset(0, -4))
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.touch_app_rounded, size: 20, color: _primaryColor.withOpacity(0.7)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Tap a word to hear & select it, then tap its matching meaning.',
                    style: TextStyle(color: _textMutedColor, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}