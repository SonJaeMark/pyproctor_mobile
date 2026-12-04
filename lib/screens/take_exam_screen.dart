import 'package:material_ui/material_ui.dart';
import 'exam_detail_screen.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../core/theme.dart';
import '../models/exam.dart';
import '../state/auth_controller.dart';
import '../widgets/alert_banner.dart';
import '../widgets/status_badge.dart';

class TakeExamScreen extends StatefulWidget {
  const TakeExamScreen({super.key});

  @override
  State<TakeExamScreen> createState() => _TakeExamScreenState();
}

class _TakeExamScreenState extends State<TakeExamScreen> {
  late Future<List<Exam>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Exam>> _load() async {
    final api = context.read<ApiClient>();
    final auth = context.read<AuthController>();
    try {
      final all = await api.listExams();
      debugPrint('EXAMS: ${all.map((e) => '${e.examId}=${e.attemptStatus}').join(', ')}');
      return all.where((e) => !e.isSubmitted).toList();
    } on SessionExpiredException {
      auth.expireSession();
      rethrow;
    }
  }

  Future<void> _refresh() async {
    final f = _load();
    setState(() => _future = f);
    try {
      await f;
    } catch (_) {}
  }

    Future<void> _openExam(Exam exam) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ExamDetailScreen(exam: exam)),
    );
    // Back from the exam flow: reload the list.
    if (mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final name = context.watch<AuthController>().user?.fullName ?? '';

    return RefreshIndicator(
      onRefresh: _refresh,
      child: FutureBuilder<List<Exam>>(
        future: _future,
        builder: (context, snap) {
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              _Hero(name: name),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                child: _content(snap),
              ),
            ],
          );
        },
      ),
    );
  }

    Widget _content(AsyncSnapshot<List<Exam>> snap) {
    final exams = snap.data;
    final loading = snap.connectionState != ConnectionState.done;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'My Assigned Examinations',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Here are the examinations assigned to your account.',
                    style: TextStyle(color: AppColors.muted, fontSize: 13.5),
                  ),
                ],
              ),
            ),
            if (exams != null && exams.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(
                  '${exams.length} examination${exams.length == 1 ? '' : 's'}',
                  style: const TextStyle(color: AppColors.muted, fontSize: 13),
                ),
              ),
            IconButton(
              tooltip: 'Refresh',
              color: AppColors.blue700,
              onPressed: loading ? null : _refresh,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (snap.hasError)
          _ErrorState(
            message: snap.error is ApiException
                ? (snap.error as ApiException).message
                : 'Could not load your examinations.',
            onRetry: _refresh,
          )
        else if (exams == null || exams.isEmpty)
          const _EmptyState()
        else
          for (final exam in exams) ...[
            _ExamCard(exam: exam, onPressed: () => _openExam(exam)),
            const SizedBox(height: 12),
          ],
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 26),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            name.isEmpty ? 'Welcome back!' : 'Welcome back, $name!',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          const Text(
            'View and manage your assigned examinations below.',
            style: TextStyle(color: AppColors.muted, fontSize: 14.5),
          ),
        ],
      ),
    );
  }
}

class _ExamCard extends StatelessWidget {
  const _ExamCard({required this.exam, required this.onPressed});

  final Exam exam;
  final VoidCallback onPressed;

  static final _fmt = DateFormat('MMM d, y · h:mm a');

  @override
  Widget build(BuildContext context) {
    final isOpen = exam.availability == ExamAvailability.open;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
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
                        fontSize: 16, fontWeight: FontWeight.w600, height: 1.35),
                  ),
                ),
                const SizedBox(width: 8),
                StatusBadge(exam.availability),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 28,
              runSpacing: 10,
              children: [
                if (exam.duration != null)
                  _Detail('Duration', '${exam.duration} minutes'),
                if (exam.start != null) _Detail('Starts', _fmt.format(exam.start!)),
                if (exam.end != null) _Detail('Ends', _fmt.format(exam.end!)),
              ],
            ),
            const SizedBox(height: 16),
            if (isOpen)
              FilledButton(onPressed: onPressed, child: const Text('Start Examination'))
            else
              OutlinedButton(onPressed: onPressed, child: const Text('View Details')),
          ],
        ),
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
        Text(label, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
        const SizedBox(height: 1),
        Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 40, horizontal: 20),
        child: Column(
          children: [
            Text(
              'No assigned examinations available.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            SizedBox(height: 6),
            Text(
              'You currently have no examinations assigned to your account.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AlertBanner(message),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Try again'),
        ),
      ],
    );
  }
}