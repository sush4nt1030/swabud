/// SWABUD brand for the app (DESIGN.md): night navy, lime for the one main action, Sora and Inter.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const lime = Color(0xFFC6F36A);
const navy = Color(0xFF0A1633);
const night = Color(0xFF050816);

class Sw extends ThemeExtension<Sw> {
  final bool dark;
  final Color bg, surface, surface2, raised, ink, ink2, muted, line, lineStrong, crimson, blue, violet, ok, pink, info;
  const Sw({
    required this.dark,
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.raised,
    required this.ink,
    required this.ink2,
    required this.muted,
    required this.line,
    required this.lineStrong,
    required this.crimson,
    required this.blue,
    required this.violet,
    required this.ok,
    required this.pink,
    required this.info,
  });

  static const darkT = Sw(
    dark: true,
    bg: night,
    surface: Color(0xFF0B1129),
    surface2: Color(0xFF080D21),
    raised: Color(0xFF111A3A),
    ink: Color(0xFFF5F7FF),
    ink2: Color(0xFFC9D0E6),
    muted: Color(0xFF8F9ABD),
    line: Color(0x17FFFFFF),
    lineStrong: Color(0x2EFFFFFF),
    crimson: Color(0xFFFF5A6E),
    blue: Color(0xFF4F6BFF),
    violet: Color(0xFF8B5CF6),
    ok: Color(0xFF86EFAC),
    pink: Color(0xFFF9A8D4),
    info: Color(0xFF7DD3FC),
  );

  static const lightT = Sw(
    dark: false,
    bg: Color(0xFFF6F7FB),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFF0F2F8),
    raised: Color(0xFFFFFFFF),
    ink: Color(0xFF0A1633),
    ink2: Color(0xFF2C3859),
    muted: Color(0xFF5C6886),
    line: Color(0xFFE2E6F1),
    lineStrong: Color(0xFFC8CFE3),
    crimson: Color(0xFFD7193A),
    blue: Color(0xFF3550E6),
    violet: Color(0xFF6D3FD8),
    ok: Color(0xFF14803F),
    pink: Color(0xFFB3266E),
    info: Color(0xFF0567A3),
  );

  static const _catDark = {
    'hackathons': Color(0xFFB9A4FF),
    'ctf': Color(0xFF5EEAD4),
    'internships': Color(0xFF7DD3FC),
    'jobs': Color(0xFFFCD34D),
    'scholarships': Color(0xFF86EFAC),
    'events': Color(0xFFF9A8D4),
    'courses': Color(0xFFA5B4FC),
    'volunteering': Color(0xFFFDA4AF),
    'programs': Color(0xFFC6F36A),
  };
  static const _catLight = {
    'hackathons': Color(0xFF6D3FD8),
    'ctf': Color(0xFF0B7A6E),
    'internships': Color(0xFF0567A3),
    'jobs': Color(0xFF9A5B00),
    'scholarships': Color(0xFF14803F),
    'events': Color(0xFFB3266E),
    'courses': Color(0xFF3B47C4),
    'volunteering': Color(0xFFC0263F),
    'programs': Color(0xFF3E6B00),
  };

  Color cat(String id) => (dark ? _catDark : _catLight)[id] ?? (dark ? lime : navy);

  /// The lime used for marks and icons on the current background (lime is too light on white).
  Color get accent => dark ? lime : const Color(0xFF3E6B00);

  Color status(String s) => switch (s) {
        'closing' => crimson,
        'live' => pink,
        'open' || 'rolling' => ok,
        'upcoming' || 'recurring' => info,
        _ => muted,
      };

  @override
  Sw copyWith() => this;

  @override
  Sw lerp(ThemeExtension<Sw>? other, double t) => t < 0.5 ? this : (other as Sw? ?? this);
}

extension SwX on BuildContext {
  Sw get sw => Theme.of(this).extension<Sw>()!;
}

TextStyle display(double size, {FontWeight w = FontWeight.w800, Color? color, double height = 1.12}) => TextStyle(
      fontFamily: 'Sora',
      fontSize: size,
      fontWeight: w,
      height: height,
      letterSpacing: -0.035 * size,
      color: color,
    );

const tabular = [FontFeature.tabularFigures()];

ThemeData buildTheme(bool dark) {
  final s = dark ? Sw.darkT : Sw.lightT;
  final scheme = ColorScheme(
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: dark ? lime : navy,
    onPrimary: dark ? navy : Colors.white,
    secondary: s.blue,
    onSecondary: Colors.white,
    error: s.crimson,
    onError: Colors.white,
    surface: s.surface,
    onSurface: s.ink,
    onSurfaceVariant: s.muted,
    outline: s.lineStrong,
    outlineVariant: s.line,
    surfaceContainerHighest: s.raised,
    surfaceContainerHigh: s.raised,
    surfaceContainer: s.surface,
    surfaceContainerLow: s.surface,
    surfaceContainerLowest: s.bg,
  );
  TextStyle inter(double size, FontWeight w, Color c, [double h = 1.45]) =>
      TextStyle(fontFamily: 'Inter', fontSize: size, fontWeight: w, color: c, height: h);
  final pill = const StadiumBorder();
  return ThemeData(
    useMaterial3: true,
    brightness: scheme.brightness,
    colorScheme: scheme,
    fontFamily: 'Inter',
    scaffoldBackgroundColor: s.bg,
    canvasColor: s.bg,
    dividerColor: s.line,
    splashFactory: InkSparkle.splashFactory,
    extensions: [s],
    textTheme: TextTheme(
      displaySmall: display(32, color: s.ink),
      headlineMedium: display(26, color: s.ink),
      headlineSmall: display(22, w: FontWeight.w700, color: s.ink),
      titleLarge: display(19, w: FontWeight.w700, color: s.ink, height: 1.2),
      titleMedium: inter(16, FontWeight.w700, s.ink, 1.3),
      titleSmall: inter(14, FontWeight.w600, s.ink, 1.3),
      bodyLarge: inter(16, FontWeight.w400, s.ink2, 1.55),
      bodyMedium: inter(14.5, FontWeight.w400, s.ink2, 1.5),
      bodySmall: inter(13, FontWeight.w400, s.muted, 1.4),
      labelLarge: inter(15, FontWeight.w700, s.ink, 1.2),
      labelMedium: inter(13, FontWeight.w600, s.ink2, 1.2),
      labelSmall: inter(11.5, FontWeight.w600, s.muted, 1.2),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: s.bg,
      foregroundColor: s.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: display(20, w: FontWeight.w700, color: s.ink),
      systemOverlayStyle: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: s.surface,
        systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: s.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 68,
      indicatorColor: dark ? lime.withValues(alpha: 0.16) : navy.withValues(alpha: 0.08),
      labelTextStyle: WidgetStateProperty.resolveWith((st) => inter(
            12,
            st.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
            st.contains(WidgetState.selected) ? s.ink : s.muted,
            1.2,
          )),
      iconTheme: WidgetStateProperty.resolveWith((st) => IconThemeData(
            size: 24,
            color: st.contains(WidgetState.selected) ? (dark ? lime : navy) : s.muted,
          )),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: lime,
        foregroundColor: navy,
        disabledBackgroundColor: s.line,
        disabledForegroundColor: s.muted,
        minimumSize: const Size(48, 50),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        shape: pill,
        textStyle: inter(15.5, FontWeight.w700, navy, 1.2),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: s.ink,
        side: BorderSide(color: s.lineStrong),
        minimumSize: const Size(48, 50),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: pill,
        textStyle: inter(15, FontWeight.w600, s.ink, 1.2),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: s.accent,
        textStyle: inter(14.5, FontWeight.w700, s.accent, 1.2),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: s.surface,
      hintStyle: inter(15, FontWeight.w400, s.muted),
      labelStyle: inter(15, FontWeight.w500, s.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: s.line)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: s.lineStrong)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: s.accent, width: 1.6)),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: s.crimson)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: s.surface,
      selectedColor: dark ? lime.withValues(alpha: 0.16) : navy.withValues(alpha: 0.08),
      side: BorderSide(color: s.lineStrong),
      shape: pill,
      labelStyle: inter(14, FontWeight.w600, s.ink2, 1.2),
      secondaryLabelStyle: inter(14, FontWeight.w700, s.ink, 1.2),
      checkmarkColor: s.accent,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: s.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: s.lineStrong,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: s.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? const Color(0xFFE9EDFA) : navy,
      contentTextStyle: inter(14.5, FontWeight.w600, dark ? navy : Colors.white, 1.3),
      actionTextColor: dark ? navy : lime,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.selected) ? navy : s.muted),
      trackColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.selected) ? lime : s.surface2),
      trackOutlineColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.selected) ? lime : s.lineStrong),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: s.accent),
    listTileTheme: ListTileThemeData(iconColor: s.ink2, textColor: s.ink),
  );
}
