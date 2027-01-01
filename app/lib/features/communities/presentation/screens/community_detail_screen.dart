import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/poligram_theme.dart';
import '../../../../shared/widgets/page_controls.dart';
import '../../../../shared/widgets/ui.dart';
import '../../../feed/presentation/screens/event_screen.dart';
import '../../../feed/presentation/screens/listing_card.dart';
import '../../domain/repositories/community_repository.dart';
import '../providers/communities.dart';
import '../widgets/community_labels.dart';

class CommunityDetailScreen extends ConsumerStatefulWidget {
  const CommunityDetailScreen(this.communityId, {super.key});
  final String communityId;

  @override
  ConsumerState<CommunityDetailScreen> createState() =>
      _CommunityDetailScreenState();
}

class _CommunityDetailScreenState extends ConsumerState<CommunityDetailScreen> {
  int _membersOffset = 0;

  void _showError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(communityErrorMessage(error))));
  }

  Future<void> _confirmLeave(CommunityItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Salir de la comunidad'),
        content: Text(
          item.visibility == CommunityVisibility.members
              ? 'Al salir de "${item.name}" perderás acceso a su contenido y eventos privados.'
              : 'Dejarás de aparecer como miembro de "${item.name}".',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Salir'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(communityActions.notifier).leave(item.id);
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _editCommunity(CommunityItem item) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _EditCommunitySheet(item: item),
    );
  }

  Future<void> _handleRoleChange(
    CommunityItem community,
    CommunityMember member,
    MembershipRole nextRole,
  ) async {
    if (nextRole == MembershipRole.owner) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Transferir administración'),
          content: Text(
            '${member.displayName} administrará "${community.name}" y tu rol pasará a moderación.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Transferir'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    try {
      await ref
          .read(communityActions.notifier)
          .changeRole(community.id, member.userId, nextRole);
    } catch (error) {
      _showError(error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.communityId;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final busy = ref.watch(communityActions);
    final viewerId = ref.watch(communityViewerId);
    final detailsAsync = ref.watch(communityDetailsProvider(id));

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: FeedStyle.maxWidth),
        child: detailsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => FeatureState(
            'No pudimos cargar la comunidad',
            'Revisa tu conexión e inténtalo nuevamente.',
            icon: Icons.groups_outlined,
            onRetry: () => ref.invalidate(communityDetailsProvider(id)),
          ),
          data: (details) {
            if (details == null) {
              return const FeatureState(
                'Comunidad no disponible',
                'No existe o no tienes acceso a esta comunidad.',
                icon: Icons.lock_outline,
              );
            }
            final item = details.community;
            final membersKey = (communityId: id, offset: _membersOffset);
            final membersAsync = ref.watch(
              communityMembersProvider(membersKey),
            );
            final eventsAsync = ref.watch(communityEventsPreview(id));
            final listingsAsync = ref.watch(communityListingsPreview(id));
            final isOwner = item.viewerRole == MembershipRole.owner;
            final isMember = item.viewerRole != null;

            return RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(communitiesRevision);
                await ref.read(communityDetailsProvider(id).future);
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(Space.lg),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(Space.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CircleAvatar(
                                radius: 24,
                                backgroundColor: colors.primaryContainer,
                                foregroundColor: colors.onPrimaryContainer,
                                child: Icon(communityKindIcon(item.kind)),
                              ),
                              const SizedBox(width: Space.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.name,
                                      style: theme.textTheme.headlineSmall,
                                    ),
                                    const SizedBox(height: Space.xs),
                                    Text(
                                      communityKindLabel(item.kind),
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color: colors.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (item.description.isNotEmpty) ...[
                            const SizedBox(height: Space.md),
                            Text(
                              item.description,
                              style: theme.textTheme.bodyLarge,
                            ),
                          ],
                          const SizedBox(height: Space.md),
                          Wrap(
                            spacing: Space.sm,
                            runSpacing: Space.xs,
                            children: [
                              Chip(
                                avatar: Icon(
                                  item.visibility ==
                                          CommunityVisibility.institution
                                      ? Icons.public_outlined
                                      : Icons.lock_outline,
                                  size: 18,
                                ),
                                label: Text(
                                  communityVisibilityLabel(item.visibility),
                                ),
                              ),
                              if (item.viewerRole case final role?)
                                Chip(
                                  avatar: const Icon(
                                    Icons.verified_user_outlined,
                                    size: 18,
                                  ),
                                  label: Text(membershipRoleLabel(role)),
                                ),
                              Chip(
                                avatar: const Icon(
                                  Icons.people_outline,
                                  size: 18,
                                ),
                                label: Text(
                                  '${item.memberCount} ${item.memberCount == 1 ? 'miembro' : 'miembros'}',
                                ),
                              ),
                            ],
                          ),
                          if (details.ownerName case final ownerName?) ...[
                            const SizedBox(height: Space.sm),
                            Text(
                              'Administra: $ownerName',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                          const SizedBox(height: Space.md),
                          Wrap(
                            spacing: Space.sm,
                            runSpacing: Space.sm,
                            children: [
                              if (!isMember &&
                                  item.visibility ==
                                      CommunityVisibility.institution)
                                FilledButton.icon(
                                  onPressed: busy
                                      ? null
                                      : () async {
                                          try {
                                            await ref
                                                .read(communityActions.notifier)
                                                .join(id);
                                          } catch (error) {
                                            _showError(error);
                                          }
                                        },
                                  icon: const Icon(Icons.group_add_outlined),
                                  label: const Text('Unirme'),
                                ),
                              if (isOwner)
                                OutlinedButton.icon(
                                  onPressed: busy
                                      ? null
                                      : () => _editCommunity(item),
                                  icon: const Icon(Icons.edit_outlined),
                                  label: const Text('Editar'),
                                ),
                              if (isMember && !isOwner)
                                OutlinedButton.icon(
                                  onPressed: busy
                                      ? null
                                      : () => _confirmLeave(item),
                                  icon: const Icon(Icons.logout_outlined),
                                  label: const Text('Salir'),
                                ),
                              if (isMember)
                                TextButton.icon(
                                  onPressed: () =>
                                      context.push('/crear/evento'),
                                  icon: const Icon(
                                    Icons.event_available_outlined,
                                  ),
                                  label: const Text('Crear evento'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: Space.lg),
                  Text('Próximos eventos', style: theme.textTheme.titleLarge),
                  const SizedBox(height: Space.sm),
                  eventsAsync.when(
                    loading: () => const LinearProgressIndicator(),
                    error: (_, _) => TextButton(
                      onPressed: () =>
                          ref.invalidate(communityEventsPreview(id)),
                      child: const Text('Reintentar eventos'),
                    ),
                    data: (events) => events.isEmpty
                        ? Text(
                            'No hay eventos próximos en esta comunidad.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          )
                        : Column(
                            children: [
                              for (final event in events.take(5)) ...[
                                Card(
                                  child: ListTile(
                                    leading: const Icon(Icons.event_outlined),
                                    title: Text(event.title),
                                    subtitle: Text(
                                      '${eventDate(context, event.startsAt)} · ${event.location}',
                                    ),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: () =>
                                        context.push('/eventos/${event.id}'),
                                  ),
                                ),
                                const SizedBox(height: Space.sm),
                              ],
                            ],
                          ),
                  ),
                  listingsAsync.when(
                    loading: () => const SizedBox.shrink(),
                    error: (_, _) => const SizedBox.shrink(),
                    data: (listings) {
                      if (item.kind != CommunityKind.marketplace &&
                          listings.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: Space.lg),
                          Text(
                            'Marketplace activo',
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: Space.sm),
                          if (listings.isEmpty)
                            Text(
                              'No hay artículos disponibles en este momento.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            )
                          else
                            for (final listing in listings.take(5)) ...[
                              ListingCard(
                                listing,
                                onTap: () =>
                                    context.push('/marketplace/${listing.id}'),
                              ),
                              const SizedBox(height: Space.sm),
                            ],
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: Space.lg),
                  Text('Miembros', style: theme.textTheme.titleLarge),
                  const SizedBox(height: Space.sm),
                  membersAsync.when(
                    loading: () => const LinearProgressIndicator(),
                    error: (_, _) => TextButton(
                      onPressed: () =>
                          ref.invalidate(communityMembersProvider(membersKey)),
                      child: const Text('Reintentar miembros'),
                    ),
                    data: (rows) {
                      final hasNext = rows.length > communityPageSize;
                      final page = hasNext
                          ? rows.sublist(0, communityPageSize)
                          : rows;
                      if (page.isEmpty) {
                        return const Text('No hay miembros visibles.');
                      }
                      return Column(
                        children: [
                          for (final member in page) ...[
                            Card(
                              child: ListTile(
                                leading: StudentAvatar(member.displayName),
                                title: Text(member.displayName),
                                subtitle: Text(
                                  member.nickname.isEmpty
                                      ? membershipRoleLabel(member.role)
                                      : '@${member.nickname} · ${membershipRoleLabel(member.role)}',
                                ),
                                onTap: () =>
                                    context.push('/personas/${member.userId}'),
                                trailing: isOwner && member.userId != viewerId
                                    ? PopupMenuButton<MembershipRole>(
                                        tooltip: 'Cambiar rol',
                                        enabled: !busy,
                                        onSelected: (next) => _handleRoleChange(
                                          item,
                                          member,
                                          next,
                                        ),
                                        itemBuilder: (_) => [
                                          if (member.role !=
                                              MembershipRole.moderator)
                                            const PopupMenuItem(
                                              value: MembershipRole.moderator,
                                              child: Text('Asignar moderación'),
                                            ),
                                          if (member.role !=
                                              MembershipRole.member)
                                            const PopupMenuItem(
                                              value: MembershipRole.member,
                                              child: Text('Pasar a miembro'),
                                            ),
                                          const PopupMenuItem(
                                            value: MembershipRole.owner,
                                            child: Text(
                                              'Transferir administración',
                                            ),
                                          ),
                                        ],
                                      )
                                    : null,
                              ),
                            ),
                            const SizedBox(height: Space.sm),
                          ],
                          PageControls(
                            previous: _membersOffset == 0
                                ? null
                                : () => setState(
                                    () => _membersOffset =
                                        (_membersOffset - communityPageSize)
                                            .clamp(0, _membersOffset),
                                  ),
                            next: !hasNext
                                ? null
                                : () => setState(
                                    () => _membersOffset += communityPageSize,
                                  ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _EditCommunitySheet extends ConsumerStatefulWidget {
  const _EditCommunitySheet({required this.item});
  final CommunityItem item;

  @override
  ConsumerState<_EditCommunitySheet> createState() =>
      _EditCommunitySheetState();
}

class _EditCommunitySheetState extends ConsumerState<_EditCommunitySheet> {
  late final TextEditingController _name;
  late final TextEditingController _description;
  late CommunityVisibility _visibility;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.item.name);
    _description = TextEditingController(text: widget.item.description);
    _visibility = widget.item.visibility;
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final validation = CommunityDraft.validateMeta(
      _name.text,
      _description.text,
    );
    setState(() => _error = validation);
    if (_error != null) return;
    try {
      final ok = await ref
          .read(communityActions.notifier)
          .update(
            widget.item.id,
            name: _name.text,
            description: _description.text,
            visibility: _visibility,
          );
      if (mounted && ok) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        setState(() => _error = communityErrorMessage(error));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(communityActions);
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        Space.lg,
        Space.sm,
        Space.lg,
        Space.lg + bottom,
      ),
      child: AbsorbPointer(
        absorbing: busy,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Editar comunidad',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: Space.md),
            TextField(
              controller: _name,
              maxLength: 80,
              decoration: const InputDecoration(labelText: 'Nombre'),
            ),
            const SizedBox(height: Space.sm),
            TextField(
              controller: _description,
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Descripción',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: Space.sm),
            Wrap(
              spacing: Space.sm,
              runSpacing: Space.xs,
              children: [
                for (final visibility in CommunityVisibility.values)
                  ChoiceChip(
                    label: Text(communityVisibilityLabel(visibility)),
                    selected: _visibility == visibility,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (_) => setState(() => _visibility = visibility),
                  ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: Space.sm),
              InlineError(_error!),
            ],
            const SizedBox(height: Space.md),
            FilledButton(
              onPressed: busy ? null : _save,
              child: Text(busy ? 'Guardando…' : 'Guardar cambios'),
            ),
          ],
        ),
      ),
    );
  }
}
