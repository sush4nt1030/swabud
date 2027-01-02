/// SWABUD app design: brand navy and lime, Bricolage for titles and numbers, Figtree for text.
/// Every opportunity is a "pass" in its category colour; lists are native rows, not web cards.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const lime = Color(0xFFC6F36A);
const navy = Color(0xFF0F1B2D);

class Sw extends ThemeExtension<Sw> {
  final bool dark;
  final Color bg, surface, surface2, raised, ink, ink2, muted, line, lineStrong, crimson, ok, info, pink, amber;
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
    required this.ok,
    required this.info,
    required this.pink,
    required this.amber,
  });

  static const darkT = Sw(
    dark: true,
    bg: Color(0xFF0B1322),
    surface: Color(0xFF131D31),
    surface2: Color(0xFF0F1829),
    raised: Color(0xFF1A263D),
    ink: Color(0xFFF1F4FA),
    ink2: Color(0xFFC4CDDD),
    muted: Color(0xFF8793AA),
    line: Color(0xFF1F2B42),
    lineStrong: Color(0xFF2E3C58),
    crimson: Color(0xFFFF6B7D),
    ok: Color(0xFF5EE0A0),
    info: Color(0xFF7CC4FF),
    pink: Color(0xFFFF93CB),
    amber: Color(0xFFFFC85C),
  );

  static const lightT = Sw(
    dark: false,
    bg: Color(0xFFEEF1F6),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFF5F7FA),
    raised: Color(0xFFFFFFFF),
    ink: navy,
    ink2: Color(0xFF36435B),
    muted: Color(0xFF66738A),
    line: Color(0xFFE0E5ED),
    lineStrong: Color(0xFFCBD3DF),
    crimson: Color(0xFFD42A44),
    ok: Color(0xFF12884A),
    info: Color(0xFF0B68B0),
    pink: Color(0xFFBE2B78),
    amber: Color(0xFF9A5800),
  );

  /// Deep category colours: pass backgrounds and icon tiles, with white on top, in both themes.
  static const passColors = {
    'hackathons': Color(0xFF5B3FD9),
    'ctf': Color(0xFF0C8276),
    'internships': Color(0xFF1C66C9),
    'jobs': Color(0xFFA2530A),
    'scholarships': Color(0xFF15803D),
    'events': Color(0xFFBA2D6C),
    'courses': Color(0xFF3B47C2),
    'volunteering': Color(0xFFBE2F4A),
    'programs': Color(0xFF4A760E),
  };

  static const _catDark = {
    'hackathons': Color(0xFFB9A7FF),
    'ctf': Color(0xFF5EE6D2),
    'internships': Color(0xFF86C6FF),
    'jobs': Color(0xFFFFC46B),
    'scholarships': Color(0xFF7DE3A3),
    'events': Color(0xFFFF9BCB),
    'courses': Color(0xFFA9B3FF),
    'volunteering': Color(0xFFFF9FAE),
    'programs': lime,
  };

  /// The category colour for text and small marks on the current background.
  Color cat(String id) => dark ? (_catDark[id] ?? lime) : (passColors[id] ?? navy);
  Color pass(String id) => passColors[id] ?? const Color(0xFF2B3A57);

  /// Lime is too light on white, so marks on light backgrounds use a deep olive.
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

/// Titles and big numbers.
TextStyle display(double size, {FontWeight w = FontWeight.w800, Color? color, double height = 1.1}) => TextStyle(
      fontFamily: 'Bricolage',
      fontSize: size,
      fontWeight: w,
      height: height,
      letterSpacing: -0.02 * size,
      color: color,
    );

const tabular = [FontFeature.tabularFigures()];

TextStyle txt(double size, FontWeight w, Color c, [double h = 1.4]) =>
    TextStyle(fontFamily: 'Figtree', fontSize: size, fontWeight: w, color: c, height: h);

ThemeData buildTheme(bool dark) {
  final s = dark ? Sw.darkT : Sw.lightT;
  final scheme = ColorScheme(
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: dark ? lime : navy,
    onPrimary: dark ? navy : Colors.white,
    secondary: s.info,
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
  const pill = StadiumBorder();
  return ThemeData(
    useMaterial3: true,
    brightness: scheme.brightness,
    colorScheme: scheme,
    fontFamily: 'Figtree',
    scaffoldBackgroundColor: s.bg,
    canvasColor: s.bg,
    dividerColor: s.line,
    dividerTheme: DividerThemeData(color: s.line, space: 1, thickness: 1),
    splashFactory: InkSparkle.splashFactory,
    extensions: [s],
    textTheme: TextTheme(
      displaySmall: display(32, color: s.ink),
      headlineMedium: display(28, color: s.ink),
      headlineSmall: display(23, w: FontWeight.w700, color: s.ink),
      titleLarge: display(19, w: FontWeight.w700, color: s.ink, height: 1.2),
      titleMedium: txt(16, FontWeight.w700, s.ink, 1.3),
      titleSmall: txt(14.5, FontWeight.w600, s.ink, 1.3),
      bodyLarge: txt(16, FontWeight.w400, s.ink2, 1.55),
      bodyMedium: txt(15, FontWeight.w400, s.ink2, 1.5),
      bodySmall: txt(13, FontWeight.w500, s.muted, 1.4),
      labelLarge: txt(15.5, FontWeight.w700, s.ink, 1.2),
      labelMedium: txt(13.5, FontWeight.w600, s.ink2, 1.2),
      labelSmall: txt(12, FontWeight.w600, s.muted, 1.2),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
    }),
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
      height: 70,
      indicatorColor: dark ? lime : navy,
      labelTextStyle: WidgetStateProperty.resolveWith((st) => txt(
            12.5,
            st.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w600,
            st.contains(WidgetState.selected) ? s.ink : s.muted,
            1.2,
          )),
      iconTheme: WidgetStateProperty.resolveWith((st) => IconThemeData(
            size: 24,
            color: st.contains(WidgetState.selected) ? (dark ? navy : lime) : s.muted,
          )),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: dark ? navy : Colors.white,
      unselectedLabelColor: s.ink2,
      labelStyle: txt(14.5, FontWeight.w800, s.ink, 1.2),
      unselectedLabelStyle: txt(14.5, FontWeight.w600, s.ink2, 1.2),
      indicator: BoxDecoration(color: dark ? lime : navy, borderRadius: BorderRadius.circular(99)),
      indicatorSize: TabBarIndicatorSize.tab,
      dividerColor: Colors.transparent,
      tabAlignment: TabAlignment.start,
      labelPadding: const EdgeInsets.symmetric(horizontal: 16),
      splashBorderRadius: BorderRadius.circular(99),
      overlayColor: WidgetStatePropertyAll(s.ink.withValues(alpha: 0.05)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: lime,
        foregroundColor: navy,
        disabledBackgroundColor: s.line,
        disabledForegroundColor: s.muted,
        minimumSize: const Size(48, 54),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: txt(16, FontWeight.w800, navy, 1.2),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: s.ink,
        side: BorderSide(color: s.lineStrong),
        minimumSize: const Size(48, 54),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: txt(15.5, FontWeight.w700, s.ink, 1.2),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: s.accent,
        textStyle: txt(15, FontWeight.w800, s.accent, 1.2),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: s.surface,
      hintStyle: txt(15.5, FontWeight.w500, s.muted),
      labelStyle: txt(15.5, FontWeight.w600, s.muted),
      floatingLabelStyle: txt(14, FontWeight.w700, s.accent),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: s.line)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: s.line)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: s.accent, width: 1.8)),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: s.crimson)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: s.surface,
      selectedColor: dark ? lime : navy,
      side: BorderSide(color: s.line),
      shape: pill,
      labelStyle: txt(14, FontWeight.w700, s.ink2, 1.2),
      secondaryLabelStyle: txt(14, FontWeight.w800, dark ? navy : Colors.white, 1.2),
      checkmarkColor: dark ? navy : Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: s.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: s.lineStrong,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: s.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? const Color(0xFFEAF0FA) : navy,
      contentTextStyle: txt(15, FontWeight.w700, dark ? navy : Colors.white, 1.3),
      actionTextColor: dark ? navy : lime,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.selected) ? navy : s.muted),
      trackColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.selected) ? lime : s.surface2),
      trackOutlineColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.selected) ? lime : s.lineStrong),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.selected) ? (dark ? lime : navy) : null),
      checkColor: WidgetStatePropertyAll(dark ? navy : Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: s.accent),
    listTileTheme: ListTileThemeData(iconColor: s.ink2, textColor: s.ink),
  );
}
