import '../api/api_exception.dart';

class Attempt {
  const Attempt({
    required this.attemptId,
    required this.examId,
    required this.timeRemaining,
    required this.status,
  });

  final String attemptId;
  final String examId;
  final int timeRemaining; // seconds
  final String status;

  factory Attempt.fromJson(Map<String, dynamic> json) {
    final id = json['attemptId'];
    final left = json['timeRemaining'];
    if (id is! String || id.isEmpty || left is! num) {
      throw const ApiException('The examination could not be started.', 502);
    }
    return Attempt(
      attemptId: id,
      examId: (json['examId'] ?? '').toString(),
      timeRemaining: left.toInt(),
      status: (json['status'] ?? '').toString(),
    );
  }
}