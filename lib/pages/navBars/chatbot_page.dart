import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../services/word_matching_service.dart';
import '../../env_config.dart';

class Language {
  final String name;
  final String code;
  final String greeting;
  final String script;

  Language({
    required this.name,
    required this.code,
    required this.greeting,
    required this.script,
  });
}

class ChatbotPage extends StatefulWidget {
  final String selectedLanguage;
  final String languageCode;
  final String appLanguage;
  final String appLanguageCode;
  final Function(Locale)? onLocaleChanged;

  const ChatbotPage({
    super.key,
    required this.selectedLanguage,
    required this.languageCode,
    required this.appLanguage,
    required this.appLanguageCode,
    this.onLocaleChanged,
  });

  @override
  State<ChatbotPage> createState() => _ChatbotPageState();
}

class _ChatbotPageState extends State<ChatbotPage>
    with TickerProviderStateMixin {
  final TextEditingController _controller = TextEditingController();
  List<Map<String, String>> _messages = [];
  bool _isLoading = false;
  final ScrollController _scrollController = ScrollController();

  // FIX #6: Move API key out of source.
  final String _apiKey = EnvConfig.groqApiKey;
  final String _apiUrl = "https://api.groq.com/openai/v1/chat/completions";

  late Language _selectedLanguage;
  late String _currentChatbotLanguage;
  late String _currentChatbotLanguageCode;

  late AnimationController _fadeAnimationController;
  late Animation<double> _fadeAnimation;

  // FIX #2: Separate AnimationControllers for each typing dot to allow staggering.
  late List<AnimationController> _dotControllers;

  final WordMatchingService _wordMatchingService = WordMatchingService();

  final List<Language> _chatbotLanguages = [
    Language(name: "English", code: "en", greeting: "Hello", script: "Latin"),
    Language(name: "Hindi", code: "hi", greeting: "नमस्ते", script: "Devanagari"),
    Language(name: "Marathi", code: "mr", greeting: "नमस्कार", script: "Devanagari"),
    Language(name: "Tamil", code: "ta", greeting: "வணக்கம்", script: "Tamil"),
    Language(name: "Telugu", code: "te", greeting: "నమస్కారం", script: "Telugu"),
    Language(name: "Kannada", code: "kn", greeting: "ನಮಸ್ಕಾರ", script: "Kannada"),
    Language(name: "Malayalam", code: "ml", greeting: "നമസ്കാരം", script: "Malayalam"),
    Language(name: "Bengali", code: "bn", greeting: "নমস্কার", script: "Bengali"),
    Language(name: "Gujarati", code: "gu", greeting: "નમસ્તે", script: "Gujarati"),
    Language(name: "Punjabi", code: "pa", greeting: "ਸਤ ਸ੍ਰੀ ਅਕਾਲ", script: "Gurmukhi"),
  ];

  final List<Language> _indianLanguages = [
    Language(name: "Hindi", code: "hi", greeting: "नमस्ते", script: "Devanagari"),
    Language(name: "Marathi", code: "mr", greeting: "नमस्कार", script: "Devanagari"),
    Language(name: "Tamil", code: "ta", greeting: "வணக்கம்", script: "Tamil"),
    Language(name: "Telugu", code: "te", greeting: "నమస్కారం", script: "Telugu"),
    Language(name: "Kannada", code: "kn", greeting: "ನಮಸ್ಕಾರ", script: "Kannada"),
    Language(name: "Malayalam", code: "ml", greeting: "നമസ്കാരം", script: "Malayalam"),
    Language(name: "Bengali", code: "bn", greeting: "নমস্কার", script: "Bengali"),
    Language(name: "Gujarati", code: "gu", greeting: "નમસ્તે", script: "Gujarati"),
    Language(name: "Punjabi", code: "pa", greeting: "ਸਤ ਸ੍ਰੀ ਅਕਾਲ", script: "Gurmukhi"),
    Language(name: "Odia", code: "or", greeting: "ନମସ୍କାର", script: "Odia"),
  ];

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get _userId => _auth.currentUser?.uid ?? 'anonymous';
  String get _chatDocumentId =>
      '${_selectedLanguage.code}_${_currentChatbotLanguageCode}';

  @override
  void initState() {
    super.initState();

    _fadeAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fadeAnimation =
        Tween<double>(begin: 0, end: 1).animate(_fadeAnimationController);
    _fadeAnimationController.forward();

    // FIX #2: Create a staggered controller per dot.
    _dotControllers = List.generate(
      3,
          (i) => AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 600),
      )..repeat(reverse: true),
    );
    // Stagger start times
    Future.delayed(const Duration(milliseconds: 200),
            () => _dotControllers[1].forward());
    Future.delayed(const Duration(milliseconds: 400),
            () => _dotControllers[2].forward());

    _currentChatbotLanguage = widget.appLanguage;
    _currentChatbotLanguageCode = widget.appLanguageCode;
    _selectedLanguage = Language(
      name: widget.selectedLanguage,
      code: widget.languageCode,
      greeting: _getGreetingForLanguage(widget.languageCode),
      script: _getScriptForLanguage(widget.languageCode),
    );

    // FIX #4: Defer Firebase load until after first frame to avoid setState
    // being called before the widget tree is fully built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadChatHistoryFromFirebase();
    });
  }

  Future<void> _loadChatHistoryFromFirebase() async {
    try {
      final docRef = _firestore
          .collection('users')
          .doc(_userId)
          .collection('chat_sessions')
          .doc(_chatDocumentId);

      final doc = await docRef.get();

      if (!mounted) return;

      if (doc.exists) {
        final data = doc.data();
        if (data != null && data['messages'] != null) {
          final List<dynamic> messagesData = data['messages'];
          setState(() {
            _messages =
                messagesData.map((msg) => Map<String, String>.from(msg)).toList();
          });
          _scrollToBottom();
        } else {
          _addWelcomeMessage();
        }
      } else {
        _addWelcomeMessage();
      }
    } catch (e) {
      debugPrint("Error loading chat from Firebase: $e");
      if (mounted) _addWelcomeMessage();
    }
  }

  Future<void> _saveChatHistoryToFirebase() async {
    if (_messages.isEmpty) return;

    try {
      // FIX #3: Use SetOptions(merge: true) but only set createdAt on the
      // initial write by checking if the document exists first — or rely on
      // Firestore's server-side merge so createdAt is never overwritten.
      final docRef = _firestore
          .collection('users')
          .doc(_userId)
          .collection('chat_sessions')
          .doc(_chatDocumentId);

      final snapshot = await docRef.get();

      final data = <String, dynamic>{
        'messages': _messages,
        'learningLanguage': _selectedLanguage.name,
        'learningLanguageCode': _selectedLanguage.code,
        'chatbotLanguage': _currentChatbotLanguage,
        'chatbotLanguageCode': _currentChatbotLanguageCode,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      // Only set createdAt when the document doesn't exist yet.
      if (!snapshot.exists) {
        data['createdAt'] = FieldValue.serverTimestamp();
      }

      await docRef.set(data, SetOptions(merge: true));
      debugPrint("Chat saved for: $_chatDocumentId");
    } catch (e) {
      debugPrint("Error saving chat to Firebase: $e");
    }
  }

  void _scrollToBottom() {
    // FIX #5: Use a short additional delay so the ListView has time to
    // actually lay out the new items before we try to scroll.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 50), () {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    });
  }

  void _addWelcomeMessage() {
    if (_messages.isEmpty) {
      setState(() {
        _messages.add({
          "role": "assistant",
          "content":
          "${_selectedLanguage.greeting}! 👋 I'm your ${_selectedLanguage.name} language tutor. "
              "I can help you learn ${_selectedLanguage.name}"
        });
      });
      _saveChatHistoryToFirebase();
    }
  }

  String _getGreetingForLanguage(String code) {
    switch (code) {
      case "hi": return "नमस्ते";
      case "mr": return "नमस्कार";
      case "ta": return "வணக்கம்";
      case "te": return "నమస్కారం";
      case "kn": return "ನಮಸ್ಕಾರ";
      case "ml": return "നമസ്കാരം";
      case "bn": return "নমস্কার";
      case "gu": return "નમસ્તે";
      case "pa": return "ਸਤ ਸ੍ਰੀ ਅਕਾਲ";
      default: return "hello";
    }
  }

  String _getScriptForLanguage(String code) {
    switch (code) {
      case "hi": return "Devanagari";
      case "mr": return "Devanagari";
      case "ta": return "Tamil";
      case "te": return "Telugu";
      case "kn": return "Kannada";
      case "ml": return "Malayalam";
      case "bn": return "Bengali";
      case "gu": return "Gujarati";
      case "pa": return "Gurmukhi";
      default: return "Devanagari";
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    _fadeAnimationController.dispose();
    for (final c in _dotControllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _extractAndSaveWords(String response, String languageCode) async {
    debugPrint("Extracting words from response...");
    // Match **word** ... : firstWord (stop at space or punctuation)
    final RegExp pattern = RegExp(r'\*\*([^*]+)\*\*.*?:\s*([^\s,.;:]+)');
    final matches = pattern.allMatches(response);
    int wordCount = 0;
    for (final match in matches) {
      final word = match.group(1)?.trim();
      var meaning = match.group(2)?.trim();
      if (word != null && meaning != null && word.isNotEmpty && meaning.isNotEmpty) {
        // Ensure we only take a single word (no spaces)
        meaning = meaning.split(RegExp(r'\s+')).first;
        await _wordMatchingService.saveLearnedWord(word, meaning, '', languageCode);
        debugPrint("Saved word: $word -> $meaning");
        wordCount++;
      }
    }
    debugPrint("Total words extracted: $wordCount");
  }

  String _getSystemPrompt() {
    final String chatbotLang = _currentChatbotLanguage;
    final String learningLang = _selectedLanguage.name;
    final String learningCode = _selectedLanguage.code;

    return """
You are a friendly, slightly sarcastic tutor. Always respond in $chatbotLang. Never use $learningLang except inside the word examples.

Teaching rules:
- Teach exactly 2 new $learningLang words per response.
- Format each word EXACTLY as:
  **word_in_$learningCode** (transliteration): single_word_meaning_in_$chatbotLang

IMPORTANT: The meaning after the colon must be a SINGLE WORD (e.g., "Hello", "Thank you" is allowed as two words, but no full sentences).
After giving the word, you may continue with a natural explanation or a joke in $chatbotLang.

Example:
**नमस्ते** (na-mas-tay): Hello
That's how you greet someone in Hindi. 😄

Separate the two word entries with a blank line.
Keep your overall response conversational, funny, and engaging.
""";
  }

  Future<void> _sendMessage(String userMessage) async {
    if (userMessage.trim().isEmpty) return;

    // Add user message to local state first.
    setState(() {
      _messages.add({"role": "user", "content": userMessage});
      _isLoading = true;
    });
    _saveChatHistoryToFirebase();
    _scrollToBottom();

    try {
      // FIX #1: Build the API messages list cleanly.
      // System prompt first, then the last 8 non-system messages.
      // The user message was already appended to _messages above, so the
      // take(8) slice naturally includes it — no risk of double-sending.
      final List<Map<String, String>> apiMessages = [
        {"role": "system", "content": _getSystemPrompt()},
        ..._messages
            .where((m) => m["role"] != "system")
            .toList()
            .reversed
            .take(8)
            .toList()
            .reversed
            .map((m) => {
          "role": m["role"] == "user" ? "user" : "assistant",
          "content": m["content"]!,
        }),
      ];

      final response = await http.post(
        Uri.parse(_apiUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode({
          'model': 'llama-3.3-70b-versatile',
          'messages': apiMessages,
          'stream': false,
          'temperature': 0.9,
          'max_tokens': 1000,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final assistantMessage = data['choices'][0]['message']['content'];

        if (mounted) {
          setState(() {
            _messages.add({
              "role": "assistant",
              "content": assistantMessage,
            });
          });
          await _extractAndSaveWords(assistantMessage, widget.languageCode);
          _saveChatHistoryToFirebase();
          _scrollToBottom();
        }
      } else {
        throw Exception('API Error: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint("ERROR: $e");
      if (mounted) {
        setState(() {
          _messages.add({
            "role": "assistant",
            "content":
            "❌ Error: ${e.toString().split(']').last}. Please try again.",
          });
        });
        _saveChatHistoryToFirebase();
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _changeLearningLanguage(Language newLanguage) async {
    if (_selectedLanguage.code == newLanguage.code) return;

    await _saveChatHistoryToFirebase();

    setState(() {
      _selectedLanguage = newLanguage;
      _messages = [];
    });

    await _loadChatHistoryFromFirebase();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Learning language changed to ${newLanguage.name}'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 1),
        ),
      );
    }
  }

  void _changeChatbotLanguage(Language newLanguage) async {
    if (_currentChatbotLanguageCode == newLanguage.code) return;

    await _saveChatHistoryToFirebase();

    setState(() {
      _currentChatbotLanguage = newLanguage.name;
      _currentChatbotLanguageCode = newLanguage.code;
      _messages = [];
    });

    widget.onLocaleChanged?.call(Locale(newLanguage.code));

    await _loadChatHistoryFromFirebase();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Chatbot language changed to ${newLanguage.name}'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 1),
        ),
      );
    }
  }

  void _clearChatHistory() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A2A30),
        shape:
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Clear Chat History?',
            style: TextStyle(color: Colors.white)),
        content: const Text(
            'This will delete all your chat messages for this language pair.',
            style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              setState(() {
                _messages.clear();
              });
              _addWelcomeMessage();
              await _saveChatHistoryToFirebase();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text('Chat history cleared'),
                      backgroundColor: Colors.orange),
                );
              }
            },
            child:
            const Text('Clear', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showChatbotLanguageSelector() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.6,
          decoration: const BoxDecoration(
            color: Color(0xFF1A2A30),
            borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 16),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[600],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Choose Chatbot Language',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: ListView.builder(
                  itemCount: _chatbotLanguages.length,
                  itemBuilder: (context, index) {
                    final lang = _chatbotLanguages[index];
                    final isSelected =
                        _currentChatbotLanguageCode == lang.code;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 4),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? Colors.orange.withOpacity(0.2)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? Colors.orange
                              : Colors.grey.shade800,
                        ),
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: isSelected
                              ? Colors.orange
                              : Colors.grey.shade800,
                          child: Text(
                            lang.name[0],
                            style: TextStyle(
                              color: isSelected ? Colors.white : Colors.grey,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(
                          lang.name,
                          style: TextStyle(
                            color: isSelected ? Colors.orange : Colors.white,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                        subtitle: Text(lang.script,
                            style: TextStyle(color: Colors.grey[500])),
                        trailing: isSelected
                            ? const Icon(Icons.check_circle,
                            color: Colors.orange)
                            : null,
                        onTap: () {
                          Navigator.pop(context);
                          _changeChatbotLanguage(lang);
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

  void _showLearningLanguageSelector() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.6,
          decoration: const BoxDecoration(
            color: Color(0xFF1A2A30),
            borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 16),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[600],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Choose Language to Learn',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: ListView.builder(
                  itemCount: _indianLanguages.length,
                  itemBuilder: (context, index) {
                    final lang = _indianLanguages[index];
                    final isSelected = _selectedLanguage.code == lang.code;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 4),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? Colors.orange.withOpacity(0.2)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? Colors.orange
                              : Colors.grey.shade800,
                        ),
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: isSelected
                              ? Colors.orange
                              : Colors.grey.shade800,
                          child: Text(
                            lang.name[0],
                            style: TextStyle(
                              color: isSelected ? Colors.white : Colors.grey,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(
                          lang.name,
                          style: TextStyle(
                            color: isSelected ? Colors.orange : Colors.white,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                        subtitle: Text(
                          "${lang.script} • ${lang.greeting}",
                          style: TextStyle(color: Colors.grey[500]),
                        ),
                        trailing: isSelected
                            ? const Icon(Icons.check_circle,
                            color: Colors.orange)
                            : null,
                        onTap: () {
                          Navigator.pop(context);
                          _changeLearningLanguage(lang);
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
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF3D4845),
      appBar: AppBar(
        scrolledUnderElevation: 0,
        backgroundColor: const Color(0xFF89A674),
        elevation: 0,
        title: Row(
          children: [
            const Spacer(),
            IconButton(
              onPressed: _messages.length > 1 ? _clearChatHistory : null,
              icon: const Icon(Icons.delete_outline, color: Colors.white70),
              tooltip: 'Clear chat',
            ),
            GestureDetector(
              onTap: _showChatbotLanguageSelector,
              child: Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.chat, color: Colors.black, size: 18),
                    const SizedBox(width: 6),
                    Text(
                      _currentChatbotLanguage,
                      style: const TextStyle(
                          color: Colors.black,
                          fontSize: 13,
                          fontWeight: FontWeight.w500),
                    ),
                    const Icon(Icons.arrow_drop_down,
                        color: Colors.black, size: 20),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Container(
            margin: const EdgeInsets.all(12),
            padding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.orange.shade800, Colors.orange.shade600],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                const Icon(Icons.school, color: Colors.white, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Learning ${_selectedLanguage.name}',
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14),
                      ),
                      Text(
                        'Chatbot speaks $_currentChatbotLanguage',
                        style: TextStyle(
                            color: Colors.white.withOpacity(0.8),
                            fontSize: 11),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: GestureDetector(
                    onTap: _showLearningLanguageSelector,
                    child: const Row(
                      children: [
                        Icon(Icons.edit, color: Colors.white, size: 16),
                        SizedBox(width: 4),
                        Text('Change',
                            style: TextStyle(
                                color: Colors.white, fontSize: 12)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: _messages.isEmpty
                  ? Center(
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
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: Colors.orange.withOpacity(0.1),
                              shape: BoxShape.circle,
                            ),
                            child: Image.asset(
                              'assets/peacock.png',
                              width: 80,
                              height: 80,
                              errorBuilder:
                                  (context, error, stackTrace) =>
                              const Icon(Icons.chat,
                                  size: 60,
                                  color: Colors.orange),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Start a conversation',
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade300),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Ask me anything about ${_selectedLanguage.name}',
                      style: TextStyle(
                          fontSize: 14, color: Colors.white),
                    ),
                  ],
                ),
              )
                  : ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 8),
                itemCount: _messages.length,
                itemBuilder: (context, index) {
                  final msg = _messages[index];
                  final isUser = msg["role"] == "user";

                  return TweenAnimationBuilder(
                    tween: Tween<double>(begin: 0, end: 1),
                    duration: Duration(
                        milliseconds: 200 + (index * 30)),
                    curve: Curves.easeOut,
                    builder: (context, value, child) {
                      return Opacity(
                        opacity: value,
                        child: Transform.translate(
                          offset: Offset(
                              isUser
                                  ? 20 * (1 - value)
                                  : -20 * (1 - value),
                              0),
                          child: child,
                        ),
                      );
                    },
                    child: Container(
                      margin: EdgeInsets.only(
                        bottom: 8,
                        left: isUser ? 40 : 0,
                        right: isUser ? 0 : 40,
                      ),
                      child: Align(
                        alignment: isUser
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(
                            color: isUser
                                ? Colors.orange
                                : const Color(0xFF1A2A30),
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(18),
                              topRight: const Radius.circular(18),
                              bottomLeft:
                              Radius.circular(isUser ? 18 : 4),
                              bottomRight:
                              Radius.circular(isUser ? 4 : 18),
                            ),
                          ),
                          child: isUser
                              ? Text(
                            msg["content"] ?? "",
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15),
                          )
                              : MarkdownBody(
                            data: msg["content"] ?? "",
                            styleSheet: MarkdownStyleSheet(
                              p: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  height: 1.4),
                              strong: const TextStyle(
                                  color: Colors.orange,
                                  fontWeight: FontWeight.bold),
                              listBullet: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),

          if (_isLoading)
            Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFC09898),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // FIX #2: Pass the staggered controller to each dot.
                        _buildTypingDot(0),
                        const SizedBox(width: 4),
                        _buildTypingDot(1),
                        const SizedBox(width: 4),
                        _buildTypingDot(2),
                        const SizedBox(width: 8),
                        const Text("Typing...",
                            style: TextStyle(
                                color: Colors.white, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),

          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF1A2A30),
              borderRadius:
              const BorderRadius.vertical(top: Radius.circular(25)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 10,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    padding:
                    const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0A0F0D),
                      borderRadius: BorderRadius.circular(25),
                      border:
                      Border.all(color: Colors.white),
                    ),
                    child: TextField(
                      controller: _controller,
                      enabled: !_isLoading,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        hintText: "Type a message...",
                        hintStyle: TextStyle(color: Colors.grey),
                        border: InputBorder.none,
                        contentPadding:
                        EdgeInsets.symmetric(vertical: 12),
                      ),
                      onSubmitted: (value) {
                        if (_controller.text.isNotEmpty &&
                            !_isLoading) {
                          _sendMessage(_controller.text);
                          _controller.clear();
                        }
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                GestureDetector(
                  onTap: _isLoading
                      ? null
                      : () {
                    if (_controller.text.isNotEmpty) {
                      _sendMessage(_controller.text);
                      _controller.clear();
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: const BoxDecoration(
                      color: Colors.orange,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.arrow_forward,
                        color: Colors.white, size: 20),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // FIX #2: Use the per-dot AnimationController for real staggering.
  Widget _buildTypingDot(int index) {
    return AnimatedBuilder(
      animation: _dotControllers[index],
      builder: (context, child) {
        return Transform.scale(
          scale: 0.5 + (_dotControllers[index].value * 0.5),
          child: Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: Colors.orange,
              shape: BoxShape.circle,
            ),
          ),
        );
      },
    );
  }
}