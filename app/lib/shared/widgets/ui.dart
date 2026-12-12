import 'package:material_ui/material_ui.dart';

import '../../app/theme/poligram_theme.dart';

class Brand extends StatelessWidget {
  const Brand({this.width = 152, super.key});
  final double width;

  @override
  Widget build(BuildContext context) => Image.asset(
    Theme.of(context).brightness == Brightness.dark
        ? 'assets/brand/wordmark-white.png'
        : 'assets/brand/wordmark-blue.png',
    width: width,
    semanticLabel: 'Poligram',
  );
}

class FeatureState extends StatelessWidget {
  const FeatureState(
    this.title,
    this.description, {
    this.icon = Icons.layers_outlined,
    this.onRetry,
    super.key,
  });

  final String title;
  final String description;
  final IconData icon;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(Space.xxl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 36, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: Space.lg),
          Text(
            title,
            style: Theme.of(context).textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: Space.sm),
          Text(description, textAlign: TextAlign.center),
          if (onRetry != null) ...[
            const SizedBox(height: Space.lg),
            OutlinedButton(onPressed: onRetry, child: const Text('Reintentar')),
          ],
        ],
      ),
    ),
  );
}

class StudentAvatar extends StatelessWidget {
  const StudentAvatar(this.name, {super.key});
  final String name;

  @override
  Widget build(BuildContext context) {
    final label = name.trim();
    final colors = Theme.of(context).colorScheme;
    return CircleAvatar(
      backgroundColor: colors.primaryContainer,
      foregroundColor: colors.onPrimaryContainer,
      child: Text(label.isEmpty ? '?' : label.characters.first.toUpperCase()),
    );
  }
}

class InlineError extends StatelessWidget {
  const InlineError(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(
      message,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  );
}
