import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

/// Same palette as the PyProctor student web portal.
class AppColors {
  static const blue700 = Color(0xFF1D4ED8);
  static const blue600 = Color(0xFF2563EB);
  static const blue100 = Color(0xFFDBEAFE);
  static const blue50 = Color(0xFFEFF6FF);
  static const ink = Color(0xFF0F172A);
  static const muted = Color(0xFF475569);
  static const line = Color(0xFFE2E8F0);
  static const bg = Color(0xFFF4F7FB);
  static const inputBorder = Color(0xFFCBD5E1);

  static const okBg = Color(0xFFDCFCE7);
  static const okInk = Color(0xFF166534);
  static const warnBg = Color(0xFFFEF3C7);
  static const warnInk = Color(0xFF92400E);
  static const errBg = Color(0xFFFEE2E2);
  static const errInk = Color(0xFF991B1B);
  static const upcomingInk = Color(0xFF1E40AF);
  static const neutralBg = Color(0xFFE5E7EB);
  static const neutralInk = Color(0xFF374151);
}

const double kRadius = 12;

OutlineInputBorder _inputBorder(Color color, [double width = 1]) =>
    OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: color, width: width),
    );

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.blue600,
    brightness: Brightness.light,
  ).copyWith(
    primary: AppColors.blue600,
    onPrimary: Colors.white,
    surface: Colors.white,
    onSurface: AppColors.ink,
    error: AppColors.errInk,
  );

  final base = ThemeData(useMaterial3: true, colorScheme: scheme);
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.bg,
    textTheme: base.textTheme.apply(
      fontFamily: GoogleFonts.montserrat().fontFamily,
      bodyColor: AppColors.ink,
      displayColor: AppColors.ink,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: AppColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: const Border(bottom: BorderSide(color: AppColors.line)),
      titleTextStyle: GoogleFonts.montserrat(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: AppColors.blue700,
      ),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kRadius),
        side: const BorderSide(color: AppColors.line),
      ),
    ),
    drawerTheme: const DrawerThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: _inputBorder(AppColors.inputBorder),
      enabledBorder: _inputBorder(AppColors.inputBorder),
      focusedBorder: _inputBorder(AppColors.blue600, 2),
      errorBorder: _inputBorder(AppColors.errInk),
      focusedErrorBorder: _inputBorder(AppColors.errInk, 2),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.blue600,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle:
            GoogleFonts.montserrat(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.blue700,
        minimumSize: const Size.fromHeight(48),
        side: const BorderSide(color: AppColors.blue100),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle:
            GoogleFonts.montserrat(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}