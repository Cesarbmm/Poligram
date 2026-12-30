import 'package:material_ui/material_ui.dart';

import '../../app/theme/poligram_theme.dart';

class PageControls extends StatelessWidget {
  const PageControls({this.previous, this.next, super.key});
  final VoidCallback? previous;
  final VoidCallback? next;

  @override
  Widget build(BuildContext context) {
    if (previous == null && next == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.sm),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: Space.sm,
        children: [
          if (previous != null)
            TextButton.icon(
              onPressed: previous,
              icon: const Icon(Icons.chevron_left),
              label: const Text('Anterior'),
            ),
          if (next != null)
            TextButton.icon(
              onPressed: next,
              icon: const Icon(Icons.chevron_right),
              label: const Text('Siguiente'),
            ),
        ],
      ),
    );
  }
}
