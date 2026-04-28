import 'package:flutter/material.dart';
import 'package:translator/translator.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../../l10n/app_localizations.dart';

class TranslatorPage extends StatefulWidget {
  final String selectedLanguage;      // Learning language
  final String languageCode;          // Learning language code
  final String appLanguage;           // ✅ App UI language
  final String appLanguageCode;       // ✅ App UI language code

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
      setState(() => _isSpeaking = false);
    });

    _flutterTts.setErrorHandler((msg) {
      print("TTS Error: $msg");
      setState(() => _isSpeaking = false);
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
    if (_controller.text.isEmpty) return;

    setState(() => _isTranslating = true);

    try {
      var translation = await translator.translate(
        _controller.text,
        to: selectedLearningLangCode,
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
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                t.selectLanguageToLearn,
                style: const TextStyle(color: Color(0xFF2E7D32), fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              const Divider(color: Color(0xFFE8F5E9)),
              Expanded(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: languages.length,
                  itemBuilder: (context, index) {
                    final lang = languages[index];
                    final isSelected = selectedLearningLang == lang["name"];
                    return ListTile(
                      title: Text(
                        lang["name"]!,
                        style: TextStyle(
                          color: isSelected ? const Color(0xFF2E7D32) : Colors.black87,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                      trailing: isSelected
                          ? const Icon(Icons.check_circle, color: Color(0xFF2E7D32))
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFF2E7D32),
        title: Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.translate, color: Colors.white, size: 14),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          selectedLearningLang,
                          style: const TextStyle(color: Colors.white, fontSize: 12),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.language, color: Colors.white),
                onPressed: _showLanguageSelector,
                tooltip: "Change Language",
              ),
            ],
          ),
        ),
        centerTitle: true,
      ),
      backgroundColor: const Color(0xFFF1F8E9),
      body: Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // Language Selector Row
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: const Color(0xFFE8F5E9)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: !_isReversed ? _showLanguageSelector : null,
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: !_isReversed ? const Color(0xFF2E7D32) : Colors.transparent,
                          borderRadius: BorderRadius.circular(25),
                        ),
                        child: Center(
                          child: Text(
                            _isReversed ? selectedLearningLang : t.english,
                            style: TextStyle(
                              color: !_isReversed ? Colors.white : Colors.grey,
                              fontWeight: !_isReversed ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.swap_horiz, color: Color(0xFF2E7D32)),
                    onPressed: _swapLanguages,
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: _isReversed ? _showLanguageSelector : null,
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: _isReversed ? const Color(0xFF2E7D32) : Colors.transparent,
                          borderRadius: BorderRadius.circular(25),
                        ),
                        child: Center(
                          child: Text(
                            _isReversed ? t.english : selectedLearningLang,
                            style: TextStyle(
                              color: _isReversed ? Colors.white : Colors.grey,
                              fontWeight: _isReversed ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Input Box
            Expanded(
              flex: 2,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE8F5E9)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        _isReversed ? selectedLearningLang : t.english,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Color(0xFF2E7D32),
                        ),
                      ),
                    ),
                    const Divider(color: Color(0xFFE8F5E9), height: 1),
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        maxLines: null,
                        expands: true,
                        style: const TextStyle(color: Colors.black87, fontSize: 16),
                        decoration: const InputDecoration(
                          hintText: 'Type something to translate...',
                          hintStyle: TextStyle(color: Colors.grey),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.all(12),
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
              child: ElevatedButton(
                onPressed: _isTranslating ? null : translateText,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2E7D32),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                child: _isTranslating
                    ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                )
                    : Text(t.translate, style: const TextStyle(fontSize: 18, color: Colors.white)),
              ),
            ),

            const SizedBox(height: 20),

            // Output Box
            Expanded(
              flex: 2,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE8F5E9)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _isReversed ? t.english : selectedLearningLang,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: Color(0xFF2E7D32),
                            ),
                          ),
                          Row(
                            children: [
                              if (output.isNotEmpty && output != "Translation failed")
                                IconButton(
                                  icon: Icon(
                                    _isSpeaking ? Icons.stop : Icons.volume_up,
                                    color: const Color(0xFF2E7D32),
                                    size: 24,
                                  ),
                                  onPressed: _isSpeaking ? _stopSpeaking : _speakTranslation,
                                ),
                              if (output.isNotEmpty && output != "Translation failed")
                                IconButton(
                                  icon: const Icon(Icons.copy, color: Color(0xFF2E7D32), size: 20),
                                  onPressed: () {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Copied to clipboard!')),
                                    );
                                  },
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const Divider(color: Color(0xFFE8F5E9), height: 1),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(12),
                        child: SelectableText(
                          output.isEmpty ? 'Translation will appear here...' : output,
                          style: const TextStyle(
                            color: Colors.black87,
                            fontSize: 20,
                            fontWeight: FontWeight.w500,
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
    );
  }
}