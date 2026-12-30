import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/poligram_theme.dart';
import '../../domain/repositories/feed_repository.dart';
import 'feed_surface.dart';

// Historic reactions remain readable from the repository, but only these six
// can be chosen in the composer.
const _choices = [
  Reaction.like,
  Reaction.love,
  Reaction.funny,
  Reaction.wow,
  Reaction.sad,
  Reaction.angry,
];

class _ReactionGlyph extends StatelessWidget {
  const _ReactionGlyph(this.reaction, {required this.size, super.key});
  final Reaction reaction;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (!_choices.contains(reaction)) {
      // A legacy reaction is not presented as a different emoji.
      return Icon(
        Icons.favorite_rounded,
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
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final anchor = box.localToGlobal(Offset.zero) & box.size;
    final theme = Theme.of(context);
    final motion = feedMotion(context);
    final selected = await showGeneralDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: theme.colorScheme.surface.withValues(alpha: 0),
      transitionDuration: motion,
      pageBuilder: (context, _, _) => Theme(
        data: theme,
        child: _ReactionTray(anchor: anchor, data: data),
      ),
      transitionBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    );
    if (selected != null && context.mounted) onSelect(selected);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = data.mine;
    final visible =
        data.reactionCounts.entries
            .where((e) => e.value > 0 && _choices.contains(e.key))
            .toList()
          ..sort((a, b) => b.value.compareTo(a.value));
    return Tooltip(
      message: 'Reaccionar',
      child: Semantics(
        button: true,
        selected: selected != null,
        label:
            '${selected == null
                ? 'Reaccionar'
                : _choices.contains(selected)
                ? selected.label
                : 'Reacción anterior'}, ${data.reactions} reacciones',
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
                            Icons.thumb_up_outlined,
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

class _ReactionTray extends StatelessWidget {
  const _ReactionTray({required this.anchor, required this.data});
  final Rect anchor;
  final Activity data;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final legacy = data.mine != null && !_choices.contains(data.mine);
    return CustomSingleChildLayout(
      delegate: _TrayPosition(
        anchor,
        MediaQuery.paddingOf(context),
        MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Material(
        key: const ValueKey('reaction-tray'),
        color: c.surfaceContainerHigh,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FeedStyle.radius),
          side: BorderSide(color: c.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Space.xs),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final reaction in _choices)
                      _ReactionOption(
                        reaction: reaction,
                        selected: data.mine == reaction,
                        count: data.reactionCounts[reaction] ?? 0,
                        onTap: () => Navigator.of(context)
                            .pop(data.mine == reaction ? '' : reaction.name),
                      ),
                  ],
                ),
              ),
              if (legacy)
                TextButton(
                  onPressed: () => Navigator.of(context).pop(''),
                  child: const Text('Quitar reacción anterior'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// Use the measured tray height (including large text and legacy removal),
// rather than assuming a fixed menu height. Keep within keyboard/safe areas.
class _TrayPosition extends SingleChildLayoutDelegate {
  const _TrayPosition(this.anchor, this.safe, this.keyboard);
  final Rect anchor;
  final EdgeInsets safe;
  final double keyboard;

  double get bottomInset => keyboard > safe.bottom ? keyboard : safe.bottom;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final width = (constraints.maxWidth - safe.horizontal - 2 * Space.sm).clamp(
      0.0,
      6 * 48.0 + 2 * Space.xs,
    );
    final height =
        (constraints.maxHeight - safe.top - bottomInset - 2 * Space.sm).clamp(
          0.0,
          constraints.maxHeight,
        );
    return BoxConstraints.tightFor(width: width).copyWith(maxHeight: height);
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final minX = safe.left + Space.sm;
    final maxX = (size.width - safe.right - Space.sm - childSize.width).clamp(
      minX,
      size.width,
    );
    final minY = safe.top + Space.sm;
    final maxY = (size.height - bottomInset - Space.sm - childSize.height)
        .clamp(minY, size.height);
    final above = anchor.top - childSize.height - Space.sm;
    final below = anchor.bottom + Space.sm;
    return Offset(
      (anchor.center.dx - childSize.width / 2).clamp(minX, maxX),
      (above >= minY ? above : below).clamp(minY, maxY),
    );
  }

  @override
  bool shouldRelayout(_TrayPosition oldDelegate) =>
      anchor != oldDelegate.anchor ||
      safe != oldDelegate.safe ||
      keyboard != oldDelegate.keyboard;
}

class _ReactionOption extends StatelessWidget {
  const _ReactionOption({
    required this.reaction,
    required this.selected,
    required this.count,
    required this.onTap,
  });
  final Reaction reaction;
  final bool selected;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label:
          '${reaction.label}, $count reacciones${selected ? ', toca para quitar' : ''}',
      child: Tooltip(
        message: reaction.label,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(FeedStyle.innerRadius),
          child: AnimatedContainer(
            duration: feedMotion(context),
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? c.primaryContainer : null,
              borderRadius: BorderRadius.circular(FeedStyle.innerRadius),
              border: selected ? Border.all(color: c.primary, width: 2) : null,
            ),
            child: _ReactionGlyph(reaction, size: selected ? 30 : 28),
          ),
        ),
      ),
    );
  }
}
