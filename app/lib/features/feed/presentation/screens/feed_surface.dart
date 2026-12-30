import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/poligram_theme.dart';
import '../../domain/repositories/feed_repository.dart';

Duration feedMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : FeedStyle.motion;

IconData audienceIcon(Audience audience) => switch (audience) {
  Audience.institution => Icons.school_outlined,
  Audience.self => Icons.lock_outline_rounded,
  Audience.friends => Icons.people_outline_rounded,
  Audience.community => Icons.groups_outlined,
};

class FeedSurface extends StatelessWidget {
  const FeedSurface({required this.child, super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) => Theme(
    data: poligramFeedTheme(Theme.of(context)),
    child: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: FeedStyle.maxWidth),
        child: child,
      ),
    ),
  );
}
