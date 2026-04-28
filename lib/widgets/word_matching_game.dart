import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:audioplayers/audioplayers.dart';
import '../services/word_matching_service.dart';

class WordMatchingGame extends StatefulWidget {
  final String learningLanguageCode;
  final String learningLanguageName;
  final String appLanguage;
  final VoidCallback onGameComplete;

  const WordMatchingGame({
    super.key,
    required this.learningLanguageCode,
    required this.learningLanguageName,
    required this.appLanguage,
    required this.onGameComplete,
  });

  @override
  State<WordMatchingGame> createState() => _WordMatchingGameState();
}

class _WordMatchingGameState extends State<WordMatchingGame> {
  final WordMatchingService _service = WordMatchingService();
  final AudioPlayer _audioPlayer = AudioPlayer();
  final FlutterTts _flutterTts = FlutterTts();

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

  // New: select word AND play sound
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
          content: Text('❌ Correct: ${originalWord['meaning']}'),
          duration: const Duration(seconds: 1),
          backgroundColor: Colors.red,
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
      return const Scaffold(
        backgroundColor: Color(0xFF0A0F0D),
        body: Center(child: CircularProgressIndicator(color: Colors.orange)),
      );
    }

    if (_gameWords.isEmpty) {
      return Scaffold(
        backgroundColor: const Color(0xFF0A0F0D),
        appBar: AppBar(
          title: const Text('Word Matching Game', style: TextStyle(color: Colors.white)),
          backgroundColor: const Color(0xFF1A2A30),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: Colors.orange.withOpacity(0.1), shape: BoxShape.circle),
                child: const Icon(Icons.chat_bubble_outline, size: 60, color: Colors.orange),
              ),
              const SizedBox(height: 24),
              Text(
                'No words learned yet!',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.grey.shade300),
              ),
              const SizedBox(height: 12),
              Text(
                'Chat with the bot to learn ${widget.learningLanguageName} words',
                style: TextStyle(color: Colors.grey.shade500, fontSize: 14),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              ElevatedButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.chat),
                label: const Text('Go to Chatbot'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_gameCompleted) {
      return Scaffold(
        backgroundColor: const Color(0xFF0A0F0D),
        appBar: AppBar(
          title: const Text('Word Matching Game', style: TextStyle(color: Colors.white)),
          backgroundColor: const Color(0xFF1A2A30),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: Center(
          child: Container(
            margin: const EdgeInsets.all(24),
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [Colors.green.shade700, Colors.green.shade500]),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.emoji_events, size: 64, color: Colors.white),
                const SizedBox(height: 16),
                Text('🎉 Perfect! 🎉', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
                const SizedBox(height: 8),
                Text('You matched $_score words correctly!', style: const TextStyle(color: Colors.white70, fontSize: 16)),
                const SizedBox(height: 4),
                Text('Attempts: $_attempts', style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 14)),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _resetGame,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                        ),
                        child: const Text('Play Again'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.green,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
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
      backgroundColor: const Color(0xFF0A0F0D),
      appBar: AppBar(
        title: Text('Match ${widget.learningLanguageName} Words', style: const TextStyle(color: Colors.white, fontSize: 16)),
        backgroundColor: const Color(0xFF1A2A30),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Match the words', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.grey.shade400)),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: Colors.orange.withOpacity(0.2), borderRadius: BorderRadius.circular(20)),
                      child: Text('$_score/${_gameWords.length}', style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold, fontSize: 12)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: _score / _gameWords.length,
                  backgroundColor: Colors.grey.shade800,
                  valueColor: const AlwaysStoppedAnimation<Color>(Colors.orange),
                  minHeight: 4,
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Left column – words (tappable to select AND hear)
                  Expanded(
                    child: ListView.builder(
                      itemCount: _gameWords.length,
                      padding: EdgeInsets.zero,
                      itemBuilder: (context, index) {
                        final word = _gameWords[index];
                        final isMatched = _matchedWords.contains(word['id']);
                        final isSelected = _selectedWordId == word['id'];
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.only(bottom: 10),
                          child: Material(
                            color: isMatched ? Colors.green.withOpacity(0.15) : (isSelected ? Colors.orange.withOpacity(0.2) : const Color(0xFF1A2A30)),
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              onTap: isMatched ? null : () => _selectAndSpeak(word['id'], word['word']),
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isMatched ? Colors.green : (isSelected ? Colors.orange : Colors.grey.shade800),
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    if (!isMatched)
                                      GestureDetector(
                                        onTap: () => _speakWord(word['word']), // optional extra speaker
                                        child: Container(
                                          width: 32, height: 32,
                                          decoration: BoxDecoration(color: isSelected ? Colors.orange : Colors.grey.shade800, shape: BoxShape.circle),
                                          child: Icon(_isSpeaking ? Icons.stop : Icons.volume_up, size: 16, color: isSelected ? Colors.white : Colors.orange),
                                        ),
                                      ),
                                    if (isMatched) const Icon(Icons.check_circle, color: Colors.green, size: 22),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        word['word'],
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w500,
                                          color: isMatched ? Colors.green : Colors.white,
                                          decoration: isMatched ? TextDecoration.lineThrough : null,
                                        ),
                                      ),
                                    ),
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
                  // Right column – meanings
                  Expanded(
                    child: ListView.builder(
                      itemCount: _shuffledMeanings.length,
                      padding: EdgeInsets.zero,
                      itemBuilder: (context, index) {
                        final meaningItem = _shuffledMeanings[index];
                        final isUsed = _matchedWords.contains(meaningItem['id']);
                        final isSelected = _selectedMeaning == meaningItem['meaning'];
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.only(bottom: 10),
                          child: Material(
                            color: isUsed ? Colors.grey.shade800.withOpacity(0.3) : (isSelected ? Colors.orange.withOpacity(0.2) : const Color(0xFF1A2A30)),
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              onTap: isUsed || _selectedWordId == null ? null : () => _selectMeaning(meaningItem['id'], meaningItem['meaning']),
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isUsed ? Colors.grey.shade700 : (isSelected ? Colors.orange : Colors.grey.shade800),
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 32, height: 32,
                                      decoration: BoxDecoration(color: isUsed ? Colors.grey.shade700 : (isSelected ? Colors.orange : Colors.grey.shade800), shape: BoxShape.circle),
                                      child: Center(child: Text(String.fromCharCode(65 + index), style: TextStyle(color: isUsed ? Colors.grey : (isSelected ? Colors.white : Colors.orange), fontSize: 12, fontWeight: FontWeight.bold))),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(child: Text(meaningItem['meaning'], style: TextStyle(fontSize: 15, color: isUsed ? Colors.grey : Colors.white, decoration: isUsed ? TextDecoration.lineThrough : null))),
                                    if (isUsed) const Icon(Icons.check_circle, color: Colors.green, size: 18),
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
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: const Color(0xFF1A2A30), borderRadius: const BorderRadius.vertical(top: Radius.circular(16))),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.touch_app, size: 16, color: Colors.grey.shade500),
                const SizedBox(width: 8),
                Text('Tap a word to hear & select it, then tap its meaning', style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}