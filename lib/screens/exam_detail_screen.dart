import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../core/theme.dart';
import '../models/exam.dart';
import '../state/auth_controller.dart';
import '../widgets/alert_banner.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/status_badge.dart';
import 'exam_session_screen.dart';

class ExamDetailScreen extends StatefulWidget {
  const ExamDetailScreen({super.key, required this.exam});

  final Exam exam;

  @override
  State<ExamDetailScreen> createState() => _ExamDetailScreenState();
}

class _ExamDetailScreenState extends State<ExamDetailScreen> {
  static final _fmt = DateFormat('MMM d, y · h:mm a');

  bool _busy = false;
  String? _error;

  String? get _blockReason => switch (widget.exam.availability) {
        ExamAvailability.open => null,
        ExamAvailability.upcoming => 'This examination is not open yet.',
        ExamAvailability.closed => 'This examination has closed.',
        ExamAvailability.unknown =>
          "This examination's availability could not be determined.",
      };

  Future<void> _confirmAndStart() async {
    final minutes = widget.exam.duration;
    final ok = await confirmDialog(
      context,
      title: 'Start examination?',
      message: '${minutes != null ? 'You will have $minutes minutes to finish. ' : ''}'
          'The timer starts as soon as you begin.',
      confirmLabel: 'Start',
    );
    if (ok && mounted) await _start();
  }

  Future<void> _start() async {
    final api = context.read<ApiClient>();
    final auth = context.read<AuthController>();
    final nav = Navigator.of(context);

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final attempt = await api.startSession(widget.exam.examId);
      final paper = await api.getQuestions(widget.exam.examId);
      if (!mounted) return;
      nav.push(
        MaterialPageRoute(
          builder: (_) => ExamSessionScreen(
            paper: paper,
            initialSeconds: paper.timeRemaining ?? attempt.timeRemaining,
          ),
        ),
      );
    } on SessionExpiredException {
      auth.expireSession();
      nav.popUntil((r) => r.isFirst);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Unexpected error. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final exam = widget.exam;
    final reason = _blockReason;

    return Scaffold(
      appBar: AppBar(title: const Text('Examination')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          exam.title,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            height: 1.35,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusBadge(exam.availability),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 28,
                    runSpacing: 12,
                    children: [
                      if (exam.duration != null)
                        _Detail('Duration', '${exam.duration} minutes'),
                      if (exam.start != null)
                        _Detail('Starts', _fmt.format(exam.start!)),
                      if (exam.end != null)
                        _Detail('Ends', _fmt.format(exam.end!)),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (reason != null)
            AlertBanner(reason, kind: AlertKind.warn)
          else
            const AlertBanner(
              'The timer starts as soon as you begin. Make sure you have a '
              'stable internet connection before starting.',
              kind: AlertKind.info,
            ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            AlertBanner(_error!),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: (reason != null || _busy) ? null : _confirmAndStart,
            child: _busy
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : const Text('Start Examination'),
          ),
        ],
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label,
            style: const TextStyle(fontSize: 12, color: AppColors.muted)),
        const SizedBox(height: 1),
        Text(value,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      ],
    );
  }
}