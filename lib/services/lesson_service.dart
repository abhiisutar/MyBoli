import 'dart:convert';
import 'package:flutter/services.dart';

class LessonService {
  // Cache the loaded lessons to avoid reading the file multiple times
  Map<String, dynamic>? _cachedLessons;

  Future<Map<String, dynamic>> _loadLessons() async {
    if (_cachedLessons != null) return _cachedLessons!;

    try {
      final String jsonString = await rootBundle.loadString('assets/data/lessons.json');
      _cachedLessons = json.decode(jsonString);
      print("✅ Lessons loaded successfully");
      return _cachedLessons!;
    } catch (e) {
      print("❌ Error loading lessons: $e");
      return {};
    }
  }

  // Keep existing method for backward compatibility
  Future<Map<String, dynamic>?> getLesson1() async {
    try {
      final lessons = await _loadLessons();
      final lesson = lessons['sections']['basics']['units']['unit1']['lessons']['lesson1'];
      return {
        'id': 'lesson1',
        'title': lesson['title'],
        'xp': lesson['xp'],
        'order': lesson['order'],
      };
    } catch (e) {
      print("Error getting lesson1: $e");
      return null;
    }
  }

  // Generic method to get any lesson by ID
  Future<Map<String, dynamic>?> getLesson(String lessonId) async {
    try {
      final lessons = await _loadLessons();
      final lesson = lessons['sections']['basics']['units']['unit1']['lessons'][lessonId];

      if (lesson == null) {
        print("⚠️ Lesson not found: $lessonId");
        return null;
      }

      return {
        'id': lessonId,
        'title': lesson['title'],
        'xp': lesson['xp'],
        'order': lesson['order'],
      };
    } catch (e) {
      print("Error getting lesson $lessonId: $e");
      return null;
    }
  }

  // Get all lessons in unit1
  Future<List<Map<String, dynamic>>> getAllLessons() async {
    try {
      final lessons = await _loadLessons();
      final lessonsMap = lessons['sections']['basics']['units']['unit1']['lessons'];

      List<Map<String, dynamic>> lessonList = [];
      lessonsMap.forEach((key, value) {
        lessonList.add({
          'id': key,
          'title': value['title'],
          'xp': value['xp'],
          'order': value['order'],
        });
      });

      lessonList.sort((a, b) => (a['order'] ?? 0).compareTo(b['order'] ?? 0));
      print("📚 Loaded ${lessonList.length} lessons");
      return lessonList;
    } catch (e) {
      print("Error getting all lessons: $e");
      return [];
    }
  }

  // Get levels for a specific lesson
  Future<List<Map<String, dynamic>>> getLevels(String lessonId) async {
    try {
      final lessons = await _loadLessons();
      final levels = lessons['sections']['basics']['units']['unit1']['lessons'][lessonId]['levels'];

      if (levels == null) {
        print("⚠️ No levels found for lesson: $lessonId");
        return [];
      }

      List<Map<String, dynamic>> levelList = [];
      levels.forEach((key, value) {
        levelList.add({
          'id': key,
          'title': value['title'],
          'order': value['order'],
          'xp': value['xp'],
        });
      });

      levelList.sort((a, b) => (a['order'] ?? 0).compareTo(b['order'] ?? 0));
      print("📚 Loaded ${levelList.length} levels for lesson: $lessonId");
      return levelList;
    } catch (e) {
      print("Error getting levels for lesson $lessonId: $e");
      return [];
    }
  }

  // Get exercises for a specific level
  Future<List<Map<String, dynamic>>> getExercisesForLevel(String lessonId, String levelId) async {
    try {
      final lessons = await _loadLessons();

      final exercises = lessons['sections']['basics']['units']['unit1']['lessons'][lessonId]['levels'][levelId]['exercises'];

      if (exercises == null) {
        print("⚠️ No exercises found for lesson: $lessonId, level: $levelId");
        return [];
      }

      List<Map<String, dynamic>> exerciseList = [];
      exercises.forEach((key, value) {
        exerciseList.add({
          'id': key,
          ...Map<String, dynamic>.from(value),
        });
      });

      exerciseList.sort((a, b) => (a['order'] ?? 0).compareTo(b['order'] ?? 0));
      print("📚 Loaded ${exerciseList.length} exercises for lesson: $lessonId, level: $levelId");

      // Debug: Print first exercise to verify structure
      if (exerciseList.isNotEmpty) {
        print("📝 First exercise: ${exerciseList[0]}");
      }

      return exerciseList;
    } catch (e) {
      print("❌ Error getting exercises for lesson $lessonId, level $levelId: $e");
      return [];
    }
  }

  // Helper method to get total XP for a lesson
  Future<int> getTotalLessonXP(String lessonId) async {
    try {
      final levels = await getLevels(lessonId);
      int totalXP = 0;
      for (var level in levels) {
        totalXP += level['xp'] as int;
      }
      return totalXP;
    } catch (e) {
      print("Error calculating total XP for lesson $lessonId: $e");
      return 0;
    }
  }

  // Helper method to get total number of exercises in a lesson
  Future<int> getTotalExercisesCount(String lessonId) async {
    try {
      final levels = await getLevels(lessonId);
      int totalExercises = 0;

      for (var level in levels) {
        final exercises = await getExercisesForLevel(lessonId, level['id']);
        totalExercises += exercises.length;
      }

      return totalExercises;
    } catch (e) {
      print("Error counting exercises for lesson $lessonId: $e");
      return 0;
    }
  }
}