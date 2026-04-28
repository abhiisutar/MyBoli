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
    setState(() {
      _loading = true;
    });

    try {
      // Load lessons from JSON
      final lessons = await _lessonService.getAllLessons();

      // Load progress from SharedPreferences
      await _loadProgress();

      setState(() {
        _allLessons = lessons;
        _loading = false;
      });
    } catch (e) {
      print("🔴 ERROR loading data: $e");
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _loadProgress() async {
    final prefs = await SharedPreferences.getInstance();
    final String key = 'progress_${currentLanguageCode}_${currentUserId}';
    final String? progressJson = prefs.getString(key);

    if (progressJson != null) {
      Map<String, dynamic> saved = json.decode(progressJson);
      _progress = saved.map((key, value) => MapEntry(key, Map<String, dynamic>.from(value)));
    } else {
      _progress = {};
    }

    print("📊 Loaded progress for ${currentLanguageCode}: ${_progress.length} completed levels");
  }

  Future<void> _saveProgress(String lessonId, String levelId, int stars) async {
    final prefs = await SharedPreferences.getInstance();
    final String progressKey = '${lessonId}_$levelId';

    _progress[progressKey] = {
      'completed': true,
      'stars': stars,
      'completedAt': DateTime.now().toIso8601String(),
    };

    final String key = 'progress_${currentLanguageCode}_${currentUserId}';
    await prefs.setString(key, json.encode(_progress));

    // Also update Firebase for backup (optional)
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
    // Level 1 is always unlocked
    if (levelOrder == 1) return true;

    // Check if previous level is completed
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
        const SnackBar(
          content: Text('Complete previous level first!'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    try {
      final result = await Navigator.push(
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
              _loadAllData(); // Refresh progress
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
      backgroundColor: const Color(0xFF1A2A30),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Select Language to Learn',
                style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              const Divider(color: Color(0xFF2D3D41)),
              Expanded(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: languages.length,
                  itemBuilder: (context, index) {
                    final lang = languages[index];
                    final isSelected = currentLanguage == lang["name"];
                    return ListTile(
                      title: Text(
                        lang["name"]!,
                        style: TextStyle(
                          color: isSelected ? Colors.orange : Colors.white,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                      trailing: isSelected ? const Icon(Icons.check_circle, color: Colors.orange) : null,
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
      backgroundColor: const Color(0xFF0A0F0D),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leadingWidth: 120,
        leading: Padding(
          padding: const EdgeInsets.all(8),
          child: Image.asset(
            'assets/mybolifont.png',
            width: 100,
            height: 35,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const Text(
              'MyBoli',
              style: TextStyle(color: Colors.white, fontSize: 16),
            ),
          ),
        ),
        actions: [
          GestureDetector(
            onTap: _showLanguageSelector,
            child: Container(
              margin: const EdgeInsets.only(right: 12),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.2),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.translate, color: Colors.white, size: 16),
                  const SizedBox(width: 4),
                  Text(
                    currentLanguage,
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                  const Icon(Icons.arrow_drop_down, color: Colors.white, size: 18),
                ],
              ),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Colors.orange))
          : _allLessons.isEmpty
          ? const Center(
        child: Text(
          "No lessons available",
          style: TextStyle(color: Colors.white),
        ),
      )
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 20),
            // Header
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.orange.shade800, Colors.orange.shade600],
                ),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(Icons.school, color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Basics • Unit 1',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.8),
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Your Learning Path',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            // Lessons List
            ..._allLessons.asMap().entries.map((entry) {
              final index = entry.key;
              final lesson = entry.value;
              final lessonId = lesson['id'];
              final isFirstLesson = index == 0;

              return FutureBuilder<List<Map<String, dynamic>>>(
                future: _lessonService.getLevels(lessonId),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const SizedBox.shrink();
                  }

                  final levels = snapshot.data!;
                  final progress = _getLessonProgress(lessonId, levels);
                  final totalStars = _getTotalStarsForLesson(lessonId, levels);
                  final maxStars = levels.length * 3;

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
                                      color: Colors.orange.shade300,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    lesson['title'],
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // Stars and Progress
                            Row(
                              children: [
                                Row(
                                  children: List.generate(3, (starIndex) {
                                    return Icon(
                                      starIndex < totalStars ? Icons.star : Icons.star_border,
                                      color: Colors.amber,
                                      size: 18,
                                    );
                                  }),
                                ),
                                const SizedBox(width: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '${(progress * 100).toInt()}%',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        // Progress Bar
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: progress,
                            backgroundColor: Colors.white.withOpacity(0.1),
                            valueColor: const AlwaysStoppedAnimation<Color>(Colors.orange),
                            minHeight: 4,
                          ),
                        ),
                        const SizedBox(height: 16),
                        // Levels Row
                        SizedBox(
                          height: 100,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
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
                                  width: 80,
                                  margin: const EdgeInsets.only(right: 12),
                                  decoration: BoxDecoration(
                                    color: isUnlocked
                                        ? (isCompleted ? const Color(0xFF1A2A30) : const Color(0xFF2A3A40))
                                        : const Color(0xFF1A1A1A),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: isUnlocked && !isCompleted
                                          ? Colors.orange
                                          : Colors.transparent,
                                      width: 2,
                                    ),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      // Level Icon
                                      Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: isUnlocked
                                              ? (isCompleted ? Colors.green.withOpacity(0.2) : Colors.orange.withOpacity(0.2))
                                              : Colors.grey.withOpacity(0.1),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Center(
                                          child: isUnlocked
                                              ? (isCompleted
                                              ? const Icon(Icons.check_circle, color: Colors.green, size: 24)
                                              : Text(
                                            '$levelOrder',
                                            style: const TextStyle(
                                              color: Colors.orange,
                                              fontSize: 18,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ))
                                              : const Icon(Icons.lock, color: Colors.grey, size: 20),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      // Stars
                                      if (isCompleted)
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: List.generate(3, (i) {
                                            return Icon(
                                              i < stars ? Icons.star : Icons.star_border,
                                              color: Colors.amber,
                                              size: 12,
                                            );
                                          }),
                                        )
                                      else
                                        Text(
                                          level['title'].length > 10
                                              ? '${level['title'].substring(0, 8)}...'
                                              : level['title'],
                                          style: TextStyle(
                                            color: isUnlocked ? Colors.white70 : Colors.grey,
                                            fontSize: 10,
                                          ),
                                          textAlign: TextAlign.center,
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
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Center(
                              child: Container(
                                width: 2,
                                height: 20,
                                color: Colors.white.withOpacity(0.2),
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