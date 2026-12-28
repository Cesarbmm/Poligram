import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/user_message.dart';
import '../../../../shared/widgets/ui.dart';
import '../../domain/repositories/account_repository.dart';
import '../providers/account.dart';
import '../providers/preview.dart';

import '../../domain/repositories/progress_repository.dart';
import '../widgets/entry_ui.dart';
import '../widgets/entry_theme.dart';
import '../widgets/setup_page.dart';

Color _accent(String group, bool dark) => switch (group) {
  'sports' => dark ? const Color(0xffffae90) : const Color(0xffb83a15),
  'culture' => dark ? const Color(0xfffda4da) : const Color(0xffb01466),
  'hobbies' => dark ? const Color(0xffcfabff) : const Color(0xff772cbb),
  'campus' => dark ? const Color(0xff6ce4cb) : const Color(0xff00735d),
  _ => dark ? const Color(0xff96baff) : EntryInk.royal,
};

class TopicsScreen extends ConsumerStatefulWidget {
  const TopicsScreen({
    required this.profile,
    this.draft,
    this.edit = false,
    super.key,
  });
  final AccountProfile profile;
  final ProfileDraft? draft;
  final bool edit;
  @override
  ConsumerState<TopicsScreen> createState() => _TopicsScreenState();
}

class _TopicsScreenState extends ConsumerState<TopicsScreen> {
  Set<String>? _chosen;
  String? _error;
  bool _busy = false;
  String get _id => widget.profile.id;

  static const groups = {
    'suggested': ('Sugeridos para ti', Icons.auto_awesome_outlined),
    'sports': ('Deportes', Icons.sports_basketball_outlined),
    'culture': ('Cultura y música', Icons.headphones_rounded),
    'hobbies': ('Hobbies', Icons.palette_outlined),
    'campus': ('Vida universitaria', Icons.school_outlined),
    'academic': ('Académicos', Icons.science_outlined),
  };

  void _toggle(String id) {
    final next = {..._chosen!};
    if (!next.remove(id)) next.add(id);
    setState(() {
      _chosen = next;
      _error = null;
    });
    if (!widget.edit) {
      final draft = widget.draft!.interests(next);
      final preview = kDebugMode ? ref.read(previewSession) : null;
      if (preview != null) {
        preview.draft = draft;
        return;
      }
      ref.read(draftWriter).save(_id, draft);
    }
  }

  Future<void> _save({bool skip = false}) async {
    if (_busy) return;
    final preview = kDebugMode ? ref.read(previewSession) : null;
    if (preview != null) {
      preview.next();
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(account.notifier)
          .saveInterests(skip ? {} : _chosen!, complete: !widget.edit);
      if (mounted && widget.edit) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Intereses guardados.')));
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/preferencias');
        }
      }
    } catch (error) {
      if (mounted) setState(() => _error = userMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(interests);
    final previous = ref.watch(selectedInterests(_id));
    final plans = ref.watch(careers);
    final Widget body;
    if (catalog.hasError || previous.hasError) {
      body = FeatureState(
        'Intereses no disponibles',
        'Revisa tu conexión.',
        onRetry: () {
          ref.invalidate(interests);
          ref.invalidate(selectedInterests(_id));
        },
      );
    } else if (!catalog.hasValue || !previous.hasValue) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      _chosen ??= (widget.draft?.topics ?? previous.requireValue).intersection(
        catalog.requireValue.map((i) => i.id).toSet(),
      );
      // A failed suggestions request must never block access to the catalog.
      final career = plans.value
          ?.where((c) => c.id == widget.profile.careerId)
          .firstOrNull;
      body = _content(catalog.requireValue, career);
    }
    if (widget.edit) {
      return PopScope(
        canPop: !_busy,
        child: Scaffold(
          appBar: AppBar(title: const Text('Mis intereses')),
          body: SafeArea(child: body),
        ),
      );
    }
    return SetupPage(
      step: 3,
      busy: _busy,
      onSkip: () => _save(skip: true),
      child: body,
    );
  }

  Widget _content(List<Interest> topics, Career? career) {
    final suggested = career?.suggestions(topics) ?? const <Interest>[];
    final sections = <String, List<Interest>>{'suggested': suggested};
    for (final topic in topics) {
      if (!suggested.contains(topic)) {
        (sections[topic.category] ??= []).add(topic);
      }
    }
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final count = _chosen!.length;
    final summary = count == 1 ? '1 seleccionado' : '$count seleccionados';
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: widget.edit ? 520 : 580),
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                children: [
                  if (widget.edit)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: Text(
                        'Tus cambios actualizan Inicio y Explorar.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: c.onSurfaceVariant,
                        ),
                      ),
                    )
                  else
                    const EntryHeading(
                      '¿Qué te interesa?',
                      'Elige 3 o más para personalizar Inicio. Puedes cambiarlos después.',
                    ),
                  for (final group in groups.entries)
                    if (sections[group.key]?.isNotEmpty ?? false) ...[
                      Row(
                        children: [
                          Icon(
                            group.value.$2,
                            size: 22,
                            color: widget.edit
                                ? c.onSurfaceVariant
                                : _accent(
                                    group.key,
                                    theme.brightness == Brightness.dark,
                                  ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Semantics(
                              header: true,
                              child: Text(
                                group.key == 'academic' && suggested.isNotEmpty
                                    ? 'Más temas académicos'
                                    : group.value.$1,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final topic in sections[group.key]!)
                            _Topic(
                              neutral: widget.edit,
                              topic: topic,
                              selected: _chosen!.contains(topic.id),
                              onPressed: _busy ? null : () => _toggle(topic.id),
                            ),
                        ],
                      ),
                      const SizedBox(height: 18),
                    ],
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                border: Border(top: BorderSide(color: c.outlineVariant)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_error case final message?)
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.sizeOf(context).height * .14,
                      ),
                      child: SingleChildScrollView(child: InlineError(message)),
                    ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (int i = 0; i < 3; i++)
                        AnimatedContainer(
                          duration: motion(context),
                          width: 7,
                          height: 7,
                          margin: const EdgeInsets.only(right: 4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: count > i ? c.primary : c.outlineVariant,
                          ),
                        ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            summary,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: c.primary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  PrimaryAction(
                    widget.edit ? 'Guardar intereses' : 'Continuar',
                    _save,
                    busy: _busy,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Topic extends StatelessWidget {
  const _Topic({
    required this.topic,
    required this.neutral,
    required this.selected,
    required this.onPressed,
  });
  final Interest topic;
  final bool neutral;
  final bool selected;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = neutral ? c.primary : _accent(topic.category, dark);
    final ink = selected
        ? neutral
              ? c.onPrimary
              : dark
              ? EntryInk.night
              : Colors.white
        : c.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: AnimatedContainer(
              duration: motion(context, 160),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: selected
                    ? accent
                    : neutral
                    ? c.surface
                    : Color.alphaBlend(
                        accent.withValues(alpha: dark ? .09 : .055),
                        c.surface,
                      ),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: selected
                      ? accent
                      : neutral
                      ? c.outlineVariant
                      : accent.withValues(alpha: .28),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedRotation(
                    turns: selected ? 0 : -.25,
                    duration: motion(context),
                    child: Icon(
                      selected ? Icons.check_rounded : Icons.add_rounded,
                      color: selected ? ink : accent,
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      topic.name,
                      style: TextStyle(
                        color: ink,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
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
