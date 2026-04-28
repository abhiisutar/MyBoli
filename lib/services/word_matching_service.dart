import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class WordMatchingService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get _userId => _auth.currentUser?.uid ?? 'anonymous';

  Future<List<Map<String, dynamic>>> getLearnedWords(String learningLanguageCode) async {
    try {
      print("🔍 Fetching learned words for: $learningLanguageCode, User: $_userId");

      final snapshot = await _firestore
          .collection('users')
          .doc(_userId)
          .collection('learned_words')
          .where('languageCode', isEqualTo: learningLanguageCode)
          .get();

      print("📊 Found ${snapshot.docs.length} words in Firestore");

      if (snapshot.docs.isEmpty) {
        print("⚠️ No words found for language: $learningLanguageCode");
        return [];
      }

      final words = snapshot.docs.map((doc) {
        final data = doc.data();
        print("📝 Word: ${data['word']} -> ${data['meaning']}");
        return {
          'id': doc.id,
          'word': data['word'] ?? '',
          'meaning': data['meaning'] ?? '',
          'pronunciation': data['pronunciation'] ?? '',
          'strength': data['strength'] ?? 0.3,
        };
      }).toList();

      return words;
    } catch (e) {
      print("❌ Error getting learned words: $e");
      return [];
    }
  }

  Future<void> saveLearnedWord(String word, String meaning, String pronunciation, String languageCode) async {
    try {
      print("💾 Saving word: '$word' -> '$meaning' (lang: $languageCode)");

      await _firestore
          .collection('users')
          .doc(_userId)
          .collection('learned_words')
          .doc(word)
          .set({
        'word': word,
        'meaning': meaning,
        'pronunciation': pronunciation,
        'languageCode': languageCode,
        'learnedAt': FieldValue.serverTimestamp(),
        'reviewCount': 0,
        'correctCount': 0,
        'lastReviewed': null,
        'strength': 0.3,
      }, SetOptions(merge: true));

      print("✅ Successfully saved word: $word");
    } catch (e) {
      print("❌ Error saving word: $e");
    }
  }

  Future<void> updateWordStrength(String wordId, bool isCorrect) async {
    try {
      final docRef = _firestore
          .collection('users')
          .doc(_userId)
          .collection('learned_words')
          .doc(wordId);

      final doc = await docRef.get();
      if (doc.exists) {
        final currentStrength = doc.data()?['strength'] ?? 0.3;
        final currentCorrectCount = doc.data()?['correctCount'] ?? 0;
        final currentReviewCount = doc.data()?['reviewCount'] ?? 0;

        double newStrength;
        if (isCorrect) {
          newStrength = (currentStrength + 0.1).clamp(0.0, 1.0);
        } else {
          newStrength = (currentStrength - 0.15).clamp(0.0, 1.0);
        }

        await docRef.update({
          'strength': newStrength,
          'correctCount': isCorrect ? currentCorrectCount + 1 : currentCorrectCount,
          'reviewCount': currentReviewCount + 1,
          'lastReviewed': FieldValue.serverTimestamp(),
        });

        print("✅ Updated strength for: $wordId (new: $newStrength)");
      }
    } catch (e) {
      print("❌ Error updating word strength: $e");
    }
  }
}