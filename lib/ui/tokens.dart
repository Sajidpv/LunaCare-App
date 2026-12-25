/// Every colour, size and type role of the web app's globals.css. 1rem = 16.
library;

import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/section.dart';

/// `--space-n`, `--gutter`, `--content`, `--tap`.
abstract final class Space {
  static const double s1 = 4;
  static const double s2 = 8;
  static const double s3 = 12;
  static const double s4 = 16;
  static const double s6 = 24;
  static const double s8 = 32;
  static const double s12 = 48;
  static const double gutter = 20;

  /// Widest a column of text gets.
  static const double content = 560;
  static const double tap = 48;

  /// `@media (min-width: 900px)`: navigation on the left, two columns.
  static const double wide = 900;
  static const double wideContent = 1040;
  static const double rail = 112;
}

/// `--radius-*`.
abstract final class Radii {
  static const cell = Radius.circular(12);
  static const control = Radius.circular(16);
  static const panel = Radius.circular(20);
  static const sheet = Radius.circular(24);
  static const pill = Radius.circular(999);
}

/// A CSS `box-shadow`: its blur is twice the Gaussian sigma, Flutter's is not.
BoxShadow cssShadow(double dy, double blur, double spread, Color color) =>
    BoxShadow(offset: Offset(0, dy), blurRadius: ((blur / 2 - 0.5) / 0.57735).clamp(0, 999), spreadRadius: spread, color: color);

/// The colour tokens. Read with `context.colors`.
@immutable
class LcColors extends ThemeExtension<LcColors> {
  const LcColors({
    required this.dark,
    required this.bg,
    required this.surface,
    required this.sunk,
    required this.ink,
    required this.muted,
    required this.line,
    required this.control,
    required this.primary,
    required this.onPrimary,
    required this.period,
    required this.onPeriod,
    required this.periodSoft,
    required this.fertile,
    required this.fertileInk,
    required this.warn,
    required this.warnInk,
    required this.petal,
    required this.shadow,
  });

  static const light = LcColors(
    dark: false,
    bg: Color(0xFFFFF0F5),
    surface: Color(0xFFFFFFFF),
    sunk: Color(0xFFFCE0EA),
    ink: Color(0xFF3D1630),
    muted: Color(0xFF7A4A66),
    line: Color(0xFFF2C4D6),
    control: Color(0xFFA86A86),
    primary: Color(0xFFB0246B),
    onPrimary: Color(0xFFFFFFFF),
    period: Color(0xFFA5102A),
    onPeriod: Color(0xFFFFFFFF),
    periodSoft: Color(0xFFF9D0D6),
    fertile: Color(0xFFCDEFE0),
    fertileInk: Color(0xFF155C46),
    warn: Color(0xFFFFE3A3),
    warnInk: Color(0xFF5A3D00),
    petal: Color(0xFFFFC4DC),
    shadow: Color.fromRGBO(176, 36, 107, 0.55),
  );

  static const night = LcColors(
    dark: true,
    bg: Color(0xFF241019),
    surface: Color(0xFF33182A),
    sunk: Color(0xFF1A0A12),
    ink: Color(0xFFFBE7F0),
    muted: Color(0xFFD3A9BF),
    line: Color(0xFF552B44),
    control: Color(0xFFA8748F),
    primary: Color(0xFFFF9CC6),
    onPrimary: Color(0xFF3D0722),
    period: Color(0xFFFF6B6B),
    onPeriod: Color(0xFF3A0008),
    periodSoft: Color(0xFF5A2028),
    fertile: Color(0xFF1F4A3B),
    fertileInk: Color(0xFFBDEBD8),
    warn: Color(0xFF4F3B0C),
    warnInk: Color(0xFFFFDF94),
    petal: Color(0xFF7A2B55),
    shadow: Color.fromRGBO(0, 0, 0, 0.7),
  );

  /// The set in force: theme, then section scope, then discreet mode.
  factory LcColors.resolve({required bool dark, SectionScope? section, bool discreet = false}) {
    var c = dark ? night : light;
    c = switch ((section, dark)) {
      (SectionScope.pcos, false) => c._scope(0xFFF5F0FF, 0xFFFFFFFF, 0xFFE9DFFC, 0xFFD6C6F3, 0xFF6A3FB5, 0xFFFFFFFF),
      (SectionScope.pregnancy, false) => c._scope(0xFFFFF3EA, 0xFFFFFFFF, 0xFFFCE4D3, 0xFFF0CDB4, 0xFFA8481C, 0xFFFFFFFF),
      (SectionScope.first, false) => c._scope(0xFFEDF9F8, 0xFFFFFFFF, 0xFFD6F0EE, 0xFFB8DEDC, 0xFF0F6F70, 0xFFFFFFFF),
      (SectionScope.pcos, true) => c._scope(0xFF1C1230, 0xFF2A1D45, 0xFF130B23, 0xFF46346B, 0xFFC8AEFF, 0xFF2A0F5C),
      (SectionScope.pregnancy, true) => c._scope(0xFF281408, 0xFF391F10, 0xFF1C0D04, 0xFF5E3822, 0xFFFFB48A, 0xFF461A02),
      (SectionScope.first, true) => c._scope(0xFF0B2122, 0xFF143233, 0xFF061718, 0xFF27504F, 0xFF86DCDA, 0xFF063334),
      (null, _) => c,
    };
    return discreet ? c._with(period: c.primary, onPeriod: c.onPrimary, periodSoft: c.sunk) : c;
  }

  final bool dark;
  final Color bg;
  final Color surface;
  final Color sunk;
  final Color ink;
  final Color muted;
  final Color line;
  final Color control;
  final Color primary;
  final Color onPrimary;
  final Color period;
  final Color onPeriod;
  final Color periodSoft;
  final Color fertile;
  final Color fertileInk;
  final Color warn;
  final Color warnInk;
  final Color petal;
  final Color shadow;

  /// `--shadow`
  List<BoxShadow> get panelShadow => [cssShadow(8, 20, -14, shadow)];

  // Daily chance colours (.day-low and so on): the same in every section.
  Color get chanceLow => const Color.fromRGBO(245, 190, 0, 0.3);
  Color get chanceMedium => dark ? const Color.fromRGBO(70, 230, 140, 0.2) : const Color.fromRGBO(22, 150, 80, 0.2);
  Color get chanceHigh => dark ? const Color.fromRGBO(70, 230, 140, 0.5) : const Color.fromRGBO(22, 150, 80, 0.5);
  Color get onChanceHigh => dark ? const Color(0xFFFFFFFF) : ink;
  Color get ovulation => dark ? const Color(0xFF5FD394) : const Color(0xFF14703F);
  Color get onOvulation => dark ? const Color(0xFF062B17) : const Color(0xFFFFFFFF);

  LcColors _scope(int bg, int surface, int sunk, int line, int primary, int onPrimary) =>
      _with(bg: Color(bg), surface: Color(surface), sunk: Color(sunk), line: Color(line), primary: Color(primary), onPrimary: Color(onPrimary));

  LcColors _with({Color? bg, Color? surface, Color? sunk, Color? line, Color? primary, Color? onPrimary, Color? period, Color? onPeriod, Color? periodSoft}) =>
      LcColors(
        dark: dark,
        bg: bg ?? this.bg,
        surface: surface ?? this.surface,
        sunk: sunk ?? this.sunk,
        ink: ink,
        muted: muted,
        line: line ?? this.line,
        control: control,
        primary: primary ?? this.primary,
        onPrimary: onPrimary ?? this.onPrimary,
        period: period ?? this.period,
        onPeriod: onPeriod ?? this.onPeriod,
        periodSoft: periodSoft ?? this.periodSoft,
        fertile: fertile,
        fertileInk: fertileInk,
        warn: warn,
        warnInk: warnInk,
        petal: petal,
        shadow: shadow,
      );

  @override
  LcColors copyWith() => this;

  /// Lets a change of section or theme fade.
  @override
  LcColors lerp(LcColors? other, double t) {
    if (other == null) return this;
    Color f(Color a, Color b) => Color.lerp(a, b, t)!;
    return LcColors(
      dark: t < 0.5 ? dark : other.dark,
      bg: f(bg, other.bg),
      surface: f(surface, other.surface),
      sunk: f(sunk, other.sunk),
      ink: f(ink, other.ink),
      muted: f(muted, other.muted),
      line: f(line, other.line),
      control: f(control, other.control),
      primary: f(primary, other.primary),
      onPrimary: f(onPrimary, other.onPrimary),
      period: f(period, other.period),
      onPeriod: f(onPeriod, other.onPeriod),
      periodSoft: f(periodSoft, other.periodSoft),
      fertile: f(fertile, other.fertile),
      fertileInk: f(fertileInk, other.fertileInk),
      warn: f(warn, other.warn),
      warnInk: f(warnInk, other.warnInk),
      petal: f(petal, other.petal),
      shadow: f(shadow, other.shadow),
    );
  }
}

/// Font families as pubspec.yaml and lib/core/fonts.dart name them.
///
/// The full faces hold Latin and Malayalam in one file and are used as soon as they are there:
/// words of both scripts in one line are only spaced rightly when one file has both. Until
/// then the small Latin files, whose letters are the same, draw the English app.
abstract final class Fonts {
  static String body({required bool full}) => full ? 'AnekFull' : 'AnekLatin';
  static String head({required bool full}) => full ? 'BalooFull' : 'BalooLatin';
  static const bodyFallback = ['AnekLatin', 'BalooLatin'];
  static const headFallback = ['BalooLatin', 'AnekLatin'];
}

/// The type roles. Read with `context.type`; colour comes from the surrounding text.
@immutable
class LcType extends ThemeExtension<LcType> {
  const LcType({required this.ml, this.full = false});
  final bool ml;

  /// The full faces have been loaded.
  final bool full;

  static const _even = TextLeadingDistribution.even;

  /// Told the words are Malayalam, the fonts pull conjuncts apart into letter and
  /// chandrakkala. The web app tags its page `ml-x-hbotdflt` for the same reason; here the
  /// shaping is told a language the fonts have no rules of their own for.
  Locale? get _shaping => ml ? const Locale('en') : null;

  TextStyle _head(double size, double height, int weight) => TextStyle(
    fontFamily: Fonts.head(full: full),
    fontFamilyFallback: Fonts.headFallback,
    fontSize: size,
    height: height,
    fontWeight: FontWeight(weight),
    letterSpacing: 0,
    leadingDistribution: _even,
    locale: _shaping,
  );

  /// `body`
  TextStyle get body => TextStyle(
    fontFamily: Fonts.body(full: full),
    fontFamilyFallback: Fonts.bodyFallback,
    fontSize: 16,
    height: ml ? 1.6875 : 1.5625,
    fontWeight: FontWeight.w400,
    // Said, not left out: Material would put its own spacing in.
    letterSpacing: 0,
    leadingDistribution: _even,
    decoration: TextDecoration.none,
    locale: _shaping,
  );
  TextStyle get statement => ml ? _head(27, 1.4074, 700) : _head(32, 1.25, 700);

  /// `.hero .statement`
  TextStyle get heroStatement => ml ? _head(22, 1.45, 700) : _head(26, 1.3, 700);
  TextStyle get title => ml ? _head(21, 1.4286, 700) : _head(24, 1.3333, 700);

  /// `.topTitle`
  TextStyle get topTitle => ml ? _head(19, 1.4286, 700) : title;
  TextStyle get heading => _head(19, 1.4444, 600);

  /// `.tiles dd`, `.ringMiddle strong` and other large figures in the heading face.
  TextStyle headFigure(double size) => _head(size, 1.2, 700);
  TextStyle get small => const TextStyle(fontSize: 14, height: 1.5, fontWeight: FontWeight(450));

  /// `.sub`, `.hint`: smaller, but keeps the line height around it.
  TextStyle get sub => const TextStyle(fontSize: 14);
  TextStyle get strong => const TextStyle(fontWeight: FontWeight.w700);
  TextStyle get label => const TextStyle(fontWeight: FontWeight.w600);

  /// `.figure`: narrow, tabular numbers.
  TextStyle get figure => const TextStyle(
    fontSize: 17,
    height: 1.2941,
    fontWeight: FontWeight(550),
    fontVariations: [FontVariation.width(85)],
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// `.when`: the same face at the size of the text around it.
  TextStyle get when => const TextStyle(fontWeight: FontWeight(550), fontVariations: [FontVariation.width(85)], fontFeatures: [FontFeature.tabularFigures()]);

  @override
  LcType copyWith() => this;
  @override
  LcType lerp(LcType? other, double t) => t < 0.5 ? this : other ?? this;
}

extension LcTheme on BuildContext {
  LcColors get colors => Theme.of(this).extension<LcColors>()!;
  LcType get type => Theme.of(this).extension<LcType>()!;
  bool get isWide => MediaQuery.sizeOf(this).width >= Space.wide;
}

/// Material's own widgets (text fields, menus, the date picker), dressed in the tokens.
ThemeData lcTheme(LcColors c, Lang lang, {bool fullFonts = false}) {
  final type = LcType(ml: lang == Lang.ml, full: fullFonts);
  final body = type.body.copyWith(color: c.ink);
  OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
    borderRadius: const BorderRadius.all(Radii.control),
    borderSide: BorderSide(color: color, width: width),
  );
  return ThemeData(
    useMaterial3: true,
    visualDensity: VisualDensity.standard,
    brightness: c.dark ? Brightness.dark : Brightness.light,
    colorScheme: ColorScheme(
      brightness: c.dark ? Brightness.dark : Brightness.light,
      primary: c.primary,
      onPrimary: c.onPrimary,
      secondary: c.primary,
      onSecondary: c.onPrimary,
      error: c.period,
      onError: c.onPeriod,
      surface: c.surface,
      onSurface: c.ink,
      onSurfaceVariant: c.muted,
      outline: c.control,
      outlineVariant: c.line,
      surfaceContainerHigh: c.surface,
      surfaceContainerHighest: c.sunk,
      surfaceTint: Colors.transparent,
    ),
    scaffoldBackgroundColor: c.bg,
    canvasColor: c.surface,
    fontFamily: Fonts.body(full: fullFonts),
    fontFamilyFallback: Fonts.bodyFallback,
    // `Material` hands bodyMedium to the text inside it, so the body role has to be there.
    textTheme: _textTheme(type.body.copyWith(color: c.ink), type.heading.copyWith(color: c.ink)),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    textSelectionTheme: TextSelectionThemeData(cursorColor: c.primary, selectionColor: c.primary.withValues(alpha: 0.3), selectionHandleColor: c.primary),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: c.sunk,
      isDense: true,
      constraints: const BoxConstraints(minHeight: Space.tap),
      contentPadding: const EdgeInsets.symmetric(horizontal: Space.s3, vertical: 10.5),
      hoverColor: Colors.transparent,
      hintStyle: body.copyWith(color: c.muted),
      counterStyle: const TextStyle(fontSize: 0, height: 0),
      enabledBorder: border(c.control),
      focusedBorder: border(c.primary, 2),
      errorBorder: border(c.period),
      focusedErrorBorder: border(c.period, 2),
      border: border(c.control),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: c.surface,
      headerBackgroundColor: c.primary,
      headerForegroundColor: c.onPrimary,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radii.sheet)),
    ),
    extensions: [c, type],
  );
}

TextTheme _textTheme(TextStyle body, TextStyle heading) {
  final small = body.copyWith(fontSize: 14);
  final large = heading.copyWith(fontSize: 24, height: 1.3333, fontWeight: FontWeight.w700);
  return TextTheme(
    bodyLarge: body,
    bodyMedium: body,
    bodySmall: small,
    labelLarge: body.copyWith(fontWeight: FontWeight.w600),
    labelMedium: small,
    labelSmall: small,
    titleLarge: heading,
    titleMedium: heading,
    titleSmall: body.copyWith(fontWeight: FontWeight.w600),
    headlineLarge: large,
    headlineMedium: large,
    headlineSmall: large,
    displayLarge: large,
    displayMedium: large,
    displaySmall: large,
  );
}
