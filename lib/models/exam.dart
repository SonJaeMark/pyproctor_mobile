enum ExamAvailability { open, upcoming, closed, unknown }

class Exam {
  const Exam({
    required this.examId,
    required this.title,
    this.duration,
    this.start,
    this.end,
    this.attemptStatus,
  });

  final String examId;
  final String title;
  final int? duration; // minutes
  final DateTime? start;
  final DateTime? end;

  /// null | IN_PROGRESS | PAUSED | SUBMITTED (students only).
  final String? attemptStatus;

  bool get isSubmitted => attemptStatus == 'SUBMITTED';

  static final _safeId = RegExp(r'^[\w-]+$');

  /// Returns null for records that are not usable (bad / missing examId).
  static Exam? tryParse(Map<String, dynamic> json) {
    final id = json['examId'];
    if (id is! String || !_safeId.hasMatch(id)) return null;

    DateTime? date(dynamic v) =>
        v is String ? DateTime.tryParse(v)?.toLocal() : null;
    final rawTitle = json['title'];
    final dur = json['duration'];
    final status = json['attemptStatus'];

    return Exam(
      examId: id,
      title: rawTitle is String && rawTitle.trim().isNotEmpty
          ? rawTitle
          : 'Untitled examination',
      duration: dur is num ? dur.toInt() : null,
      start: date(json['startTime']),
      end: date(json['endTime']),
      attemptStatus: status is String ? status : null,
    );
  }

  ExamAvailability get availability {
    final now = DateTime.now();
    if (start != null && now.isBefore(start!)) return ExamAvailability.upcoming;
    if (end != null && now.isAfter(end!)) return ExamAvailability.closed;
    if (start != null || end != null) return ExamAvailability.open;
    return ExamAvailability.unknown;
  }
}