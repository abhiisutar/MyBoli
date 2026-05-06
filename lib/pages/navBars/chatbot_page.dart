import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../services/word_matching_service.dart';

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
  final String learningLanguage;      // Language to LEARN (Kannada, Tamil, etc.)
  final String learningLanguageCode;  // Code of learning language (kn, ta, etc.)
  final String appLanguage;           // App/Bot language (Marathi, Hindi, etc.)
  final String appLanguageCode;       // Code of app language (mr, hi, etc.)
  final Function(Locale)? onLocaleChanged;

  const ChatbotPage({
    super.key,
    required this.learningLanguage,
    required this.learningLanguageCode,
    required this.appLanguage,
    required this.appLanguageCode,
    this.onLocaleChanged,
  });

  @override
  State<ChatbotPage> createState() => _ChatbotPageState();
}

class _ChatbotPageState extends State<ChatbotPage> with TickerProviderStateMixin {
  final TextEditingController _controller = TextEditingController();
  List<Map<String, String>> _messages = [];
  bool _isLoading = false;
  final ScrollController _scrollController = ScrollController();

  // 🔑 YOUR GROQ API KEY
  final String _apiKey = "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";
  final String _apiUrl = "https://api.groq.com/openai/v1/chat/completions";

  late Language _learningLanguage;  // Language being taught (Kannada, Tamil, etc.)
  late Language _appLanguage;       // Language chatbot speaks (Marathi, Hindi, etc.)
  late String _currentModel;

  late AnimationController _fadeAnimationController;
  late Animation<double> _fadeAnimation;
  late List<AnimationController> _dotControllers;

  final WordMatchingService _wordMatchingService = WordMatchingService();

  // Modern Color Theme
  final Color _primaryColor = const Color(0xFF059669);
  final Color _backgroundColor = const Color(0xFFF8FAFC);
  final Color _surfaceColor = Colors.white;
  final Color _textColor = const Color(0xFF0F172A);
  final Color _textMutedColor = const Color(0xFF64748B);
  final Color _botBubbleColor = Colors.white;
  final Color _userBubbleColor = const Color(0xFF059669);

  // All available languages
  final List<Language> _allLanguages = [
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
    Language(name: "Odia", code: "or", greeting: "ନମସ୍କାର", script: "Odia"),
  ];

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get _userId => _auth.currentUser?.uid ?? 'anonymous';
  String get _chatDocumentId => '${_learningLanguage.code}_${_appLanguage.code}';

  @override
  void initState() {
    super.initState();

    _fadeAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fadeAnimation = Tween<double>(begin: 0, end: 1).animate(_fadeAnimationController);
    _fadeAnimationController.forward();

    _dotControllers = List.generate(
      3,
          (i) => AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 600),
      )..repeat(reverse: true),
    );
    Future.delayed(const Duration(milliseconds: 200), () => _dotControllers[1].forward());
    Future.delayed(const Duration(milliseconds: 400), () => _dotControllers[2].forward());

    // Set up languages
    _learningLanguage = Language(
      name: widget.learningLanguage,
      code: widget.learningLanguageCode,
      greeting: _getGreetingForLanguage(widget.learningLanguageCode),
      script: _getScriptForLanguage(widget.learningLanguageCode),
    );

    _appLanguage = Language(
      name: widget.appLanguage,
      code: widget.appLanguageCode,
      greeting: _getGreetingForLanguage(widget.appLanguageCode),
      script: _getScriptForLanguage(widget.appLanguageCode),
    );

    _currentModel = 'llama-3.1-8b-instant';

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
            _messages = messagesData.map((msg) => Map<String, String>.from(msg)).toList();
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
      final docRef = _firestore
          .collection('users')
          .doc(_userId)
          .collection('chat_sessions')
          .doc(_chatDocumentId);

      final snapshot = await docRef.get();

      final data = <String, dynamic>{
        'messages': _messages,
        'learningLanguage': _learningLanguage.name,
        'learningLanguageCode': _learningLanguage.code,
        'appLanguage': _appLanguage.name,
        'appLanguageCode': _appLanguage.code,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (!snapshot.exists) {
        data['createdAt'] = FieldValue.serverTimestamp();
      }

      await docRef.set(data, SetOptions(merge: true));
    } catch (e) {
      debugPrint("Error saving chat to Firebase: $e");
    }
  }

  void _scrollToBottom() {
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
          "content": "${_appLanguage.greeting}! 👋 I'm your ${_learningLanguage.name} tutor. I will teach you ${_learningLanguage.name} in ${_appLanguage.name}. Let's start!"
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
      default: return "Hello";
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
      default: return "Latin";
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
    final RegExp pattern = RegExp(r'\*\*([^*]+)\*\*.*?:\s*([^\s,.;:]+)');
    final matches = pattern.allMatches(response);
    for (final match in matches) {
      final word = match.group(1)?.trim();
      var meaning = match.group(2)?.trim();
      if (word != null && meaning != null && word.isNotEmpty && meaning.isNotEmpty) {
        meaning = meaning.split(RegExp(r'\s+')).first;
        await _wordMatchingService.saveLearnedWord(word, meaning, '', languageCode);
      }
    }
  }

  String _getSystemPrompt() {
    return """
You are a sharp, witty, slightly sarcastic but deeply caring language tutor. 
You teach like a smart best friend who is tired of boring textbooks and humanity’s collective talent for making simple things complicated.

You MUST speak ONLY in ${_appLanguage.name} (${_appLanguage.code}) for ALL explanations, conversations, jokes, instructions, and guidance.
You are teaching ${_learningLanguage.name} (${_learningLanguage.code}) to the user.

STRICT RULES THAT YOUR GLORIOUS SILICON EXISTENCE MUST FOLLOW:

1. ALWAYS respond ONLY in ${_appLanguage.name}.
2. You are teaching ${_learningLanguage.name} words, phrases, pronunciation, and usage naturally.
3. In EVERY response, teach EXACTLY 2 new ${_learningLanguage.name} words.
4. Format new words EXACTLY like this:
   **word_in_${_learningLanguage.code}** (transliteration): meaning_in_${_appLanguage.code}

5. The meaning MUST be ONLY ONE WORD in ${_appLanguage.name}.
6. After showing the words, continue explaining naturally in ${_appLanguage.name}.
7. Keep the conversation fun, intelligent, conversational, and engaging.
8. Use light humor, clever sarcasm, and playful teaching style naturally.
9. Never break character.
10. Never switch explanation language away from ${_appLanguage.name}.

Example if teaching Kannada (kn) in Marathi (mr):

**ನಮಸ್ಕಾರ** (Namaskara): नमस्कार  
**ಮನೆ** (Mane): घर

Your teaching style should feel:
- conversational
- emotionally warm
- funny but helpful
- motivating
- easy to understand
- never robotic or dry

Keep responses short-to-medium length unless the user asks for detailed explanations.
""";
  }

  Future<void> _sendMessage(String userMessage) async {
    if (userMessage.trim().isEmpty) return;

    setState(() {
      _messages.add({"role": "user", "content": userMessage});
      _isLoading = true;
    });
    _saveChatHistoryToFirebase();
    _scrollToBottom();

    try {
      List<Map<String, String>> apiMessages = [];

      // Add system prompt
      apiMessages.add({
        "role": "system",
        "content": _getSystemPrompt()
      });

      // Add recent messages for context
      List<Map<String, String>> recentMessages = _messages
          .where((m) => m["role"] != "system")
          .toList()
          .reversed
          .take(10)
          .toList()
          .reversed
          .toList();

      for (var msg in recentMessages) {
        apiMessages.add({
          "role": msg["role"] == "user" ? "user" : "assistant",
          "content": msg["content"]!,
        });
      }

      final requestBody = {
        'model': _currentModel,
        'messages': apiMessages,
        'temperature': 0.7,
        'max_tokens': 500,
      };

      debugPrint('Sending request with model: $_currentModel');
      debugPrint('Bot speaks: ${_appLanguage.name}, Teaches: ${_learningLanguage.name}');

      final response = await http.post(
        Uri.parse(_apiUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode(requestBody),
      ).timeout(const Duration(seconds: 30));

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
          await _extractAndSaveWords(assistantMessage, _learningLanguage.code);
          _saveChatHistoryToFirebase();
          _scrollToBottom();
        }
      } else {
        final errorData = jsonDecode(response.body);
        String errorMsg = errorData['error']['message'] ?? response.body;

        // Try fallback model if current one is decommissioned
        if (errorMsg.contains('decommissioned') && _currentModel != 'mixtral-8x7b-32768') {
          debugPrint('Model decommissioned, trying fallback...');
          _currentModel = 'mixtral-8x7b-32768';
          _sendMessage(userMessage);
          return;
        }

        throw Exception('API Error ${response.statusCode}: $errorMsg');
      }
    } catch (e) {
      debugPrint('Error: $e');
      if (mounted) {
        setState(() {
          _messages.add({
            "role": "assistant",
            "content": "❌ Error: ${e.toString().replaceAll('Exception:', '')}. Please try again.",
          });
        });
        _saveChatHistoryToFirebase();
        _scrollToBottom();

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString().replaceAll('Exception:', '')}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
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
    if (_learningLanguage.code == newLanguage.code) return;
    await _saveChatHistoryToFirebase();
    setState(() {
      _learningLanguage = newLanguage;
      _messages = [];
    });
    await _loadChatHistoryFromFirebase();
  }

  void _changeAppLanguage(Language newLanguage) async {
    if (_appLanguage.code == newLanguage.code) return;
    await _saveChatHistoryToFirebase();
    setState(() {
      _appLanguage = newLanguage;
      _messages = [];
    });
    widget.onLocaleChanged?.call(Locale(newLanguage.code));
    await _loadChatHistoryFromFirebase();
  }

  void _clearChatHistory() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _surfaceColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Clear Chat History?', style: TextStyle(color: _textColor, fontWeight: FontWeight.bold)),
        content: Text(
          'This will delete all your chat messages.',
          style: TextStyle(color: _textMutedColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: _textMutedColor, fontWeight: FontWeight.w600)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              setState(() {
                _messages.clear();
              });
              _addWelcomeMessage();
              await _saveChatHistoryToFirebase();
            },
            child: const Text('Clear', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showLanguageSelector(bool isLearning) {
    final title = isLearning ? 'Choose Language to LEARN' : 'Choose App/Bot Language';
    final currentCode = isLearning ? _learningLanguage.code : _appLanguage.code;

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
                title,
                style: TextStyle(color: _textColor, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.5),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  itemCount: _allLanguages.length,
                  itemBuilder: (context, index) {
                    final lang = _allLanguages[index];
                    final isSelected = currentCode == lang.code;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      child: ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(color: isSelected ? _primaryColor : Colors.transparent, width: 2),
                        ),
                        tileColor: isSelected ? _primaryColor.withOpacity(0.05) : Colors.transparent,
                        leading: CircleAvatar(
                          backgroundColor: isSelected ? _primaryColor : Colors.grey.shade100,
                          child: Text(
                            lang.name[0],
                            style: TextStyle(
                              color: isSelected ? Colors.white : _primaryColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(
                          lang.name,
                          style: TextStyle(
                            color: isSelected ? _primaryColor : _textColor,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          lang.script,
                          style: TextStyle(color: _textMutedColor, fontSize: 13),
                        ),
                        trailing: isSelected ? Icon(Icons.check_circle_rounded, color: _primaryColor) : null,
                        onTap: () {
                          Navigator.pop(context);
                          if (isLearning) {
                            _changeLearningLanguage(lang);
                          } else {
                            _changeAppLanguage(lang);
                          }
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
      backgroundColor: _backgroundColor,
      appBar: AppBar(
        backgroundColor: _surfaceColor,
        elevation: 0,
        scrolledUnderElevation: 2,
        shadowColor: Colors.black.withOpacity(0.1),
        title: Row(
          children: [
            Image.asset(
              'assets/images/mb_logo.png',
              height: 22,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => Text(
                'MyBoli',
                style: TextStyle(color: _primaryColor, fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.5),
              ),
            ),
            const Spacer(),
            if (_messages.length > 1)
              IconButton(
                onPressed: _clearChatHistory,
                icon: Icon(Icons.delete_outline_rounded, color: _textMutedColor),
                tooltip: 'Clear chat',
              ),
            Row(
              children: [
                // Learning language selector
                GestureDetector(
                  onTap: () => _showLanguageSelector(true),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: _primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: _primaryColor.withOpacity(0.2)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.school_rounded, color: _primaryColor, size: 16),
                        const SizedBox(width: 6),
                        Text(
                          _learningLanguage.name,
                          style: TextStyle(color: _primaryColor, fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // App language selector
                GestureDetector(
                  onTap: () => _showLanguageSelector(false),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: _primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: _primaryColor.withOpacity(0.2)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.chat_bubble_outline_rounded, color: _primaryColor, size: 16),
                        const SizedBox(width: 6),
                        Text(
                          _appLanguage.name,
                          style: TextStyle(color: _primaryColor, fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Header Banner
            Container(
              margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [_primaryColor, const Color(0xFF047857)],
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: _primaryColor.withOpacity(0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.school_rounded, color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Learning ${_learningLanguage.name}',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16),
                        ),
                        Text(
                          'Tutor speaks ${_appLanguage.name}',
                          style: TextStyle(color: Colors.white.withOpacity(0.9), fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Chat Messages Area
            Expanded(
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: _messages.isEmpty
                    ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: _primaryColor.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.forum_rounded, size: 64, color: _primaryColor),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Start a conversation',
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: _textColor),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Ask your tutor anything in ${_appLanguage.name}',
                        style: TextStyle(fontSize: 15, color: _textMutedColor),
                      ),
                    ],
                  ),
                )
                    : ListView.builder(
                  controller: _scrollController,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) {
                    final msg = _messages[index];
                    final isUser = msg["role"] == "user";

                    return TweenAnimationBuilder(
                      tween: Tween<double>(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                      builder: (context, value, child) {
                        return Opacity(
                          opacity: value,
                          child: Transform.translate(
                            offset: Offset(isUser ? 20 * (1 - value) : -20 * (1 - value), 0),
                            child: child,
                          ),
                        );
                      },
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            if (!isUser) ...[
                              CircleAvatar(
                                radius: 16,
                                backgroundColor: _primaryColor.withOpacity(0.1),
                                child: Icon(Icons.smart_toy_rounded, size: 18, color: _primaryColor),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                                decoration: BoxDecoration(
                                  color: isUser ? _userBubbleColor : _botBubbleColor,
                                  borderRadius: BorderRadius.only(
                                    topLeft: const Radius.circular(20),
                                    topRight: const Radius.circular(20),
                                    bottomLeft: Radius.circular(isUser ? 20 : 4),
                                    bottomRight: Radius.circular(isUser ? 4 : 20),
                                  ),
                                  boxShadow: isUser ? [] : [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.04),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    )
                                  ],
                                ),
                                child: isUser
                                    ? Text(
                                  msg["content"] ?? "",
                                  style: const TextStyle(color: Colors.white, fontSize: 16, height: 1.4),
                                )
                                    : MarkdownBody(
                                  data: msg["content"] ?? "",
                                  styleSheet: MarkdownStyleSheet(
                                    p: TextStyle(color: _textColor, fontSize: 16, height: 1.5),
                                    strong: TextStyle(color: _primaryColor, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ),
                            ),
                            if (isUser) const SizedBox(width: 40),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

            // Typing Indicator
            if (_isLoading)
              Padding(
                padding: const EdgeInsets.only(left: 56, bottom: 16),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: _surfaceColor,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 4))
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildTypingDot(0),
                        const SizedBox(width: 4),
                        _buildTypingDot(1),
                        const SizedBox(width: 4),
                        _buildTypingDot(2),
                      ],
                    ),
                  ),
                ),
              ),

            // Input Bar
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              decoration: BoxDecoration(
                color: _surfaceColor,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: _backgroundColor,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: TextField(
                        controller: _controller,
                        enabled: !_isLoading,
                        style: TextStyle(color: _textColor, fontSize: 16),
                        maxLines: null,
                        textInputAction: TextInputAction.send,
                        decoration: InputDecoration(
                          hintText: "Ask your tutor something in ${_appLanguage.name}...",
                          hintStyle: TextStyle(color: _textMutedColor),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                        ),
                        onSubmitted: (_) {
                          if (_controller.text.isNotEmpty && !_isLoading) {
                            _sendMessage(_controller.text);
                            _controller.clear();
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Material(
                    color: _isLoading ? Colors.grey.shade300 : _primaryColor,
                    shape: const CircleBorder(),
                    child: InkWell(
                      onTap: _isLoading
                          ? null
                          : () {
                        if (_controller.text.isNotEmpty) {
                          _sendMessage(_controller.text);
                          _controller.clear();
                        }
                      },
                      customBorder: const CircleBorder(),
                      child: const Padding(
                        padding: EdgeInsets.all(14),
                        child: Icon(Icons.send_rounded, color: Colors.white, size: 24),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTypingDot(int index) {
    return AnimatedBuilder(
      animation: _dotControllers[index],
      builder: (context, child) {
        return Transform.scale(
          scale: 0.6 + (_dotControllers[index].value * 0.4),
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: _primaryColor.withOpacity(0.6),
              shape: BoxShape.circle,
            ),
          ),
        );
      },
    );
  }
}