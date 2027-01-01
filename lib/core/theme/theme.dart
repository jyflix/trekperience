import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../motion/motion.dart';
import 'palette.dart';
import 'space.dart';
import 'type.dart';

/// Turns a [Palette] into the theme Material widgets read.
///
/// Most of the app is drawn by the kit in `core/ui`. This makes the few stock
/// widgets that remain (text fields, switches, sliders, pickers) belong to it.
abstract final class TrailTheme {
  static final ThemeData day = _build(Palette.day);
  static final ThemeData dark = _build(Palette.dark);

  /// Status and navigation bar icons that stay legible over [c].
  static SystemUiOverlayStyle bars(Palette c) =>
      (c.night ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarContrastEnforced: false,
      );

  /// For screens whose top is a diorama or otherwise dark.
  static const SystemUiOverlayStyle overScene = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarBrightness: Brightness.dark,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarContrastEnforced: false,
  );

  /// For screens whose top is a bright sky, whatever the theme.
  static final SystemUiOverlayStyle overPale = overScene.copyWith(
    statusBarBrightness: Brightness.light,
    statusBarIconBrightness: Brightness.dark,
  );

  static ThemeData _build(Palette c) {
    final brightness = c.night ? Brightness.dark : Brightness.light;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: c.ink,
      onPrimary: c.surface,
      primaryContainer: c.sunWash,
      onPrimaryContainer: c.ink,
      secondary: c.sunInk,
      onSecondary: c.surface,
      secondaryContainer: c.sunken,
      onSecondaryContainer: c.ink,
      tertiary: c.info,
      onTertiary: c.surface,
      error: c.danger,
      onError: c.night ? c.ground : Colors.white,
      surface: c.surface,
      onSurface: c.ink,
      onSurfaceVariant: c.inkSoft,
      outline: c.inkFaint,
      outlineVariant: c.line,
      surfaceContainerLowest: c.ground,
      surfaceContainerLow: c.surface,
      surfaceContainer: c.surface,
      surfaceContainerHigh: c.surface,
      surfaceContainerHighest: c.sunken,
      inverseSurface: c.night ? const Color(0xFFE9EFF2) : const Color(0xFF15252F),
      onInverseSurface: c.night ? const Color(0xFF0E1D26) : Colors.white,
      inversePrimary: c.sun,
      shadow: const Color(0xFF0B1C27),
      scrim: const Color(0xFF071219),
      surfaceTint: Colors.transparent,
    );

    OutlineInputBorder field(Color color, double width) => OutlineInputBorder(
      borderRadius: Corners.controlAll,
      borderSide: BorderSide(color: color, width: width),
    );

    Color pick(Set<WidgetState> s, Color on, Color off) =>
        s.contains(WidgetState.selected) ? on : off;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: c.ground,
      canvasColor: c.ground,
      fontFamily: Type.family,
      textTheme: Type.textTheme(c.ink, c.inkSoft),
      extensions: [c],
      // The kit answers a press by sinking, so ink ripples would be a second,
      // conflicting answer.
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      hoverColor: c.ink.withValues(alpha: .04),
      focusColor: c.sun.withValues(alpha: .24),
      dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
      iconTheme: IconThemeData(color: c.ink, size: 24),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: c.sunInk,
        selectionColor: c.sun.withValues(alpha: .38),
        selectionHandleColor: c.sunInk,
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: c.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        hintStyle: Type.body.copyWith(color: c.inkFaint),
        helperStyle: Type.small.copyWith(color: c.inkSoft),
        errorStyle: Type.small.copyWith(color: c.danger),
        counterStyle: Type.caption.copyWith(color: c.inkSoft),
        prefixStyle: Type.body.copyWith(color: c.inkSoft),
        prefixIconColor: c.inkSoft,
        suffixIconColor: c.inkSoft,
        border: field(c.line, 1),
        enabledBorder: field(c.line, 1),
        disabledBorder: field(c.line, 1),
        focusedBorder: field(c.ink, 2),
        errorBorder: field(c.danger, 1.4),
        focusedErrorBorder: field(c.danger, 2),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        modalBackgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: const Color(0x990A1820),
        dragHandleColor: c.line,
        dragHandleSize: const Size(44, 5),
        elevation: 0,
        modalElevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: Corners.sheetTop),
        constraints: const BoxConstraints(maxWidth: 640),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleTextStyle: Type.title.copyWith(color: c.ink),
        contentTextStyle: Type.body.copyWith(color: c.inkSoft),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(Corners.sheet)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: Type.label.copyWith(color: scheme.onInverseSurface, height: 1.3),
        actionTextColor: c.night ? const Color(0xFF7A5200) : const Color(0xFFFFD166),
        insetPadding: const EdgeInsets.fromLTRB(Space.gutter, 0, Space.gutter, 14),
        shape: const RoundedRectangleBorder(borderRadius: Corners.controlAll),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: scheme.inverseSurface, borderRadius: Corners.tagAll),
        textStyle: Type.caption.copyWith(color: scheme.onInverseSurface),
        waitDuration: const Duration(milliseconds: 500),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => pick(s, c.onSun, c.night ? c.inkSoft : c.surface),
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => pick(s, c.sun, c.night ? c.sunken : const Color(0xFFB4C1C9)),
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) => pick(s, c.ink, Colors.transparent)),
        checkColor: WidgetStatePropertyAll(c.sun),
        side: BorderSide(color: c.inkFaint, width: 1.8),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(6))),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) => pick(s, c.ink, c.inkFaint)),
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 5,
        activeTrackColor: c.ink,
        inactiveTrackColor: c.sunken,
        thumbColor: c.sun,
        overlayColor: c.sun.withValues(alpha: .2),
        valueIndicatorColor: scheme.inverseSurface,
        valueIndicatorTextStyle: Type.caption.copyWith(color: scheme.onInverseSurface),
        thumbShape: const RoundSliderThumbShape(
          enabledThumbRadius: 13,
          elevation: 0,
          pressedElevation: 0,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: c.sun,
        linearTrackColor: c.sunken,
        circularTrackColor: Colors.transparent,
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.ink,
          textStyle: Type.label,
          minimumSize: const Size(48, 48),
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: c.surface,
        headerForegroundColor: c.ink,
        headerHeadlineStyle: Type.display,
        dayStyle: Type.label,
        weekdayStyle: Type.caption.copyWith(color: c.inkSoft),
        todayForegroundColor: WidgetStateProperty.resolveWith((s) => pick(s, c.onSun, c.sunInk)),
        todayBorder: BorderSide(color: c.sunInk),
        dayForegroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled)
              ? c.inkFaint.withValues(alpha: .5)
              : pick(s, c.onSun, c.ink),
        ),
        dayBackgroundColor: WidgetStateProperty.resolveWith(
          (s) => pick(s, c.sun, Colors.transparent),
        ),
        todayBackgroundColor: WidgetStateProperty.resolveWith(
          (s) => pick(s, c.sun, Colors.transparent),
        ),
      ),
    );
  }

  /// How long a switch between day and dark takes.
  static const Duration repaint = Motion.settle;
}
