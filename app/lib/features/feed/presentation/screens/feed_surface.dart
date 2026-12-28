import 'package:material_ui/material_ui.dart';

import '../../domain/repositories/feed_repository.dart';

Duration feedMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : const Duration(milliseconds: 160);

IconData audienceIcon(Audience audience) => switch (audience) {
  Audience.institution => Icons.school_outlined,
  Audience.self => Icons.lock_outline_rounded,
  Audience.friends => Icons.people_outline_rounded,
  Audience.community => Icons.groups_outlined,
};

/// Keep the app's Material palette and density. Only M2 uses this type scale.
class FeedSurface extends StatelessWidget {
  const FeedSurface({required this.child, super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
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
    return Theme(
      data: base.copyWith(
        textTheme: type,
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
      ),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: child,
        ),
      ),
    );
  }
}
