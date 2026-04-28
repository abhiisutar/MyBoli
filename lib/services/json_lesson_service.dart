import 'dart:convert';
import 'package:flutter/services.dart';

class JsonLessonService {
  static final JsonLessonService _instance = JsonLessonService._internal();
  factory JsonLessonService() => _instance;
  JsonLessonService._internal();

  Map<String, dynamic>? _lessonsCache;

  Future<Map<String, dynamic>> loadLessons() async {
    if (_lessonsCache != null) return _lessonsCache!;

    try {
      final String jsonString = await rootBundle.loadString('assets/data/lessons.json');
      _lessonsCache = json.decode(jsonString);
      print("✅ Lessons loaded from JSON");
      print("📚 Sections: ${_lessonsCache!['sections']?.keys}");
      return _lessonsCache!;
    } catch (e) {
      print("❌ Error loading lessons: $e");
      return {};
    }
  }

  Future<Map<String, dynamic>?> getLesson1() async {
    final lessons = await loadLessons();
    final lesson = lessons['sections']?['basics']?['units']?['unit1']?['lessons']?['lesson1'];
    print("📖 Lesson1 data: $lesson");
    return lesson;
  }

  Future<List<Map<String, dynamic>>> getLevels(String lessonId) async {
    final lessons = await loadLessons();
    final levels = lessons['sections']?['basics']?['units']?['unit1']?['lessons']?[lessonId]?['levels'];

    if (levels == null) {
      print("⚠️ No levels found for lesson: $lessonId");
      return [];
    }

    final List<Map<String, dynamic>> result = [];
    levels.forEach((key, value) {
      result.add({
        'id': key,
        'order': value['order'] ?? 0,
        'title': value['title'] ?? key,
        'xp': value['xp'] ?? 10,
      });
    });

    result.sort((a, b) => (a['order'] ?? 0).compareTo(b['order'] ?? 0));
    print("📊 Levels found: ${result.length}");
    return result;
  }

  Future<List<Map<String, dynamic>>> getExercisesForLevel(String lessonId, String levelId) async {
    final lessons = await loadLessons();
    final exercises = lessons['sections']?['basics']?['units']?['unit1']?['lessons']?[lessonId]?['levels']?[levelId]?['exercises'];

    if (exercises == null) {
      print("⚠️ No exercises found for level: $levelId");
      return [];
    }

    final List<Map<String, dynamic>> result = [];
    exercises.forEach((key, value) {
      result.add({
        'id': key,
        ...Map<String, dynamic>.from(value),
      });
    });

    result.sort((a, b) => (a['order'] ?? 0).compareTo(b['order'] ?? 0));
    print("🎯 Exercises found for level $levelId: ${result.length}");
    return result;
  }
}