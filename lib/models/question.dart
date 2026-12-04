import '../api/api_exception.dart';

enum QuestionType { multipleChoice, trueFalse, identification, essay, unknown }

class Choice {
  const Choice({required this.id, required this.text});
  final String id;
  final String text;
}

class Question {
  const Question({
    required this.id,
    required this.text,
    required this.type,
    required this.points,
    required this.choices,
  });

  final String id;
  final String text;
  final QuestionType type;
  final double points;
  final List<Choice> choices;

  bool get hasChoices =>
      type == QuestionType.multipleChoice || type == QuestionType.trueFalse;

  static QuestionType _type(dynamic v) => switch (v.toString().toUpperCase()) {
        'MULTIPLE_CHOICE' => QuestionType.multipleChoice,
        'TRUE_FALSE' => QuestionType.trueFalse,
        'IDENTIFICATION' => QuestionType.identification,
        'ESSAY' => QuestionType.essay,
        _ => QuestionType.unknown,
      };

  static Question? tryParse(Map<String, dynamic> json) {
    final id = json['questionId'];
    if (id is! String || id.isEmpty) return null;

    final choices = <Choice>[];
    final raw = json['choices'];
    if (raw is List) {
      for (final c in raw) {
        if (c is Map && c['choiceId'] is String) {
          choices.add(Choice(
            id: c['choiceId'] as String,
            text: (c['choiceText'] ?? '').toString(),
          ));
        }
      }
    }

    final pts = json['points'];
    return Question(
      id: id,
      text: (json['questionText'] ?? '').toString(),
      type: _type(json['questionType']),
      points: pts is num ? pts.toDouble() : 0,
      choices: choices,
    );
  }
}

/// Response of GET /api/v1/exam/{examId}/questions
class ExamPaper {
  const ExamPaper({
    required this.examId,
    required this.title,
    required this.instruction,
    required this.duration,
    required this.attemptId,
    required this.timeRemaining,
    required this.questions,
  });

  final String examId;
  final String title;
  final String instruction;
  final int? duration; // minutes
  final String attemptId;
  final int? timeRemaining; // seconds
  final List<Question> questions;

  factory ExamPaper.fromJson(Map<String, dynamic> json) {
    final attemptId = json['attemptId'];
    if (attemptId is! String || attemptId.isEmpty) {
      throw const ApiException(
          'The examination session could not be loaded.', 502);
    }

    final questions = <Question>[];
    final raw = json['questions'];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) {
          final q = Question.tryParse(Map<String, dynamic>.from(item));
          if (q != null) questions.add(q);
        }
      }
    }

    final dur = json['duration'];
    final left = json['timeRemaining'];
    return ExamPaper(
      examId: (json['examId'] ?? '').toString(),
      title: (json['title'] ?? 'Examination').toString(),
      instruction: (json['instruction'] ?? '').toString(),
      duration: dur is num ? dur.toInt() : null,
      attemptId: attemptId,
      timeRemaining: left is num ? left.toInt() : null,
      questions: questions,
    );
  }
}