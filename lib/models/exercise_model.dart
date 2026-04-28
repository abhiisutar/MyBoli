enum ExerciseType {
  wordMatch,
  imageSelect,
  multipleChoice,
  listening,
  sentenceMatch,
  learnSentence,
}

class ExerciseOption {
  final String wordId;
  final String text;
  final bool isCorrect;
  final String? imageUrl;

  ExerciseOption({
    required this.wordId,
    required this.text,
    required this.isCorrect,
    this.imageUrl,
  });
}

class Exercise {
  final String id;
  final ExerciseType type;
  final String question;
  final String? wordId;
  final String? wordText;
  final String? imageUrl;
  final List<String> options; // Changed to List<String> for simplicity
  final String? audioText;
  final String? sentenceId;
  final String correctAnswer;

  Exercise({
    required this.id,
    required this.type,
    required this.question,
    this.wordId,
    this.wordText,
    this.imageUrl,
    required this.options,
    this.audioText,
    this.sentenceId,
    required this.correctAnswer,
  });
}