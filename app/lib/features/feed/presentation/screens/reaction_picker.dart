import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/poligram_theme.dart';
import '../../domain/repositories/feed_repository.dart';
import 'feed_surface.dart';

class _ReactionGlyph extends StatelessWidget {
  const _ReactionGlyph(this.reaction, {required this.size, super.key});
  final Reaction reaction;
  final double size;

  @override
  Widget build(BuildContext context) {
    // Keep the two historical reactions recognizable even on older devices.
    final legacyIcon = switch (reaction) {
      Reaction.celebrate => Icons.celebration_outlined,
      Reaction.support => Icons.volunteer_activism_outlined,
      _ => null,
    };
    if (legacyIcon != null) {
      return Icon(
        legacyIcon,
        size: size,
        color: Theme.of(context).colorScheme.primary,
      );
    }
    return Text(
      reaction.emoji,
      textScaler: TextScaler.noScaling,
      style: TextStyle(
        fontSize: size,
        fontFamilyFallback: const ['Noto Color Emoji', 'Segoe UI Emoji'],
      ),
    );
  }
}

class ReactionControl extends StatelessWidget {
  const ReactionControl({
    required this.data,
    required this.busy,
    required this.onSelect,
    super.key,
  });
  final Activity data;
  final bool busy;
  final ValueChanged<String> onSelect;

  Future<void> _choose(BuildContext context) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheet) => Theme(
        data: poligramFeedTheme(Theme.of(sheet)),
        child: _ReactionChoices(data),
      ),
    );
    if (selected != null && context.mounted) onSelect(selected);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = data.mine;
    final visible =
        data.reactionCounts.entries.where((e) => e.value > 0).toList()
          ..sort((a, b) => b.value.compareTo(a.value));
    return Tooltip(
      message: 'Reaccionar',
      child: Semantics(
        button: true,
        selected: selected != null,
        label:
            '${selected?.label ?? 'Reaccionar'}, ${data.reactions} reacciones',
        child: InkWell(
          borderRadius: BorderRadius.circular(FeedStyle.innerRadius),
          onTap: busy ? null : () => _choose(context),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.sm),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedSwitcher(
                    duration: feedMotion(context),
                    child: selected == null
                        ? Icon(
                            Icons.favorite_border_rounded,
                            key: const ValueKey('none'),
                            color: theme.colorScheme.onSurfaceVariant,
                          )
                        : _ReactionGlyph(
                            selected,
                            key: ValueKey(selected),
                            size: 22,
                          ),
                  ),
                  if (visible.isNotEmpty && selected == null)
                    for (final entry in visible.take(2))
                      _ReactionGlyph(entry.key, size: 16),
                  const SizedBox(width: Space.xs),
                  Text(
                    '${data.reactions}',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: selected == null
                          ? theme.colorScheme.onSurfaceVariant
                          : theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReactionChoices extends StatelessWidget {
  const _ReactionChoices(this.data);
  final Activity data;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .78,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          Space.lg,
          Space.sm,
          Space.lg,
          Space.xl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Reacciones', style: theme.textTheme.titleLarge),
            const SizedBox(height: Space.md),
            LayoutBuilder(
              builder: (context, box) {
                final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
                final columns = box.maxWidth >= 320 * scale ? 2 : 1;
                final width =
                    (box.maxWidth - (columns - 1) * Space.sm) / columns;
                return Wrap(
                  spacing: Space.sm,
                  runSpacing: Space.sm,
                  children: [
                    for (final reaction in Reaction.values)
                      SizedBox(
                        width: width,
                        child: Semantics(
                          selected: data.mine == reaction,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              backgroundColor: data.mine == reaction
                                  ? c.primaryContainer
                                  : c.surface,
                              foregroundColor: data.mine == reaction
                                  ? c.onPrimaryContainer
                                  : c.onSurface,
                              padding: const EdgeInsets.symmetric(
                                horizontal: Space.md,
                                vertical: Space.sm,
                              ),
                              side: BorderSide(
                                color: data.mine == reaction
                                    ? c.primary
                                    : c.outlineVariant,
                              ),
                            ),
                            onPressed: () =>
                                Navigator.of(context).pop(reaction.name),
                            child: Row(
                              children: [
                                _ReactionGlyph(reaction, size: 25),
                                const SizedBox(width: Space.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(reaction.label),
                                      if ((data.reactionCounts[reaction] ?? 0) >
                                          0)
                                        Text(
                                          '${data.reactionCounts[reaction]}',
                                          style: theme.textTheme.bodySmall,
                                        ),
                                    ],
                                  ),
                                ),
                                if (data.mine == reaction)
                                  const Icon(
                                    Icons.check_circle_outline,
                                    size: 18,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            if (data.mine != null) ...[
              const SizedBox(height: Space.md),
              SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: () => Navigator.of(context).pop(''),
                  icon: const Icon(Icons.close_rounded),
                  label: const Text('Quitar reacción'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
