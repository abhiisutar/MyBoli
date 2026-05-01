import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../data/letters_data.dart';
import 'letter_writing_screen.dart';

class LetterSelectionScreen extends StatefulWidget {
  final String languageCode;
  final String learningLanguage;
  final String appLanguage;

  const LetterSelectionScreen({
    super.key,
    required this.languageCode,
    required this.learningLanguage,
    required this.appLanguage,
  });

  @override
  State<LetterSelectionScreen> createState() => _LetterSelectionScreenState();
}

class _LetterSelectionScreenState extends State<LetterSelectionScreen> {
  late FlutterTts _flutterTts;
  bool _isSpeaking = false;

  List<LetterData> _allLetters = [];
  List<LetterData> _displayLetters = [];
  String _searchQuery = "";
  String _selectedCategory = "All";

  late ScrollController _scrollController;

  // Modern Color Theme
  final Color _primaryColor = const Color(0xFF059669); // Emerald 600
  final Color _backgroundColor = const Color(0xFFF8FAFC); // Slate 50
  final Color _surfaceColor = Colors.white;
  final Color _textColor = const Color(0xFF0F172A); // Slate 900
  final Color _textMutedColor = const Color(0xFF64748B); // Slate 500

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _initTts();
    _loadLetters();
  }

  Future<void> _initTts() async {
    _flutterTts = FlutterTts();
    await _setTtsLanguage();
    await _flutterTts.setSpeechRate(0.45);
    await _flutterTts.setPitch(1.0);
    await _flutterTts.setVolume(1.0);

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
      'hi': 'hi-IN', 'mr': 'hi-IN', 'ta': 'ta-IN', 'te': 'te-IN',
      'kn': 'kn-IN', 'ml': 'ml-IN', 'bn': 'bn-IN', 'gu': 'gu-IN',
      'pa': 'pa-IN', 'or': 'or-IN', 'en': 'en-US',
    };
    final ttsLang = ttsLanguages[widget.languageCode] ?? 'en-US';
    await _flutterTts.setLanguage(ttsLang);
  }

  Future<void> _speakLetter(String letter, String letterName) async {
    if (_isSpeaking) {
      await _flutterTts.stop();
      setState(() => _isSpeaking = false);
      return;
    }
    setState(() => _isSpeaking = true);
    String textToSpeak = widget.languageCode == 'en' ? letterName : letter;
    await _flutterTts.speak(textToSpeak);
  }

  void _loadLetters() {
    final lettersMap = LettersData.getLettersByLanguage();
    _allLetters = lettersMap[widget.languageCode] ?? lettersMap['en']!;
    setState(() {
      _displayLetters = _allLetters;
    });
  }

  List<LetterData> get _filteredLetters {
    var letters = _allLetters;
    if (_selectedCategory != "All") {
      letters = letters.where((l) => l.category == _selectedCategory).toList();
    }
    if (_searchQuery.isNotEmpty) {
      letters = letters.where((letter) =>
      letter.character.contains(_searchQuery) ||
          letter.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          letter.transliteration.toLowerCase().contains(_searchQuery.toLowerCase())
      ).toList();
    }
    return letters;
  }

  void _openLetterPractice(LetterData letter) {
    if (_isSpeaking) _flutterTts.stop();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LetterWritingScreen(
          letter: letter.character,
          targetLetter: letter.character,
          languageCode: widget.languageCode,
          onComplete: () {
            Navigator.pop(context);
            _showSuccessDialog(letter);
          },
        ),
      ),
    );
  }

  void _showSuccessDialog(LetterData letter) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: _surfaceColor,
            borderRadius: BorderRadius.circular(32),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 24,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.emoji_events_rounded, color: Colors.green, size: 64),
              ),
              const SizedBox(height: 24),
              Text(
                'Great Job! 🎉',
                style: TextStyle(
                  color: _textColor,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'You mastered "${letter.character}"',
                style: TextStyle(color: _textMutedColor, fontSize: 16, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primaryColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text('Continue', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _flutterTts.stop();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filteredLetters = _filteredLetters;

    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: AppBar(
        title: Text(
          'Letters',
          style: TextStyle(
            color: _textColor,
            fontWeight: FontWeight.w800,
            fontSize: 22,
            letterSpacing: -0.5,
          ),
        ),
        surfaceTintColor: Colors.transparent,
        backgroundColor: _surfaceColor,
        elevation: 0,
        scrolledUnderElevation: 2,
        shadowColor: Colors.black.withOpacity(0.1),
        centerTitle: true,
        iconTheme: IconThemeData(color: _textColor),
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Container(
              decoration: BoxDecoration(
                color: _surfaceColor,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: TextField(
                style: TextStyle(color: _textColor, fontSize: 16),
                decoration: InputDecoration(
                  hintText: 'Search letters...',
                  hintStyle: TextStyle(color: Colors.grey.shade400),
                  prefixIcon: Icon(Icons.search_rounded, color: _primaryColor, size: 24),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                ),
                onChanged: (value) => setState(() => _searchQuery = value),
              ),
            ),
          ),

          // Category Filter
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: _surfaceColor,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8, offset: const Offset(0, 2))
              ],
            ),
            child: Row(
              children: [
                _buildFilterChip('All', Icons.grid_view_rounded),
                _buildFilterChip('Vowels', Icons.record_voice_over_rounded),
                _buildFilterChip('Consonants', Icons.text_fields_rounded),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Stats
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${filteredLetters.length} letters',
                  style: TextStyle(color: _textMutedColor, fontSize: 14, fontWeight: FontWeight.w600),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _selectedCategory,
                    style: TextStyle(color: _primaryColor, fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Letter Grid
          Expanded(
            child: filteredLetters.isEmpty
                ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(color: Colors.grey.shade200, shape: BoxShape.circle),
                    child: Icon(Icons.search_off_rounded, size: 48, color: Colors.grey.shade500),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No letters found',
                    style: TextStyle(color: _textMutedColor, fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            )
                : GridView.builder(
              controller: _scrollController,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: 0.5,
              ),
              itemCount: filteredLetters.length,
              itemBuilder: (context, index) {
                final letter = filteredLetters[index];
                return _buildLetterCard(letter);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, IconData icon) {
    final isSelected = _selectedCategory == label;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedCategory = label),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? _primaryColor : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: isSelected ? Colors.white : _textMutedColor),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isSelected ? Colors.white : _textMutedColor,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLetterCard(LetterData letter) {
    return GestureDetector(
      onTap: () => _openLetterPractice(letter),
      child: Container(
        decoration: BoxDecoration(
          color: _surfaceColor,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
          border: Border.all(
            color: Colors.grey.shade100,
            width: 1.5,
          ),
        ),
        child: Stack(
          children: [
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4), // Added a little horizontal padding
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min, // Ensures it only takes needed space
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          letter.character,
                          style: TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.w700,
                            color: _primaryColor,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: _backgroundColor,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        letter.transliteration,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _textMutedColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            Positioned(
              top: 6,
              right: 6,
              child: GestureDetector(
                onTap: () => _speakLetter(letter.character, letter.name),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _isSpeaking ? Icons.stop_rounded : Icons.volume_up_rounded,
                    size: 14,
                    color: _primaryColor,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}