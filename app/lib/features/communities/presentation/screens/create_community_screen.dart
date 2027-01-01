import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/poligram_theme.dart';
import '../../../../shared/widgets/ui.dart';
import '../../domain/repositories/community_repository.dart';
import '../providers/communities.dart';
import '../widgets/community_labels.dart';

class CreateCommunityScreen extends ConsumerStatefulWidget {
  const CreateCommunityScreen({super.key});

  @override
  ConsumerState<CreateCommunityScreen> createState() =>
      _CreateCommunityScreenState();
}

class _CreateCommunityScreenState extends ConsumerState<CreateCommunityScreen> {
  final _name = TextEditingController();
  final _description = TextEditingController();
  CommunityKind _kind = CommunityKind.academic;
  CommunityVisibility _visibility = CommunityVisibility.institution;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final draft = CommunityDraft(
      name: _name.text,
      description: _description.text,
      kind: _kind,
      visibility: _visibility,
    );
    setState(() => _error = draft.error);
    if (_error != null) return;

    try {
      final id = await ref.read(communityActions.notifier).create(draft);
      if (!mounted || id == null) return;
      context.pushReplacement('/comunidades/$id');
    } catch (error) {
      if (mounted) {
        setState(() => _error = communityErrorMessage(error));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(communityActions);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: FeedStyle.maxWidth),
        child: AbsorbPointer(
          absorbing: busy,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.all(Space.lg),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(Space.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Datos de la comunidad',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: Space.md),
                      TextField(
                        controller: _name,
                        maxLength: 80,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Nombre',
                          hintText: 'Ej. Club de Robótica EPN',
                          prefixIcon: Icon(Icons.groups_outlined),
                        ),
                      ),
                      const SizedBox(height: Space.md),
                      TextField(
                        controller: _description,
                        maxLength: 500,
                        minLines: 3,
                        maxLines: 5,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Descripción (opcional)',
                          alignLabelWithHint: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Space.md),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(Space.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Categoría', style: theme.textTheme.titleMedium),
                      const SizedBox(height: Space.sm),
                      Wrap(
                        spacing: Space.sm,
                        runSpacing: Space.xs,
                        children: [
                          for (final kind in CommunityKind.values)
                            ChoiceChip(
                              avatar: Icon(communityKindIcon(kind), size: 18),
                              label: Text(communityKindLabel(kind)),
                              selected: _kind == kind,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.padded,
                              onSelected: (_) => setState(() {
                                _kind = kind;
                                _error = null;
                              }),
                            ),
                        ],
                      ),
                      const SizedBox(height: Space.lg),
                      Text('Visibilidad', style: theme.textTheme.titleMedium),
                      const SizedBox(height: Space.sm),
                      Wrap(
                        spacing: Space.sm,
                        runSpacing: Space.xs,
                        children: [
                          for (final visibility in CommunityVisibility.values)
                            ChoiceChip(
                              avatar: Icon(
                                visibility == CommunityVisibility.institution
                                    ? Icons.public_outlined
                                    : Icons.lock_outline,
                                size: 18,
                              ),
                              label: Text(communityVisibilityLabel(visibility)),
                              selected: _visibility == visibility,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.padded,
                              onSelected: (_) => setState(() {
                                _visibility = visibility;
                                _error = null;
                              }),
                            ),
                        ],
                      ),
                      const SizedBox(height: Space.sm),
                      Text(
                        _visibility == CommunityVisibility.institution
                            ? 'Cualquier estudiante EPN verificado podrá ver y unirse.'
                            : 'Solo las personas miembros podrán ver su contenido y eventos.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: Space.md),
                InlineError(_error!),
              ],
              const SizedBox(height: Space.lg),
              FilledButton.icon(
                onPressed: busy ? null : _submit,
                icon: const Icon(Icons.check_rounded),
                label: Text(busy ? 'Creando…' : 'Crear comunidad'),
              ),
              if (busy) ...[
                const SizedBox(height: Space.sm),
                const LinearProgressIndicator(),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
