import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/repositories/profile_repository.dart';
import '../providers/profile.dart';

class PrivateProfileImage extends ConsumerWidget {
  const PrivateProfileImage({
    required this.kind,
    required this.path,
    required this.label,
    required this.placeholder,
    super.key,
  });

  final ProfileImage kind;
  final String? path;
  final String label;
  final Widget placeholder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (path == null) return placeholder;
    final url = ref.watch(profileImage((image: kind, path: path!)));
    final value = url.asData?.value;
    return value == null
        ? placeholder
        : Image.network(
            value.toString(),
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            semanticLabel: label,
            frameBuilder: (context, child, frame, sync) =>
                frame != null || sync ? child : placeholder,
            errorBuilder: (context, error, stackTrace) => placeholder,
          );
  }
}
