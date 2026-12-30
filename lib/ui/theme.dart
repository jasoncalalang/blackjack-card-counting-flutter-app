import 'package:ace_count/state/app_scope.dart';
import 'package:material_ui/material_ui.dart';

ThemeData aceTheme(Brightness brightness) {
  final c = brightness == Brightness.light ? _lightScheme : _darkScheme;
  // Resolve through ThemeData so component styles inherit the platform font family.
  final t = ThemeData(colorScheme: c, textTheme: _text()).textTheme;
  const round12 = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(12)),
  );
  const pad = EdgeInsets.symmetric(horizontal: 20, vertical: 12);
  return ThemeData(
    colorScheme: c,
    textTheme: t,
    scaffoldBackgroundColor: c.surface,
    splashFactory: InkRipple.splashFactory,
    extensions: [
      brightness == Brightness.light ? AceColors.light : AceColors.dark,
    ],
    appBarTheme: AppBarThemeData(
      backgroundColor: c.surface,
      foregroundColor: c.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: t.titleLarge!.copyWith(color: c.onSurface),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: c.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        side: BorderSide(color: c.outlineVariant),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        padding: pad,
        shape: round12,
        textStyle: t.labelLarge,
      ).copyWith(side: _focusRing(c.onSurface)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style:
          OutlinedButton.styleFrom(
            minimumSize: const Size(64, 52),
            padding: pad,
            shape: round12,
            textStyle: t.labelLarge,
          ).copyWith(
            side: _focusRing(c.primary, rest: BorderSide(color: c.outline)),
          ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: round12,
        textStyle: t.labelLarge,
      ).copyWith(side: _focusRing(c.primary)),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size(48, 48))
          .copyWith(side: _focusRing(c.primary)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.surfaceContainer,
      indicatorColor: c.primaryContainer,
      elevation: 0,
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: c.surfaceContainer,
      indicatorColor: c.primaryContainer,
      elevation: 0,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surfaceContainerLow,
      modalBackgroundColor: c.surfaceContainerLow,
      elevation: 0,
      modalElevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surfaceContainerLow,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        side: BorderSide(color: c.outlineVariant),
      ),
      titleTextStyle: t.titleLarge!.copyWith(color: c.onSurface),
      contentTextStyle: t.bodyMedium!.copyWith(color: c.onSurface),
    ),
    dividerTheme: DividerThemeData(
      color: c.outlineVariant,
      thickness: 1,
      space: 1,
    ),
  );
}

/// Keyboard focus is a 2px ring; otherwise [rest], or no border.
WidgetStateProperty<BorderSide?> _focusRing(Color colour, {BorderSide? rest}) =>
    WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.focused)
          ? BorderSide(color: colour, width: 2)
          : rest,
    );

const _lightScheme = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF58396F),
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFFE9DBF3),
  onPrimaryContainer: Color(0xFF3B1F51),
  secondary: Color(0xFF4F5870),
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Color(0xFFDDE2F0),
  onSecondaryContainer: Color(0xFF2B344A),
  tertiary: Color(0xFF1C5C9C),
  onTertiary: Color(0xFFFFFFFF),
  tertiaryContainer: Color(0xFFD8E7F7),
  onTertiaryContainer: Color(0xFF0F3F70),
  error: Color(0xFFA02443),
  onError: Color(0xFFFFFFFF),
  errorContainer: Color(0xFFFADBE2),
  onErrorContainer: Color(0xFF6B0F29),
  surface: Color(0xFFF6F5F8),
  onSurface: Color(0xFF1E1A26),
  onSurfaceVariant: Color(0xFF554E61),
  surfaceContainerLowest: Color(0xFFFFFFFF),
  surfaceContainerLow: Color(0xFFF0EEF3),
  surfaceContainer: Color(0xFFEAE7EF),
  surfaceContainerHigh: Color(0xFFE3DFEA),
  surfaceContainerHighest: Color(0xFFDBD6E3),
  outline: Color(0xFF7A7287),
  outlineVariant: Color(0xFFCBC5D4),
  inverseSurface: Color(0xFF322D3B),
  onInverseSurface: Color(0xFFF4F0F8),
  inversePrimary: Color(0xFFD3B4EA),
  surfaceTint: Color(0x00000000),
);

const _darkScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFD3B4EA),
  onPrimary: Color(0xFF3A1F50),
  primaryContainer: Color(0xFF51356A),
  onPrimaryContainer: Color(0xFFF0DDFC),
  secondary: Color(0xFFBEC6DD),
  onSecondary: Color(0xFF283044),
  secondaryContainer: Color(0xFF3E475D),
  onSecondaryContainer: Color(0xFFDDE3F5),
  tertiary: Color(0xFF9CC7F2),
  onTertiary: Color(0xFF0B2F52),
  tertiaryContainer: Color(0xFF1B4166),
  onTertiaryContainer: Color(0xFFD3E6FA),
  error: Color(0xFFFFB1BF),
  onError: Color(0xFF5F0A24),
  errorContainer: Color(0xFF7A1C37),
  onErrorContainer: Color(0xFFFFD9DF),
  surface: Color(0xFF15121B),
  onSurface: Color(0xFFECE7F2),
  onSurfaceVariant: Color(0xFFC6BDD2),
  surfaceContainerLowest: Color(0xFF0F0D14),
  surfaceContainerLow: Color(0xFF1C1824),
  surfaceContainer: Color(0xFF221E2B),
  surfaceContainerHigh: Color(0xFF2C2737),
  surfaceContainerHighest: Color(0xFF373143),
  outline: Color(0xFF8F859E),
  outlineVariant: Color(0xFF473F54),
  inverseSurface: Color(0xFFECE7F2),
  onInverseSurface: Color(0xFF322D3B),
  inversePrimary: Color(0xFF58396F),
  surfaceTint: Color(0x00000000),
);

const _tnum = [FontFeature.tabularFigures()];

TextTheme _text() {
  TextStyle s(double size, double line, FontWeight w, [double ls = 0]) =>
      TextStyle(
        fontSize: size,
        height: line / size,
        fontWeight: w,
        letterSpacing: ls,
      );
  return TextTheme(
    displayLarge: s(
      64,
      68,
      FontWeight.w300,
      -1.5,
    ).copyWith(fontFeatures: _tnum),
    displayMedium: s(
      44,
      48,
      FontWeight.w400,
      -0.8,
    ).copyWith(fontFeatures: _tnum),
    displaySmall: s(
      34,
      40,
      FontWeight.w500,
      -0.4,
    ).copyWith(fontFeatures: _tnum),
    headlineLarge: s(28, 34, FontWeight.w600, -0.3),
    headlineMedium: s(24, 30, FontWeight.w600, -0.2),
    headlineSmall: s(20, 26, FontWeight.w600, -0.1),
    titleLarge: s(20, 26, FontWeight.w600, -0.1),
    titleMedium: s(17, 24, FontWeight.w600),
    titleSmall: s(15, 20, FontWeight.w600),
    bodyLarge: s(17, 26, FontWeight.w400),
    bodyMedium: s(15, 22, FontWeight.w400),
    bodySmall: s(13, 18, FontWeight.w400),
    labelLarge: s(16, 20, FontWeight.w600),
    labelMedium: s(13, 18, FontWeight.w600),
    labelSmall: s(12, 16, FontWeight.w600),
  );
}

@immutable
class AceColors extends ThemeExtension<AceColors> {
  const AceColors({
    required this.plus,
    required this.plusContainer,
    required this.onPlusContainer,
    required this.zero,
    required this.zeroContainer,
    required this.onZeroContainer,
    required this.minus,
    required this.minusContainer,
    required this.onMinusContainer,
    required this.right,
    required this.rightContainer,
    required this.onRightContainer,
    required this.wrong,
    required this.wrongContainer,
    required this.onWrongContainer,
    required this.table,
    required this.tableRaised,
    required this.onTable,
    required this.onTableMuted,
    required this.tableLine,
    required this.cardFace,
    required this.cardEdge,
    required this.cardInk,
    required this.cardRose,
    required this.cardBlue,
    required this.cardTeal,
    required this.cardBack,
    required this.cardBackLine,
  });
  final Color plus,
      plusContainer,
      onPlusContainer,
      zero,
      zeroContainer,
      onZeroContainer,
      minus,
      minusContainer,
      onMinusContainer;
  final Color right,
      rightContainer,
      onRightContainer,
      wrong,
      wrongContainer,
      onWrongContainer;
  final Color table, tableRaised, onTable, onTableMuted, tableLine;
  final Color cardFace,
      cardEdge,
      cardInk,
      cardRose,
      cardBlue,
      cardTeal,
      cardBack,
      cardBackLine;
  static AceColors of(BuildContext context) =>
      Theme.of(context).extension<AceColors>()!;

  static const light = AceColors(
    plus: Color(0xFF1C5C9C),
    plusContainer: Color(0xFFD8E7F7),
    onPlusContainer: Color(0xFF0F3F70),
    zero: Color(0xFF5A5566),
    zeroContainer: Color(0xFFE5E2EA),
    onZeroContainer: Color(0xFF3D3848),
    minus: Color(0xFF8A4B00),
    minusContainer: Color(0xFFFBE3C6),
    onMinusContainer: Color(0xFF5C3100),
    right: Color(0xFF00655B),
    rightContainer: Color(0xFFCDEBE6),
    onRightContainer: Color(0xFF00443D),
    wrong: Color(0xFFA02443),
    wrongContainer: Color(0xFFFADBE2),
    onWrongContainer: Color(0xFF6B0F29),
    table: Color(0xFF3A3148),
    tableRaised: Color(0xFF4A3F5B),
    onTable: Color(0xFFF4F0F8),
    onTableMuted: Color(0xFFCFC6DA),
    tableLine: Color(0xFF9A8EAC),
    cardFace: Color(0xFFFFFFFF),
    cardEdge: Color(0xFF7A7287),
    cardInk: Color(0xFF1E1A26),
    cardRose: Color(0xFFAE1F3D),
    cardBlue: Color(0xFF1C5C9C),
    cardTeal: Color(0xFF00655B),
    cardBack: Color(0xFF58396F),
    cardBackLine: Color(0xFFE9DBF3),
  );

  static const dark = AceColors(
    plus: Color(0xFF9CC7F2),
    plusContainer: Color(0xFF1B4166),
    onPlusContainer: Color(0xFFD3E6FA),
    zero: Color(0xFFC3BCCD),
    zeroContainer: Color(0xFF3B3547),
    onZeroContainer: Color(0xFFE4DEEC),
    minus: Color(0xFFF2BD7C),
    minusContainer: Color(0xFF5E3A0C),
    onMinusContainer: Color(0xFFFFE2BF),
    right: Color(0xFF7FD3C6),
    rightContainer: Color(0xFF0D4B44),
    onRightContainer: Color(0xFFC6F0E9),
    wrong: Color(0xFFFFB1BF),
    wrongContainer: Color(0xFF7A1C37),
    onWrongContainer: Color(0xFFFFD9DF),
    table: Color(0xFF241E2E),
    tableRaised: Color(0xFF322A3F),
    onTable: Color(0xFFF1ECF6),
    onTableMuted: Color(0xFFC6BDD2),
    tableLine: Color(0xFF85799A),
    cardFace: Color(0xFFECE8F1),
    cardEdge: Color(0xFF8F859E),
    cardInk: Color(0xFF1E1A26),
    cardRose: Color(0xFFA01B37),
    cardBlue: Color(0xFF17528C),
    cardTeal: Color(0xFF005A51),
    cardBack: Color(0xFF6A4A82),
    cardBackLine: Color(0xFFE9DBF3),
  );

  /// (fill, text) for a signed value: plus, zero or minus container pair.
  (Color, Color) forValue(int value) => switch (value) {
    > 0 => (plusContainer, onPlusContainer),
    < 0 => (minusContainer, onMinusContainer),
    _ => (zeroContainer, onZeroContainer),
  };
  @override
  AceColors copyWith() => this;
  @override
  AceColors lerp(AceColors? other, double t) =>
      t < 0.5 || other == null ? this : other;
}

/// (fill, text) for a chart code, from the UX section 2 table.
(Color, Color) chartColors(BuildContext context, String code) {
  final light = Theme.of(context).brightness == Brightness.light;
  return switch (code) {
    'S' =>
      light
          ? (const Color(0xFFD8E7F7), const Color(0xFF0F3F70))
          : (const Color(0xFF1B4166), const Color(0xFFD3E6FA)),
    'D' || 'Ds' =>
      light
          ? (const Color(0xFFFBE3C6), const Color(0xFF5C3100))
          : (const Color(0xFF5E3A0C), const Color(0xFFFFE2BF)),
    'P' =>
      light
          ? (const Color(0xFFE9DBF3), const Color(0xFF3B1F51))
          : (const Color(0xFF51356A), const Color(0xFFF0DDFC)),
    'Rh' || 'Rs' || 'Rp' =>
      light
          ? (const Color(0xFF5A5566), const Color(0xFFFFFFFF))
          : (const Color(0xFFC3BCCD), const Color(0xFF1E1A26)),
    _ =>
      light
          ? (const Color(0xFFFFFFFF), const Color(0xFF1E1A26))
          : (const Color(0xFF1C1824), const Color(0xFFECE7F2)),
  };
}

/// Filled and outlined styles for buttons on the table surface.
ButtonStyle tableFilledStyle(BuildContext context) {
  final c = AceColors.of(context);
  return FilledButton.styleFrom(
    backgroundColor: const Color(0xFFE9DBF3),
    foregroundColor: const Color(0xFF3B1F51),
    disabledBackgroundColor: c.tableRaised,
    disabledForegroundColor: c.onTableMuted.withValues(alpha: 0.7),
  ).copyWith(side: _focusRing(c.onTable));
}

ButtonStyle tableOutlinedStyle(BuildContext context) {
  final c = AceColors.of(context);
  return OutlinedButton.styleFrom(
    foregroundColor: c.onTable,
    disabledForegroundColor: c.onTableMuted.withValues(alpha: 0.7),
  ).copyWith(
    side: _focusRing(c.onTable, rest: BorderSide(color: c.tableLine)),
  );
}

abstract final class Space {
  static const double xs = 4, s = 8, m = 12, l = 16, xl = 24, xxl = 32;
  static const double listMax = 720, proseMax = 600;
  static double gutter(double width) =>
      width < 360 ? 12 : (width < 600 ? 16 : 24);
}

/// Duration.zero when motion is reduced by the system or the setting.
Duration motionOf(BuildContext context, Duration normal) {
  final still =
      MediaQuery.disableAnimationsOf(context) ||
      MediaQuery.reduceMotionOf(context) ||
      (SettingsScope.maybeOf(context)?.reduceMotion ?? false);
  return still ? Duration.zero : normal;
}

abstract final class Motion {
  static const bead = Duration(milliseconds: 220),
      deal = Duration(milliseconds: 180),
      stagger = Duration(milliseconds: 120),
      flip = Duration(milliseconds: 200),
      feedback = Duration(milliseconds: 160),
      step = Duration(milliseconds: 200),
      press = Duration(milliseconds: 80),
      choose = Duration(milliseconds: 280),
      shake = Duration(milliseconds: 320),
      advance = Duration(milliseconds: 500);
}

/// True from about 1.4x text: rows of buttons and values should stack.
bool largeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(16) > 22;
