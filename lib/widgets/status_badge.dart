import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../models/exam.dart';

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.availability, {super.key});

  final ExamAvailability availability;

  @override
  Widget build(BuildContext context) {
    final (label, bg, fg) = switch (availability) {
      ExamAvailability.open => ('Open', AppColors.okBg, AppColors.okInk),
      ExamAvailability.upcoming =>
        ('Not yet open', AppColors.blue100, AppColors.upcomingInk),
      ExamAvailability.closed =>
        ('Closed', AppColors.neutralBg, AppColors.neutralInk),
      ExamAvailability.unknown =>
        ('Status unknown', AppColors.neutralBg, AppColors.neutralInk),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}