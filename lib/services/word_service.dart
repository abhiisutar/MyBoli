import 'dart:convert';
import 'package:flutter/services.dart';

class Translation {
  final String text;
  final String pronunciation;

  Translation({
    required this.text,
    required this.pronunciation,
  });

  factory Translation.fromJson(Map<String, dynamic> json) {
    return Translation(
      text: json['text'] ?? '',
      pronunciation: json['pronunciation'] ?? '',
    );
  }
}

class WordData {
  final String image;
  final Map<String, Translation> translations;

  WordData({
    required this.image,
    required this.translations,
  });

  factory WordData.fromJson(Map<String, dynamic> json) {
    final translationsMap = <String, Translation>{};

    if (json['translations'] != null) {
      (json['translations'] as Map<String, dynamic>).forEach((langCode, data) {
        translationsMap[langCode] = Translation.fromJson(data);
      });
    }

    return WordData(
      image: json['image'] ?? '',
      translations: translationsMap,
    );
  }
}

class SentenceData {
  final List<String> images;
  final Map<String, Translation> translations;

  SentenceData({
    required this.images,
    required this.translations,
  });

  factory SentenceData.fromJson(Map<String, dynamic> json) {
    final translationsMap = <String, Translation>{};

    if (json['translations'] != null) {
      (json['translations'] as Map<String, dynamic>).forEach((langCode, data) {
        translationsMap[langCode] = Translation.fromJson(data);
      });
    }

    return SentenceData(
      images: json['images'] != null ? List<String>.from(json['images']) : [],
      translations: translationsMap,
    );
  }
}

class WordService {
  static final WordService _instance = WordService._internal();
  factory WordService() => _instance;
  WordService._internal();

  Map<String, WordData>? _wordsCache;
  Map<String, SentenceData>? _sentencesCache;

  Future<void> _loadData() async {
    if (_wordsCache != null && _sentencesCache != null) return;

    try {
      final String jsonString = await rootBundle.loadString('assets/data/words.json');
      final Map<String, dynamic> jsonMap = json.decode(jsonString);

      _wordsCache = {};
      _sentencesCache = {};

      print("📚 Loading words.json...");
      print("📚 Total keys in JSON: ${jsonMap.keys.length}");

      jsonMap.forEach((key, value) {
        if (key.startsWith('_')) return;

        if (value is Map<String, dynamic>) {
          // Check if this entry has an 'images' array - it's a sentence
          if (value.containsKey('images')) {
            _sentencesCache![key] = SentenceData.fromJson(value);
            print("✅ Loaded SENTENCE: $key");
          }
          // Otherwise it's a word
          else if (value.containsKey('translations')) {
            _wordsCache![key] = WordData.fromJson(value);
            print("✅ Loaded WORD: $key");
          }
        }
      });

      print("✅ Total words loaded: ${_wordsCache!.length}");
      print("✅ Total sentences loaded: ${_sentencesCache!.length}");
      print("📝 Sentence keys: ${_sentencesCache!.keys.toList()}");

    } catch (e) {
      print("❌ Error loading data: $e");
    }
  }

  Future<WordData?> getWord(String wordId) async {
    await _loadData();
    return _wordsCache?[wordId];
  }

  Future<SentenceData?> getSentence(String sentenceId) async {
    await _loadData();
    print("🔍 getSentence called for: $sentenceId");
    print("📚 Available sentences: ${_sentencesCache?.keys.toList()}");
    final result = _sentencesCache?[sentenceId];
    if (result == null) {
      print("❌ Sentence NOT FOUND: $sentenceId");
    } else {
      print("✅ Sentence FOUND: $sentenceId");
    }
    return result;
  }

  Future<String> getTranslatedWord(String wordId, String languageCode) async {
    final word = await getWord(wordId);
    if (word == null) return wordId;

    final translation = word.translations[languageCode];
    if (translation == null) {
      return word.translations['en']?.text ?? wordId;
    }
    return translation.text;
  }

  Future<String> getTranslatedSentence(String sentenceId, String languageCode) async {
    final sentence = await getSentence(sentenceId);
    if (sentence == null) {
      print("⚠️ getTranslatedSentence: Sentence not found - $sentenceId");
      return sentenceId;
    }

    final translation = sentence.translations[languageCode];
    if (translation == null) {
      return sentence.translations['en']?.text ?? sentenceId;
    }
    return translation.text;
  }

  Future<String> getPronunciation(String wordId, String languageCode) async {
    final word = await getWord(wordId);
    if (word == null) return '';

    final translation = word.translations[languageCode];
    if (translation == null) {
      return word.translations['en']?.pronunciation ?? '';
    }
    return translation.pronunciation;
  }

  Future<String> getSentencePronunciation(String sentenceId, String languageCode) async {
    final sentence = await getSentence(sentenceId);
    if (sentence == null) return '';

    final translation = sentence.translations[languageCode];
    if (translation == null) {
      return sentence.translations['en']?.pronunciation ?? '';
    }
    return translation.pronunciation;
  }

  String getImagePath(String wordId) {
    return 'assets/images/$wordId.png';
  }

  List<String> getSentenceImages(SentenceData sentence) {
    return sentence.images;
  }

  Future<void> refreshCache() async {
    _wordsCache = null;
    _sentencesCache = null;
    await _loadData();
  }
}