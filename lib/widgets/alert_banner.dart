import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

enum AlertKind { error, warn, info }

class AlertBanner extends StatelessWidget {
  const AlertBanner(this.message, {super.key, this.kind = AlertKind.error});

  final String message;
  final AlertKind kind;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (kind) {
      AlertKind.error => (AppColors.errBg, AppColors.errInk),
      AlertKind.warn => (AppColors.warnBg, AppColors.warnInk),
      AlertKind.info => (AppColors.blue50, const Color(0xFF1E3A8A)),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        message,
        style: TextStyle(color: fg, fontSize: 13.5, height: 1.4),
      ),
    );
  }
}