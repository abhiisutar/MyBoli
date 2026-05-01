import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // Added for Clipboard functionality
import 'package:translator/translator.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../../l10n/app_localizations.dart';

class TranslatorPage extends StatefulWidget {
  final String selectedLanguage;      // Learning language
  final String languageCode;          // Learning language code
  final String appLanguage;           // App UI language
  final String appLanguageCode;       // App UI language code

  const TranslatorPage({
    super.key,
    required this.selectedLanguage,
    required this.languageCode,
    required this.appLanguage,
    required this.appLanguageCode,
  });

  @override
  State<TranslatorPage> createState() => _TranslatorPageState();
}

class _TranslatorPageState extends State<TranslatorPage> {
  final TextEditingController _controller = TextEditingController();
  final translator = GoogleTranslator();
  final FlutterTts _flutterTts = FlutterTts();

  String output = "";
  bool _isTranslating = false;
  bool _isReversed = false;
  bool _isSpeaking = false;

  late String selectedLearningLang;
  late String selectedLearningLangCode;
  late String selectedAppLang;

  // Modern Color Theme
  final Color _primaryColor = const Color(0xFF059669); // Emerald 600
  final Color _backgroundColor = const Color(0xFFF8FAFC); // Slate 50
  final Color _surfaceColor = Colors.white;
  final Color _textColor = const Color(0xFF0F172A); // Slate 900
  final Color _textMutedColor = const Color(0xFF64748B); // Slate 500

  final Map<String, String> ttsLanguageCodes = {
    "mr": "mr-IN",
    "hi": "hi-IN",
    "kn": "kn-IN",
    "ta": "ta-IN",
    "ml": "ml-IN",
    "bn": "bn-IN",
    "te": "te-IN",
    "pa": "pa-IN",
    "or": "or-IN",
    "gu": "gu-IN",
  };

  @override
  void initState() {
    super.initState();
    selectedLearningLang = widget.selectedLanguage;
    selectedLearningLangCode = widget.languageCode;
    selectedAppLang = widget.appLanguage;
    _initTts();
  }

  Future<void> _initTts() async {
    await _flutterTts.setVolume(1.0);
    await _flutterTts.setSpeechRate(0.5);
    await _flutterTts.setPitch(1.0);

    _flutterTts.setCompletionHandler(() {
      if (mounted) setState(() => _isSpeaking = false);
    });

    _flutterTts.setErrorHandler((msg) {
      print("TTS Error: $msg");
      if (mounted) setState(() => _isSpeaking = false);
    });
  }

  Future<void> _speakTranslation() async {
    if (output.isEmpty || output == "Translation failed") return;
    setState(() => _isSpeaking = true);

    String languageForTts = _isReversed ? "en-US" : (ttsLanguageCodes[selectedLearningLangCode] ?? "en-US");
    await _flutterTts.setLanguage(languageForTts);
    await _flutterTts.speak(output);
  }

  Future<void> _stopSpeaking() async {
    await _flutterTts.stop();
    setState(() => _isSpeaking = false);
  }

  Future<void> translateText() async {
    if (_controller.text.trim().isEmpty) return;

    setState(() => _isTranslating = true);

    try {
      var translation = await translator.translate(
        _controller.text,
        // Fixed translation direction logic when swapped
        to: _isReversed ? 'en' : selectedLearningLangCode,
      );

      setState(() {
        output = translation.text;
        _isTranslating = false;
      });
    } catch (e) {
      setState(() {
        output = "Translation failed";
        _isTranslating = false;
      });
    }
  }

  void _swapLanguages() {
    setState(() {
      _isReversed = !_isReversed;
      output = "";
      _controller.clear();
      if (_isSpeaking) _stopSpeaking();
    });
  }

  void _copyToClipboard() {
    if (output.isNotEmpty && output != "Translation failed") {
      Clipboard.setData(ClipboardData(text: output));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Copied to clipboard!',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          backgroundColor: _primaryColor,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }
  }

  void _showLanguageSelector() {
    final List<Map<String, String>> languages = [
      {"name": "Marathi", "code": "mr"},
      {"name": "Hindi", "code": "hi"},
      {"name": "Kannada", "code": "kn"},
      {"name": "Tamil", "code": "ta"},
      {"name": "Malayalam", "code": "ml"},
      {"name": "Bengali", "code": "bn"},
      {"name": "Telugu", "code": "te"},
      {"name": "Punjabi", "code": "pa"},
      {"name": "Odia", "code": "or"},
      {"name": "Gujarati", "code": "gu"},
    ];

    final t = AppLocalizations.of(context)!;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.65,
          decoration: BoxDecoration(
            color: _surfaceColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 16),
                width: 48,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                t.selectLanguageToLearn,
                style: TextStyle(
                  color: _textColor,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  itemCount: languages.length,
                  itemBuilder: (context, index) {
                    final lang = languages[index];
                    final isSelected = selectedLearningLang == lang["name"];
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      child: ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: isSelected ? _primaryColor : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        tileColor: isSelected ? _primaryColor.withOpacity(0.05) : Colors.transparent,
                        leading: CircleAvatar(
                          backgroundColor: isSelected ? _primaryColor : Colors.grey.shade100,
                          child: Text(
                            lang["name"]![0],
                            style: TextStyle(
                              color: isSelected ? Colors.white : _primaryColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(
                          lang["name"]!,
                          style: TextStyle(
                            color: isSelected ? _primaryColor : _textColor,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                          ),
                        ),
                        trailing: isSelected
                            ? Icon(Icons.check_circle_rounded, color: _primaryColor)
                            : null,
                        onTap: () {
                          setState(() {
                            selectedLearningLang = lang["name"]!;
                            selectedLearningLangCode = lang["code"]!;
                            output = "";
                            _controller.clear();
                          });
                          Navigator.pop(context);
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _flutterTts.stop();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: AppBar(
        backgroundColor: _surfaceColor,
        elevation: 0,
        scrolledUnderElevation: 2,
        shadowColor: Colors.black.withOpacity(0.1),
        leadingWidth: 140,
        leading: Padding(
          padding: const EdgeInsets.only(left: 20),
          child: Center(
            child: Image.asset(
              'assets/images/mb_logo.png',
              height: 22,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => Text(
                'MyBoli',
                style: TextStyle(
                  color: _primaryColor,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
            ),
          ),
        ),
        actions: [
          GestureDetector(
            onTap: _showLanguageSelector,
            child: Container(
              margin: const EdgeInsets.only(right: 20, top: 8, bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: _primaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _primaryColor.withOpacity(0.2)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.translate_rounded, color: _primaryColor, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    selectedLearningLang,
                    style: TextStyle(
                      color: _primaryColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              // Modern Language Swapper Pill
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                decoration: BoxDecoration(
                  color: _surfaceColor,
                  borderRadius: BorderRadius.circular(32),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: !_isReversed ? _showLanguageSelector : null,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: !_isReversed ? _primaryColor.withOpacity(0.1) : Colors.transparent,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Center(
                            child: Text(
                              _isReversed ? selectedLearningLang : t.english,
                              style: TextStyle(
                                color: !_isReversed ? _primaryColor : _textMutedColor,
                                fontWeight: !_isReversed ? FontWeight.w800 : FontWeight.w600,
                                fontSize: 15,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.swap_horiz_rounded, color: _primaryColor, size: 28),
                      onPressed: _swapLanguages,
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: _isReversed ? _showLanguageSelector : null,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: _isReversed ? _primaryColor.withOpacity(0.1) : Colors.transparent,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Center(
                            child: Text(
                              _isReversed ? t.english : selectedLearningLang,
                              style: TextStyle(
                                color: _isReversed ? _primaryColor : _textMutedColor,
                                fontWeight: _isReversed ? FontWeight.w800 : FontWeight.w600,
                                fontSize: 15,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Input Box
              Expanded(
                flex: 5,
                child: Container(
                  decoration: BoxDecoration(
                    color: _surfaceColor,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 16,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                        child: Text(
                          _isReversed ? selectedLearningLang : t.english,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: _primaryColor,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      Divider(color: Colors.grey.shade100, height: 1, thickness: 1.5),
                      Expanded(
                        child: TextField(
                          controller: _controller,
                          maxLines: null,
                          expands: true,
                          style: TextStyle(color: _textColor, fontSize: 18, height: 1.4),
                          decoration: InputDecoration(
                            hintText: 'Type text to translate...',
                            hintStyle: TextStyle(color: Colors.grey.shade400),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.all(20),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // Translate Button
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _isTranslating ? null : translateText,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primaryColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    shadowColor: _primaryColor.withOpacity(0.4),
                  ),
                  child: _isTranslating
                      ? const SizedBox(
                    height: 24,
                    width: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                      : Text(
                    t.translate,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // Output Box
              Expanded(
                flex: 6,
                child: Container(
                  decoration: BoxDecoration(
                    color: _surfaceColor,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 16,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _isReversed ? t.english : selectedLearningLang,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                                color: _primaryColor,
                                letterSpacing: 0.5,
                              ),
                            ),
                            Row(
                              children: [
                                if (output.isNotEmpty && output != "Translation failed")
                                  IconButton(
                                    icon: Icon(
                                      Icons.copy_rounded,
                                      color: _textMutedColor,
                                      size: 20,
                                    ),
                                    onPressed: _copyToClipboard,
                                    tooltip: "Copy Text",
                                  ),
                                if (output.isNotEmpty && output != "Translation failed")
                                  Container(
                                    margin: const EdgeInsets.only(left: 4),
                                    decoration: BoxDecoration(
                                      color: _isSpeaking ? _primaryColor : _primaryColor.withOpacity(0.1),
                                      shape: BoxShape.circle,
                                    ),
                                    child: IconButton(
                                      icon: Icon(
                                        _isSpeaking ? Icons.stop_rounded : Icons.volume_up_rounded,
                                        color: _isSpeaking ? Colors.white : _primaryColor,
                                        size: 20,
                                      ),
                                      onPressed: _isSpeaking ? _stopSpeaking : _speakTranslation,
                                      tooltip: "Listen",
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Divider(color: Colors.grey.shade100, height: 1, thickness: 1.5),
                      Expanded(
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.all(20),
                          child: SelectableText(
                            output.isEmpty ? 'Translation will appear here...' : output,
                            style: TextStyle(
                              color: output.isEmpty ? Colors.grey.shade400 : _primaryColor,
                              fontSize: 22,
                              fontWeight: output.isEmpty ? FontWeight.w500 : FontWeight.w700,
                              height: 1.4,
                            ),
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
    );
  }
}