import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

const warmBlack = Color(0xff121316);

SystemUiOverlayStyle systemBars(
  Brightness brightness, {
  bool threeButtons = false,
}) {
  final icons = brightness == Brightness.dark
      ? Brightness.light
      : Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: icons,
    statusBarBrightness: brightness,
    systemNavigationBarIconBrightness: threeButtons ? Brightness.light : icons,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarContrastEnforced: false,
  );
}

abstract final class Space {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

@immutable
class PoligramColors extends ThemeExtension<PoligramColors> {
  const PoligramColors(this.background, this.success, this.warning, this.info);

  final Color background;
  final Color success;
  final Color warning;
  final Color info;

  @override
  PoligramColors copyWith({
    Color? background,
    Color? success,
    Color? warning,
    Color? info,
  }) => PoligramColors(
    background ?? this.background,
    success ?? this.success,
    warning ?? this.warning,
    info ?? this.info,
  );

  @override
  PoligramColors lerp(PoligramColors? other, double t) {
    if (other == null) return this;
    return PoligramColors(
      Color.lerp(background, other.background, t)!,
      Color.lerp(success, other.success, t)!,
      Color.lerp(warning, other.warning, t)!,
      Color.lerp(info, other.info, t)!,
    );
  }
}

const _light = ColorScheme.light(
  primary: Color(0xff193c8c),
  onPrimary: Color(0xffffffff),
  secondary: Color(0xffdc3545),
  onSecondary: Color(0xffffffff),
  tertiary: Color(0xffd4a74d),
  onTertiary: Color(0xff292011),
  surface: Color(0xffffffff),
  surfaceContainer: Color(0xfff0efed),
  onSurface: Color(0xff191b20),
  onSurfaceVariant: Color(0xff60656e),
  outline: Color(0xff60656e),
  outlineVariant: Color(0xffe0e1e3),
  error: Color(0xffb42335),
  onError: Color(0xffffffff),
  primaryContainer: Color(0xffe1eaff),
  onPrimaryContainer: Color(0xff193c8c),
);

const _dark = ColorScheme.dark(
  primary: Color(0xff91aeff),
  onPrimary: Color(0xff10234f),
  secondary: Color(0xffff737d),
  onSecondary: Color(0xff400a12),
  tertiary: Color(0xffeac475),
  onTertiary: Color(0xff302100),
  surface: Color(0xff1a1c20),
  surfaceContainer: Color(0xff25282d),
  onSurface: Color(0xfff2f2f3),
  onSurfaceVariant: Color(0xffaab0ba),
  outline: Color(0xffaab0ba),
  outlineVariant: Color(0xff333740),
  error: Color(0xffff8a94),
  onError: Color(0xff400a12),
  primaryContainer: Color(0xff273d71),
  onPrimaryContainer: Color(0xfff2f2f3),
);

/// Scoped design tokens for the feed; M1 and the global shell keep their theme.
abstract final class FeedStyle {
  static const radius = 20.0;
  static const innerRadius = 14.0;
  static const motion = Duration(milliseconds: 180);
  static const maxWidth = 680.0;
}

// Event art uses a dark, legible canvas in both app themes. The accents are
// scoped to M2 and never change the colors used by onboarding or navigation.
enum EventVisualKind { sports, study, celebration, technology, general }

typedef EventBannerTone = ({
  String label,
  IconData icon,
  Color start,
  Color end,
  Color accent,
});

EventBannerTone eventBannerTone(EventVisualKind kind) => switch (kind) {
  EventVisualKind.sports => (
    label: 'Deportes',
    icon: Icons.sports_soccer_rounded,
    start: const Color(0xff102b26),
    end: const Color(0xff175746),
    accent: const Color(0xff8ef4bc),
  ),
  EventVisualKind.study => (
    label: 'Estudios',
    icon: Icons.menu_book_rounded,
    start: const Color(0xff15274b),
    end: const Color(0xff23497b),
    accent: const Color(0xffb2c9ff),
  ),
  EventVisualKind.celebration => (
    label: 'Cultura y fiesta',
    icon: Icons.celebration_rounded,
    start: const Color(0xff361a48),
    end: const Color(0xff612d54),
    accent: const Color(0xffffb4d5),
  ),
  EventVisualKind.technology => (
    label: 'Tecnología',
    icon: Icons.memory_rounded,
    start: const Color(0xff102941),
    end: const Color(0xff16485c),
    accent: const Color(0xff87e9ec),
  ),
  EventVisualKind.general => (
    label: 'Evento universitario',
    icon: Icons.event_rounded,
    start: const Color(0xff15274b),
    end: const Color(0xff273d71),
    accent: const Color(0xffc4d1ff),
  ),
};

const eventBannerInk = Color(0xfffaf9f6);

ThemeData poligramFeedTheme(ThemeData base) {
  final c = base.colorScheme;
  final text = base.textTheme.apply(fontFamily: 'DM Sans');
  TextStyle? heading(TextStyle? style) => style?.copyWith(
    fontFamily: 'Outfit',
    fontWeight: FontWeight.w700,
    letterSpacing: -.35,
    height: 1.2,
  );
  final type = text.copyWith(
    headlineSmall: heading(text.headlineSmall),
    titleLarge: heading(text.titleLarge),
    titleMedium: heading(text.titleMedium),
    labelLarge: text.labelLarge?.copyWith(fontWeight: FontWeight.w700),
  );
  const cardShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(FeedStyle.radius)),
  );
  const fieldShape = BorderRadius.all(Radius.circular(FeedStyle.innerRadius));
  return base.copyWith(
    textTheme: type,
    cardTheme: base.cardTheme.copyWith(
      shape: cardShape.copyWith(side: BorderSide(color: c.outlineVariant)),
    ),
    inputDecorationTheme: base.inputDecorationTheme.copyWith(
      fillColor: c.surfaceContainer,
      enabledBorder: OutlineInputBorder(
        borderRadius: fieldShape,
        borderSide: BorderSide(color: c.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: fieldShape,
        borderSide: BorderSide(color: c.primary, width: 2),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        textStyle: type.labelLarge,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: base.filledButtonTheme.style?.copyWith(
        textStyle: WidgetStatePropertyAll(type.labelLarge),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: base.outlinedButtonTheme.style?.copyWith(
        side: WidgetStatePropertyAll(BorderSide(color: c.outlineVariant)),
      ),
    ),
  );
}

ThemeData poligramTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = dark ? _dark : _light;
  final extra = dark
      ? const PoligramColors(
          warmBlack,
          Color(0xff66d39c),
          Color(0xfff1c66b),
          Color(0xff9bb7ff),
        )
      : const PoligramColors(
          Color(0xfffaf9f6),
          Color(0xff167849),
          Color(0xff8a5b00),
          Color(0xff2456ad),
        );
  const shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(16)),
  );
  const minimumSize = Size(48, 48);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    extensions: [extra],
    scaffoldBackgroundColor: extra.background,
    appBarTheme: AppBarTheme(
      systemOverlayStyle: systemBars(brightness),
      scrolledUnderElevation: 0,
      backgroundColor: extra.background,
      centerTitle: false,
    ),
    visualDensity: VisualDensity.standard,
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surface,
      indicatorColor: scheme.primaryContainer,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? scheme.onPrimaryContainer
              : scheme.onSurfaceVariant,
        ),
      ),
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
      ),
    ),
    cardTheme: CardThemeData(
      color: scheme.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: shape.copyWith(side: BorderSide(color: scheme.outlineVariant)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: minimumSize,
        shape: shape,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: minimumSize,
        shape: shape,
        side: BorderSide(color: scheme.outline),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      errorMaxLines: 4,
      helperMaxLines: 4,
      filled: true,
      fillColor: scheme.surface,
      border: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(12)),
        borderSide: BorderSide(color: scheme.outline.withValues(alpha: .54)),
      ),
    ),
  );
}
