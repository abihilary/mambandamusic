import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Brand tokens taken from the Mambanda logo: black, lime and white.
class C {
  static const bg = Color(0xFF0B0D0A);
  static const s1 = Color(0xFF141711);
  static const s2 = Color(0xFF1B1F18);
  static const s3 = Color(0xFF252A21);
  static const line = Color(0xFF30362B);
  static const lime = Color(0xFFB2F01E);
  static const limeInk = Color(0xFF0A1300);
  static const text = Color(0xFFF6F6F6);
  static const mute = Color(0xFFA6A6A6);
  static const dim = Color(0xFF707070);
  static const warn = Color(0xFFF5B83D);
  static const bad = Color(0xFFFF6B6B);
  // chart slots (validated dark-surface categorical set)
  static const blue = Color(0xFF338CED);
  static const orange = Color(0xFFE76624);
  static const aqua = Color(0xFF00A888);
  static const pink = Color(0xFFE24D8B);
}

TextStyle display(double size,
        {FontWeight w = FontWeight.w700, Color color = C.text}) =>
    GoogleFonts.poppins(
        fontSize: size,
        fontWeight: w,
        color: color,
        letterSpacing: -size * 0.018);

/// For buttons, chips and messages: they do not take the font from the page.
TextStyle _strong(FontWeight w, {double? size, Color? color}) => GoogleFonts.poppins(fontSize: size, fontWeight: w, color: color);

ThemeData buildTheme() {
  final base = ThemeData.dark(useMaterial3: true);
  final body = GoogleFonts.poppinsTextTheme(base.textTheme)
      .apply(bodyColor: C.text, displayColor: C.text);
  return base.copyWith(
    scaffoldBackgroundColor: C.bg,
    colorScheme: const ColorScheme.dark(
      primary: C.lime,
      onPrimary: C.limeInk,
      secondary: C.lime,
      surface: C.s1,
      onSurface: C.text,
      error: C.bad,
    ),
    textTheme: body,
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: _MambandaPageTransitionsBuilder(),
      TargetPlatform.iOS: _MambandaPageTransitionsBuilder(),
      TargetPlatform.linux: _MambandaPageTransitionsBuilder(),
      TargetPlatform.macOS: _MambandaPageTransitionsBuilder(),
      TargetPlatform.windows: _MambandaPageTransitionsBuilder(),
      TargetPlatform.fuchsia: _MambandaPageTransitionsBuilder(),
    }),
    appBarTheme: const AppBarTheme(
        backgroundColor: C.bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false),
    dividerColor: C.line,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: C.s2,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: C.line)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: C.line)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: C.lime, width: 1.5)),
      hintStyle: const TextStyle(color: C.dim),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: C.lime,
        foregroundColor: C.limeInk,
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        textStyle: _strong(FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: C.text,
        minimumSize: const Size(0, 48),
        side: const BorderSide(color: C.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        textStyle: _strong(FontWeight.w700),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: C.s1,
      indicatorColor: C.lime.withAlpha(36),
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => _strong(FontWeight.w700, size: 11,
          color: s.contains(WidgetState.selected) ? C.lime : C.mute)),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? C.lime : C.mute)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: C.s2,
      selectedColor: C.text,
      side: const BorderSide(color: C.line),
      // A chosen chip is light, so its words turn dark.
      labelStyle: _strong(FontWeight.w700, color: WidgetStateColor.resolveWith((on) => on.contains(WidgetState.selected) ? C.bg : C.text)),
      shape: const StadiumBorder(),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: C.s1,
      showDragHandle: true,
      dragHandleColor: C.line,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    ),
    snackBarTheme: SnackBarThemeData(
        backgroundColor: C.text,
        contentTextStyle: _strong(FontWeight.w700, size: 14, color: Colors.black),
        behavior: SnackBarBehavior.floating,
        shape: const StadiumBorder()),
    sliderTheme: const SliderThemeData(
        trackHeight: 3,
        activeTrackColor: C.lime,
        thumbColor: C.lime,
        inactiveTrackColor: C.line),
  );
}

class _MambandaPageTransitionsBuilder extends PageTransitionsBuilder {
  const _MambandaPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curve = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic);
    final slide = Tween<Offset>(begin: const Offset(.035, 0), end: Offset.zero)
        .animate(curve);
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(position: slide, child: child),
    );
  }
}
