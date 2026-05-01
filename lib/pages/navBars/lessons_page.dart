import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../home/home_page.dart';
import '../../l10n/app_localizations.dart';
import '../../services/lesson_service.dart';
import '../../screens/level_player_screen.dart';

class LessonsPage extends StatefulWidget {
  final String selectedLanguage;
  final String languageCode;
  final String appLanguage;
  final String appLanguageCode;
  final Function(Locale) onLocaleChanged;

  const LessonsPage({
    super.key,
    required this.selectedLanguage,
    required this.languageCode,
    required this.appLanguage,
    required this.appLanguageCode,
    required this.onLocaleChanged,
  });

  @override
  State<LessonsPage> createState() => _LessonsPageState();
}

class _LessonsPageState extends State<LessonsPage> {
  late String currentLanguage;
  late String currentLanguageCode;
  late String currentUserId;

  final LessonService _lessonService = LessonService();

  List<Map<String, dynamic>> _allLessons = [];
  Map<String, Map<String, dynamic>> _progress = {}; // lessonId_levelId -> progress
  bool _loading = true;

  // Modern Color Theme
  final Color _primaryColor = const Color(0xFF059669); // Emerald 600
  final Color _backgroundColor = const Color(0xFFF8FAFC); // Slate 50
  final Color _surfaceColor = Colors.white;
  final Color _textColor = const Color(0xFF0F172A); // Slate 900
  final Color _textMutedColor = const Color(0xFF64748B); // Slate 500

  @override
  void initState() {
    super.initState();
    currentLanguage = widget.selectedLanguage;
    currentLanguageCode = widget.languageCode;
    _getCurrentUser();
    _loadAllData();
  }

  void _getCurrentUser() {
    final user = FirebaseAuth.instance.currentUser;
    currentUserId = user?.uid ?? 'anonymous';
  }

  @override
  void didUpdateWidget(LessonsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.appLanguage != widget.appLanguage) {
      setState(() {});
    }
    if (oldWidget.selectedLanguage != widget.selectedLanguage) {
      setState(() {
        currentLanguage = widget.selectedLanguage;
        currentLanguageCode = widget.languageCode;
      });
      _loadAllData();
    }
  }

  Future<void> _loadAllData() async {
    setState(() => _loading = true);

    try {
      final lessons = await _lessonService.getAllLessons();
      await _loadProgress();

      setState(() {
        _allLessons = lessons;
        _loading = false;
      });
    } catch (e) {
      print("🔴 ERROR loading data: $e");
      setState(() => _loading = false);
    }
  }

  Future<void> _loadProgress() async {
    final prefs = await SharedPreferences.getInstance();
    final String key = 'progress_${currentLanguageCode}_$currentUserId';
    final String? progressJson = prefs.getString(key);

    if (progressJson != null) {
      Map<String, dynamic> saved = json.decode(progressJson);
      _progress = saved.map((key, value) => MapEntry(key, Map<String, dynamic>.from(value)));
    } else {
      _progress = {};
    }
  }

  Future<void> _saveProgress(String lessonId, String levelId, int stars) async {
    final prefs = await SharedPreferences.getInstance();
    final String progressKey = '${lessonId}_$levelId';

    _progress[progressKey] = {
      'completed': true,
      'stars': stars,
      'completedAt': DateTime.now().toIso8601String(),
    };

    final String key = 'progress_${currentLanguageCode}_$currentUserId';
    await prefs.setString(key, json.encode(_progress));

    await _syncToFirebase(lessonId, levelId, stars);
  }

  Future<void> _syncToFirebase(String lessonId, String levelId, int stars) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('language_progress')
            .doc(currentLanguageCode)
            .set({
          '${lessonId}_$levelId': {
            'completed': true,
            'stars': stars,
            'updatedAt': FieldValue.serverTimestamp(),
          }
        }, SetOptions(merge: true));
      }
    } catch (e) {
      print("⚠️ Failed to sync to Firebase: $e");
    }
  }

  bool _isLevelUnlocked(String lessonId, int levelOrder) {
    if (levelOrder == 1) return true;
    String previousLevelId = 'level${levelOrder - 1}';
    String progressKey = '${lessonId}_$previousLevelId';
    return _progress[progressKey]?['completed'] == true;
  }

  int _getLevelStars(String lessonId, String levelId) {
    String progressKey = '${lessonId}_$levelId';
    return _progress[progressKey]?['stars'] ?? 0;
  }

  double _getLessonProgress(String lessonId, List<Map<String, dynamic>> levels) {
    if (levels.isEmpty) return 0.0;
    int completedCount = 0;
    for (var level in levels) {
      String progressKey = '${lessonId}_${level['id']}';
      if (_progress[progressKey]?['completed'] == true) {
        completedCount++;
      }
    }
    return completedCount / levels.length;
  }

  int _getTotalStarsForLesson(String lessonId, List<Map<String, dynamic>> levels) {
    int totalStars = 0;
    for (var level in levels) {
      totalStars += _getLevelStars(lessonId, level['id']);
    }
    return totalStars;
  }

  Future<void> _openLevel(String lessonId, String levelId, String levelTitle, bool isUnlocked) async {
    if (!isUnlocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Complete previous level first!'),
          backgroundColor: Colors.orange.shade800,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
      return;
    }

    try {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => LevelPlayerScreen(
            lessonId: lessonId,
            levelId: levelId,
            levelTitle: levelTitle,
            languageCode: currentLanguageCode,
            learningLanguage: currentLanguage,
            appLanguage: widget.appLanguage,
            onLevelComplete: (int stars) async {
              await _saveProgress(lessonId, levelId, stars);
              _loadAllData();
            },
          ),
        ),
      );
    } catch (e) {
      print("🔴 ERROR opening level: $e");
    }
  }

  Future<void> _changeLanguage(String newLanguage, String newLanguageCode) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
        'selectedLanguageName': newLanguage,
        'selectedLanguage': newLanguageCode,
      });
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => HomePage(
              selectedLanguage: newLanguage,
              languageCode: newLanguageCode,
              appLanguage: widget.appLanguage,
              appLanguageCode: widget.appLanguageCode,
              onLocaleChanged: widget.onLocaleChanged,
            ),
          ),
        );
      }
    }
  }

  void _showLanguageSelector() {
    final List<Map<String, String>> languages = [
      {"name": "Marathi", "code": "mr"},
      {"name": "Hindi", "code": "hi"},
      {"name": "Tamil", "code": "ta"},
      {"name": "Telugu", "code": "te"},
      {"name": "Kannada", "code": "kn"},
      {"name": "Malayalam", "code": "ml"},
      {"name": "Bengali", "code": "bn"},
      {"name": "Gujarati", "code": "gu"},
      {"name": "Punjabi", "code": "pa"},
      {"name": "Odia", "code": "or"},
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: _surfaceColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Select Language to Learn',
                style: TextStyle(
                  color: _textColor,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 12),
              Divider(color: Colors.grey.shade200, thickness: 1),
              Expanded(
                child: ListView.builder(
                  shrinkWrap: true,
                  physics: const BouncingScrollPhysics(),
                  itemCount: languages.length,
                  itemBuilder: (context, index) {
                    final lang = languages[index];
                    final isSelected = currentLanguage == lang["name"];
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
                      title: Text(
                        lang["name"]!,
                        style: TextStyle(
                          color: isSelected ? _primaryColor : _textColor,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                          fontSize: 16,
                        ),
                      ),
                      trailing: isSelected
                          ? Icon(Icons.check_circle_rounded, color: _primaryColor)
                          : null,
                      onTap: () {
                        Navigator.pop(context);
                        _changeLanguage(lang["name"]!, lang["code"]!);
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
  Widget build(BuildContext context) {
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
              'assets/images/mb_logo.png', // Updated to standard image path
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
                  Icon(Icons.translate_rounded, color: _primaryColor, size: 18),
                  const SizedBox(width: 6),
                  Text(
                    currentLanguage,
                    style: TextStyle(
                      color: _primaryColor,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(Icons.keyboard_arrow_down_rounded, color: _primaryColor, size: 20),
                ],
              ),
            ),
          ),
        ],
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: _primaryColor))
          : _allLessons.isEmpty
          ? Center(
        child: Text(
          "No lessons available",
          style: TextStyle(color: _textMutedColor, fontSize: 16),
        ),
      )
          : SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Card
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    _primaryColor,
                    const Color(0xFF047857), // Slightly darker emerald
                  ],
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: _primaryColor.withOpacity(0.3),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Icon(Icons.school_rounded, color: Colors.white, size: 32),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Basics • Unit 1',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.9),
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Your Learning Path',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // Lessons List
            ..._allLessons.asMap().entries.map((entry) {
              final index = entry.key;
              final lesson = entry.value;
              final lessonId = lesson['id'];

              return FutureBuilder<List<Map<String, dynamic>>>(
                future: _lessonService.getLevels(lessonId),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const SizedBox.shrink();

                  final levels = snapshot.data!;
                  final progress = _getLessonProgress(lessonId, levels);
                  final totalStars = _getTotalStarsForLesson(lessonId, levels);

                  return Container(
                    margin: const EdgeInsets.only(bottom: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Lesson Header
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Lesson ${lesson['order']}',
                                    style: TextStyle(
                                      color: _primaryColor,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    lesson['title'],
                                    style: TextStyle(
                                      color: _textColor,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // Stars and Progress Pill
                            Row(
                              children: [
                                Row(
                                  children: List.generate(3, (starIndex) {
                                    return Icon(
                                      starIndex < totalStars ? Icons.star_rounded : Icons.star_outline_rounded,
                                      color: Colors.amber,
                                      size: 20,
                                    );
                                  }),
                                ),
                                const SizedBox(width: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: _surfaceColor,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: Colors.grey.shade200),
                                  ),
                                  child: Text(
                                    '${(progress * 100).toInt()}%',
                                    style: TextStyle(
                                      color: _textColor,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Progress Bar
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: progress,
                            backgroundColor: Colors.grey.shade200,
                            valueColor: AlwaysStoppedAnimation<Color>(_primaryColor),
                            minHeight: 8,
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Levels Row
                        SizedBox(
                          height: 110, // Slightly taller for modern cards
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            physics: const BouncingScrollPhysics(),
                            itemCount: levels.length,
                            itemBuilder: (context, levelIndex) {
                              final level = levels[levelIndex];
                              final levelId = level['id'];
                              final levelOrder = level['order'];
                              final isUnlocked = _isLevelUnlocked(lessonId, levelOrder);
                              final stars = _getLevelStars(lessonId, levelId);
                              final isCompleted = stars > 0;

                              return GestureDetector(
                                onTap: () => _openLevel(lessonId, levelId, level['title'], isUnlocked),
                                child: Container(
                                  width: 85,
                                  margin: const EdgeInsets.only(right: 16),
                                  decoration: BoxDecoration(
                                    color: isUnlocked ? _surfaceColor : Colors.grey.shade100,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: isUnlocked && !isCompleted
                                          ? _primaryColor
                                          : (isCompleted ? Colors.grey.shade200 : Colors.transparent),
                                      width: isUnlocked && !isCompleted ? 2.5 : 1.5,
                                    ),
                                    boxShadow: isUnlocked && !isCompleted ? [
                                      BoxShadow(
                                        color: _primaryColor.withOpacity(0.15),
                                        blurRadius: 12,
                                        offset: const Offset(0, 4),
                                      )
                                    ] : [],
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      // Level Icon/Number
                                      Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                          color: isUnlocked
                                              ? (isCompleted ? Colors.green.shade50 : _primaryColor.withOpacity(0.1))
                                              : Colors.grey.shade200,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Center(
                                          child: isUnlocked
                                              ? (isCompleted
                                              ? const Icon(Icons.check_rounded, color: Colors.green, size: 28)
                                              : Text(
                                            '$levelOrder',
                                            style: TextStyle(
                                              color: _primaryColor,
                                              fontSize: 20,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ))
                                              : Icon(Icons.lock_rounded, color: Colors.grey.shade400, size: 22),
                                        ),
                                      ),
                                      const SizedBox(height: 10),

                                      // Stars or Label
                                      if (isCompleted)
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: List.generate(3, (i) {
                                            return Icon(
                                              i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
                                              color: Colors.amber,
                                              size: 14,
                                            );
                                          }),
                                        )
                                      else
                                        Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 4),
                                          child: Text(
                                            level['title'],
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: isUnlocked ? _textColor : _textMutedColor,
                                              fontSize: 11,
                                              fontWeight: isUnlocked ? FontWeight.w600 : FontWeight.w500,
                                            ),
                                            textAlign: TextAlign.center,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),

                        // Connector Line (except last lesson)
                        if (index < _allLessons.length - 1)
                          Padding(
                            padding: const EdgeInsets.only(top: 24),
                            child: Center(
                              child: Container(
                                width: 2,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade300,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              );
            }),
          ],
        ),
      ),
    );
  }
}