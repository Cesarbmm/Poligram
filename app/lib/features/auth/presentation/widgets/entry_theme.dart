import 'package:material_ui/material_ui.dart';

abstract final class EntryInk {
  static const royal = Color(0xff0047ff);
  static const electric = Color(0xff247bff);
  static const red = Color(0xffff2453);
  static const gold = Color(0xffffc400);
  static const paper = Color(0xfff8f9fc);
  static const night = Color(0xff0c162d);
  static const purple = Color(0xff5533df);
  static const deep = Color(0xff072fa7);
}

class EntryTheme extends StatelessWidget {
  const EntryTheme({required this.child, super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final dark = base.brightness == Brightness.dark;
    final surface = dark ? EntryInk.night : EntryInk.paper;
    final c = base.colorScheme.copyWith(
      primary: dark ? const Color(0xff94baff) : EntryInk.royal,
      onPrimary: dark ? EntryInk.night : Colors.white,
      secondary: EntryInk.red,
      tertiary: EntryInk.gold,
      surface: dark ? const Color(0xff15233e) : Colors.white,
      surfaceContainer: dark
          ? const Color(0xff1c2a43)
          : const Color(0xffeceff6),
      onSurface: dark ? EntryInk.paper : EntryInk.night,
      onSurfaceVariant: dark
          ? const Color(0xffb9c7df)
          : const Color(0xff495872),
      outline: dark ? const Color(0xff8fa4c6) : const Color(0xff637391),
      outlineVariant: dark ? const Color(0xff384969) : const Color(0xffd2daeb),
    );
    final text = base.textTheme.apply(
      fontFamily: 'DM Sans',
      displayColor: c.onSurface,
      bodyColor: c.onSurface,
    );
    TextStyle? title(TextStyle? size) => size?.copyWith(
      fontFamily: 'Outfit',
      fontWeight: FontWeight.w700,
      letterSpacing: -.7,
      height: 1.08,
    );
    const shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(18)),
    );
    const field = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(16)),
    );
    return Theme(
      data: base.copyWith(
        scaffoldBackgroundColor: surface,
        appBarTheme: base.appBarTheme.copyWith(backgroundColor: surface),
        colorScheme: c,
        textTheme: text.copyWith(
          headlineMedium: title(text.headlineMedium),
          headlineLarge: title(text.headlineLarge),
          titleLarge: title(text.titleLarge),
          titleMedium: title(text.titleMedium),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            shape: shape,
            backgroundColor: EntryInk.royal,
            foregroundColor: Colors.white,
            disabledBackgroundColor: c.outlineVariant,
            disabledForegroundColor: c.onSurface,
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 48),
            disabledForegroundColor: c.onSurfaceVariant,
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            shape: shape,
            foregroundColor: c.primary,
            side: BorderSide(
              color: c.primary.withValues(alpha: .52),
              width: 1.35,
            ),
          ),
        ),
        inputDecorationTheme: base.inputDecorationTheme.copyWith(
          fillColor: c.surface,
          border: field,
          prefixIconColor: c.outline,
          suffixIconColor: c.outline,
          hintStyle: text.bodyLarge?.copyWith(color: c.onSurfaceVariant),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
          enabledBorder: field.copyWith(
            borderSide: BorderSide(color: c.outline),
          ),
          focusedBorder: field.copyWith(
            borderSide: BorderSide(color: c.primary, width: 1.8),
          ),
        ),
      ),
      child: child,
    );
  }
}
