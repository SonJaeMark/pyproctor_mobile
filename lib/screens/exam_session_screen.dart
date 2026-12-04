import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../core/theme.dart';
import '../models/question.dart';
import '../widgets/alert_banner.dart';
import '../widgets/confirm_dialog.dart';
import 'submitted_screen.dart';

class ExamSessionScreen extends StatefulWidget {
  const ExamSessionScreen({
    super.key,
    required this.paper,
    required this.initialSeconds,
  });

  final ExamPaper paper;
  final int initialSeconds;

  @override
  State<ExamSessionScreen> createState() => _ExamSessionScreenState();
}

class _ExamSessionScreenState extends State<ExamSessionScreen> {
  late final DateTime _deadline;
  late final Timer _ticker;
  final ValueNotifier<int> _remaining = ValueNotifier<int>(0);

  final Map<String, String> _choices = {}; // questionId -> choiceId
  final Map<String, String> _texts = {}; // questionId -> text

  bool _submitting = false;
  bool _timeUp = false;
  String? _error;

  List<Question> get _questions => widget.paper.questions;
  bool get _locked => _submitting || _timeUp;

  @override
  void initState() {
    super.initState();
    _deadline = DateTime.now().add(Duration(seconds: widget.initialSeconds));
    _remaining.value = widget.initialSeconds;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    _ticker.cancel();
    _remaining.dispose();
    super.dispose();
  }

  // Based on the wall clock, so it stays correct if the app is throttled.
  void _tick() {
    if (!mounted) return;
    final ms = _deadline.difference(DateTime.now()).inMilliseconds;
    final left = ms <= 0 ? 0 : (ms / 1000).ceil();
    _remaining.value = left;
    if (left == 0 && !_timeUp && !_submitting) {
      setState(() => _timeUp = true);
      _submit(); // auto-submit when time is up
    }
  }

  // ------------------------------------------------------------ answers

  bool _isAnswered(Question q) => q.hasChoices
      ? _choices.containsKey(q.id)
      : (_texts[q.id]?.trim().isNotEmpty ?? false);

  int get _answered => _questions.where(_isAnswered).length;

  void _setChoice(Question q, String choiceId) {
    setState(() => _choices[q.id] = choiceId);
  }

  void _setText(Question q, String value) {
    final was = _isAnswered(q);
    _texts[q.id] = value;
    if (was != _isAnswered(q)) setState(() {}); // only refresh the counter
  }

  List<Map<String, dynamic>> _payload() {
    final out = <Map<String, dynamic>>[];
    for (final q in _questions) {
      if (q.hasChoices) {
        final c = _choices[q.id];
        if (c != null) out.add({'questionId': q.id, 'selectedChoiceId': c});
      } else {
        final t = _texts[q.id]?.trim() ?? '';
        if (t.isNotEmpty) out.add({'questionId': q.id, 'answerText': t});
      }
    }
    return out;
  }

  // ------------------------------------------------------------- submit

  Future<void> _confirmSubmit() async {
    final unanswered = _questions.length - _answered;
    final ok = await confirmDialog(
      context,
      title: 'Submit your examination?',
      message: '${unanswered > 0 ? 'You have $unanswered unanswered '
          'question${unanswered == 1 ? '' : 's'}. ' : ''}'
          'Submitting will finalize your answers. You will not be able to '
          'change them afterwards.',
      confirmLabel: 'Yes, submit',
      cancelLabel: 'Keep working',
    );
    if (ok && mounted) _submit();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final api = context.read<ApiClient>();
    final nav = Navigator.of(context);

    setState(() {
      _submitting = true;
      _error = null;
    });

    void done() {
      _ticker.cancel();
      nav.pushReplacement(
        MaterialPageRoute(builder: (_) => const SubmittedScreen()),
      );
    }

    try {
      await api.submitSession(
        widget.paper.attemptId,
        answers: _payload(),
        timeRemaining: _remaining.value,
      );
      if (mounted) done();
    } on ApiException catch (e) {
      // The first request may have succeeded while its response was lost.
      if (e.statusCode == 409 &&
          e.message.toLowerCase().contains('already submitted')) {
        if (mounted) done();
        return;
      }
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = 'Unexpected error. Please try again.';
        });
      }
    }
  }

  Future<void> _onBack(bool didPop) async {
    if (didPop || _submitting) return;
    final leave = await confirmDialog(
      context,
      title: 'Leave the examination?',
      message: 'Your answers are not saved until you submit. '
          'If you leave now, they will be lost.',
      confirmLabel: 'Leave',
      cancelLabel: 'Keep working',
    );
    if (leave && mounted) Navigator.of(context).pop();
  }

  // -------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final paper = widget.paper;
    final total = _questions.length;
    final totalSeconds = (paper.duration != null && paper.duration! > 0)
        ? paper.duration! * 60
        : (widget.initialSeconds > 0 ? widget.initialSeconds : 1);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) => _onBack(didPop),
      child: Scaffold(
        appBar: AppBar(
          title: Text(paper.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        body: Column(
          children: [
            _TimerHeader(
              remaining: _remaining,
              totalSeconds: totalSeconds,
              answered: _answered,
              total: total,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  if (paper.instruction.trim().isNotEmpty) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Instructions',
                              style: TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              paper.instruction,
                              style: const TextStyle(
                                  color: AppColors.muted, height: 1.45),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (_timeUp) ...[
                    const AlertBanner(
                      'Time is up. Your answers are being submitted.',
                      kind: AlertKind.warn,
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (total == 0)
                    const AlertBanner(
                      'This examination has no questions yet.',
                      kind: AlertKind.warn,
                    ),
                  for (var i = 0; i < total; i++)
                    _QuestionCard(
                      key: ValueKey(_questions[i].id),
                      index: i + 1,
                      question: _questions[i],
                      selectedChoiceId: _choices[_questions[i].id],
                      initialText: _texts[_questions[i].id] ?? '',
                      enabled: !_locked,
                      onChoice: (id) => _setChoice(_questions[i], id),
                      onText: (v) => _setText(_questions[i], v),
                    ),
                  if (_error != null) ...[
                    AlertBanner(_error!),
                    const SizedBox(height: 12),
                  ],
                  const SizedBox(height: 6),
                  FilledButton(
                    onPressed: (_submitting || total == 0)
                        ? null
                        : (_timeUp ? _submit : _confirmSubmit),
                    child: _submitting
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : Text(_timeUp ? 'Try again' : 'Submit Examination'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------- widgets

class _TimerHeader extends StatelessWidget {
  const _TimerHeader({
    required this.remaining,
    required this.totalSeconds,
    required this.answered,
    required this.total,
  });

  final ValueNotifier<int> remaining;
  final int totalSeconds;
  final int answered;
  final int total;

  static String _fmt(int s) {
    String p(int n) => n.toString().padLeft(2, '0');
    final h = s ~/ 3600, m = (s % 3600) ~/ 60, sec = s % 60;
    return h > 0 ? '$h:${p(m)}:${p(sec)}' : '${p(m)}:${p(sec)}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: ValueListenableBuilder<int>(
        valueListenable: remaining,
        builder: (context, left, _) {
          final low = left <= 300;
          final color = low ? AppColors.errInk : AppColors.blue700;
          return Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Time remaining',
                          style: TextStyle(
                              fontSize: 12, color: AppColors.muted)),
                      Text(
                        _fmt(left),
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          color: color,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Text(
                    '$answered of $total answered',
                    style: const TextStyle(
                        fontSize: 13, color: AppColors.muted),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: (left / totalSeconds).clamp(0.0, 1.0),
                  minHeight: 6,
                  backgroundColor: AppColors.line,
                  color: low ? AppColors.errInk : AppColors.blue600,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    super.key,
    required this.index,
    required this.question,
    required this.selectedChoiceId,
    required this.initialText,
    required this.enabled,
    required this.onChoice,
    required this.onText,
  });

  final int index;
  final Question question;
  final String? selectedChoiceId;
  final String initialText;
  final bool enabled;
  final ValueChanged<String> onChoice;
  final ValueChanged<String> onText;

  String get _points {
    final p = question.points;
    if (p <= 0) return '';
    final text = p == p.roundToDouble() ? p.toInt().toString() : p.toString();
    return '$text ${p == 1 ? 'point' : 'points'}';
  }

  Widget _input() => switch (question.type) {
        QuestionType.multipleChoice || QuestionType.trueFalse => Column(
            children: [
              for (final c in question.choices)
                _ChoiceTile(
                  text: c.text,
                  selected: c.id == selectedChoiceId,
                  enabled: enabled,
                  onTap: () => onChoice(c.id),
                ),
            ],
          ),
        QuestionType.identification => _TextAnswer(
            initialText: initialText,
            enabled: enabled,
            onChanged: onText,
            hint: 'Type your answer',
          ),
        QuestionType.essay => _TextAnswer(
            initialText: initialText,
            enabled: enabled,
            onChanged: onText,
            hint: 'Write your answer',
            minLines: 5,
          ),
        QuestionType.unknown => const AlertBanner(
            'This question type is not supported yet.',
            kind: AlertKind.warn,
          ),
      };

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '$index. ',
                      style: const TextStyle(color: AppColors.blue700),
                    ),
                    TextSpan(text: question.text),
                  ],
                ),
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                ),
              ),
              if (_points.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(_points,
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.muted)),
              ],
              const SizedBox(height: 12),
              _input(),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.text,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String text;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(8);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? AppColors.blue50 : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: selected ? AppColors.blue600 : AppColors.line,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: enabled ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 20,
                  color: selected ? AppColors.blue600 : AppColors.muted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(text,
                      style: const TextStyle(fontSize: 14.5, height: 1.35)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TextAnswer extends StatefulWidget {
  const _TextAnswer({
    required this.initialText,
    required this.enabled,
    required this.onChanged,
    required this.hint,
    this.minLines = 1,
  });

  final String initialText;
  final bool enabled;
  final ValueChanged<String> onChanged;
  final String hint;
  final int minLines;

  @override
  State<_TextAnswer> createState() => _TextAnswerState();
}

class _TextAnswerState extends State<_TextAnswer> {
  late final TextEditingController _c =
      TextEditingController(text: widget.initialText);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final multi = widget.minLines > 1;
    return TextField(
      controller: _c,
      enabled: widget.enabled,
      minLines: widget.minLines,
      maxLines: multi ? 10 : 1,
      keyboardType: multi ? TextInputType.multiline : TextInputType.text,
      textInputAction: multi ? TextInputAction.newline : TextInputAction.done,
      onChanged: widget.onChanged,
      decoration: InputDecoration(hintText: widget.hint),
    );
  }
}