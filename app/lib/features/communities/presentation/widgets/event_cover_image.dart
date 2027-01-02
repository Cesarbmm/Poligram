import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/events.dart';

class EventCoverImage extends ConsumerWidget {
  const EventCoverImage({
    required this.path,
    required this.label,
    required this.placeholder,
    super.key,
  });

  final String path;
  final String label;
  final Widget placeholder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(eventCoverUrl(path)).asData?.value;
    if (value == null) return placeholder;
    return Image.network(
      value.toString(),
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      semanticLabel: label,
      frameBuilder: (_, child, frame, sync) =>
          frame != null || sync ? child : placeholder,
      errorBuilder: (_, _, _) => placeholder,
    );
  }
}
