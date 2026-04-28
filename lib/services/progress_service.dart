import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ProgressService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get _userId => _auth.currentUser?.uid ?? 'anonymous';

  // Initialize user progress when they select a language
  Future<void> initializeUserProgress(String languageCode) async {
    try {
      final userRef = _firestore.collection('users').doc(_userId);

      // Check if user document exists
      final userDoc = await userRef.get();
      if (!userDoc.exists) {
        await userRef.set({
          'totalXP': 0,
          'streak': 0,
          'lastActive': FieldValue.serverTimestamp(),
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      // Initialize language-specific progress
      final langProgressRef = userRef.collection('language_progress').doc(languageCode);
      final langDoc = await langProgressRef.get();
      if (!langDoc.exists) {
        await langProgressRef.set({
          'totalXP': 0,
          'streak': 0,
          'lastActive': FieldValue.serverTimestamp(),
          'hearts': 5,
          'lastHeartRefill': FieldValue.serverTimestamp(),
          'completedLevels': [],
          'levelProgress': {},
        });
      }

      print("✅ Progress initialized for language: $languageCode");
    } catch (e) {
      print("❌ Error initializing progress: $e");
    }
  }

  // Get total XP for a specific language
  Future<int> getTotalXP(String languageCode) async {
    try {
      final doc = await _firestore
          .collection('users')
          .doc(_userId)
          .collection('language_progress')
          .doc(languageCode)
          .get();

      if (doc.exists) {
        return doc.data()?['totalXP'] ?? 0;
      }
      return 0;
    } catch (e) {
      print("Error getting total XP: $e");
      return 0;
    }
  }

  // Get streak for a specific language
  Future<int> getStreak(String languageCode) async {
    try {
      final doc = await _firestore
          .collection('users')
          .doc(_userId)
          .collection('language_progress')
          .doc(languageCode)
          .get();

      if (doc.exists) {
        return doc.data()?['streak'] ?? 0;
      }
      return 0;
    } catch (e) {
      print("Error getting streak: $e");
      return 0;
    }
  }

  // Get hearts for a specific language (auto-refill 1 per hour)
  Future<int> getHearts(String languageCode) async {
    try {
      final docRef = _firestore
          .collection('users')
          .doc(_userId)
          .collection('language_progress')
          .doc(languageCode);

      final doc = await docRef.get();

      if (doc.exists) {
        final data = doc.data();
        final currentHearts = data?['hearts'] ?? 5;
        final lastRefill = data?['lastHeartRefill'] as Timestamp?;

        // Auto-refill logic: 1 heart per hour, max 5
        if (lastRefill != null && currentHearts < 5) {
          final now = DateTime.now();
          final lastRefillDate = lastRefill.toDate();
          final hoursPassed = now.difference(lastRefillDate).inHours;

          if (hoursPassed >= 1) {
            final newHearts = (currentHearts + hoursPassed).clamp(0, 5);
            await docRef.update({
              'hearts': newHearts,
              'lastHeartRefill': FieldValue.serverTimestamp(),
            });
            return newHearts;
          }
        }
        return currentHearts;
      } else {
        // Initialize with 5 hearts
        await docRef.set({
          'hearts': 5,
          'lastHeartRefill': FieldValue.serverTimestamp(),
        });
        return 5;
      }
    } catch (e) {
      print("Error getting hearts: $e");
      return 5;
    }
  }

  // Use a heart (when user makes a mistake)
  Future<bool> useHeart(String languageCode) async {
    try {
      final docRef = _firestore
          .collection('users')
          .doc(_userId)
          .collection('language_progress')
          .doc(languageCode);

      final currentHearts = await getHearts(languageCode);
      if (currentHearts <= 0) return false;

      await docRef.update({
        'hearts': currentHearts - 1,
      });
      return true;
    } catch (e) {
      print("Error using heart: $e");
      return false;
    }
  }

  // Add XP for a specific language
  Future<void> addXP(String languageCode, int amount) async {
    try {
      final docRef = _firestore
          .collection('users')
          .doc(_userId)
          .collection('language_progress')
          .doc(languageCode);

      await docRef.update({
        'totalXP': FieldValue.increment(amount),
      });

      // Also update global user XP
      await _firestore.collection('users').doc(_userId).update({
        'totalXP': FieldValue.increment(amount),
      });

      print("✅ Added $amount XP for $languageCode");
    } catch (e) {
      print("Error adding XP: $e");
    }
  }

  // Check if a level is unlocked
  Future<bool> isLevelUnlocked(String languageCode, String levelId) async {
    try {
      final doc = await _firestore
          .collection('users')
          .doc(_userId)
          .collection('language_progress')
          .doc(languageCode)
          .get();

      if (doc.exists) {
        final completedLevels = List<String>.from(doc.data()?['completedLevels'] ?? []);

        // Level 1 is always unlocked
        if (levelId == 'level1') return true;

        // Check if previous level is completed
        // Extract level number (e.g., level2 -> 2)
        final levelNum = int.tryParse(levelId.replaceAll('level', '')) ?? 0;
        final previousLevel = 'level${levelNum - 1}';
        return completedLevels.contains(previousLevel);
      }
      return levelId == 'level1';
    } catch (e) {
      print("Error checking level unlock: $e");
      return levelId == 'level1';
    }
  }

  // Get level progress (completed status)
  Future<Map<String, dynamic>?> getLevelProgress(String languageCode, String levelId) async {
    try {
      final doc = await _firestore
          .collection('users')
          .doc(_userId)
          .collection('language_progress')
          .doc(languageCode)
          .get();

      if (doc.exists) {
        final completedLevels = List<String>.from(doc.data()?['completedLevels'] ?? []);
        if (completedLevels.contains(levelId)) {
          return {'completed': true, 'levelId': levelId};
        }
      }
      return null;
    } catch (e) {
      print("Error getting level progress: $e");
      return null;
    }
  }

  // Complete a level
  Future<void> completeLevel(String languageCode, String levelId, int xpEarned, int totalAttempts) async {
    try {
      final docRef = _firestore
          .collection('users')
          .doc(_userId)
          .collection('language_progress')
          .doc(languageCode);

      final doc = await docRef.get();
      final completedLevels = List<String>.from(doc.data()?['completedLevels'] ?? []);

      if (!completedLevels.contains(levelId)) {
        completedLevels.add(levelId);

        await docRef.update({
          'completedLevels': completedLevels,
          'totalXP': FieldValue.increment(xpEarned),
        });

        // Also update global user XP
        await _firestore.collection('users').doc(_userId).update({
          'totalXP': FieldValue.increment(xpEarned),
        });

        // Update streak
        await _updateStreak(languageCode);

        print("✅ Level $levelId completed! +$xpEarned XP");
      }
    } catch (e) {
      print("Error completing level: $e");
    }
  }

  // Update streak
  Future<void> _updateStreak(String languageCode) async {
    try {
      final docRef = _firestore
          .collection('users')
          .doc(_userId)
          .collection('language_progress')
          .doc(languageCode);

      final doc = await docRef.get();
      final lastActive = doc.data()?['lastActive'] as Timestamp?;
      final currentStreak = doc.data()?['streak'] ?? 0;

      if (lastActive != null) {
        final lastDate = lastActive.toDate();
        final now = DateTime.now();
        final difference = now.difference(lastDate).inDays;

        if (difference == 1) {
          // Consecutive day
          await docRef.update({
            'streak': currentStreak + 1,
            'lastActive': FieldValue.serverTimestamp(),
          });
        } else if (difference > 1) {
          // Streak broken
          await docRef.update({
            'streak': 1,
            'lastActive': FieldValue.serverTimestamp(),
          });
        }
      } else {
        // First activity
        await docRef.update({
          'streak': 1,
          'lastActive': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      print("Error updating streak: $e");
    }
  }

  // Get stars for a specific level
  Future<int> getLevelStars(String languageCode, String lessonId, String levelId) async {
    try {
      final doc = await _firestore
          .collection('users')
          .doc(_userId)
          .collection('language_progress')
          .doc(languageCode)
          .get();

      if (doc.exists) {
        final data = doc.data();
        final progressKey = '${lessonId}_$levelId';
        if (data != null && data.containsKey(progressKey)) {
          final levelData = data[progressKey];
          return levelData['stars'] ?? 0;
        }
      }
      return 0;
    } catch (e) {
      print("Error getting level stars: $e");
      return 0;
    }
  }

  // Save stars for a specific level
  Future<void> saveLevelStars(String languageCode, String lessonId, String levelId, int stars) async {
    try {
      final docRef = _firestore
          .collection('users')
          .doc(_userId)
          .collection('language_progress')
          .doc(languageCode);

      final progressKey = '${lessonId}_$levelId';
      
      // Get existing data to see if we need to update completedLevels
      final doc = await docRef.get();
      final data = doc.data();
      final completedLevels = List<String>.from(data?['completedLevels'] ?? []);
      
      Map<String, dynamic> updateData = {
        progressKey: {
          'completed': true,
          'stars': stars,
          'updatedAt': FieldValue.serverTimestamp(),
        }
      };
      
      if (!completedLevels.contains(levelId)) {
        completedLevels.add(levelId);
        updateData['completedLevels'] = completedLevels;
      }

      await docRef.set(updateData, SetOptions(merge: true));

      print("✅ Saved $stars stars for $levelId");
    } catch (e) {
      print("Error saving level stars: $e");
    }
  }
}