import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../../app/theme/poligram_theme.dart';
import '../../../../shared/widgets/page_controls.dart';
import '../../../../shared/widgets/ui.dart';
import '../../../auth/presentation/providers/account.dart';
import '../../../social/domain/repositories/social_repository.dart';
import '../../../social/presentation/providers/discovery.dart';
import '../../../social/presentation/widgets/connection_button.dart';
import '../../domain/repositories/profile_repository.dart';
import '../providers/profile.dart';
import '../widgets/profile_image.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = ref.watch(
      account.select((account) => account.value?.profile?.id),
    );
    return id == null
        ? const Center(child: CircularProgressIndicator())
        : _ProfileView(id, own: true, key: ValueKey(id));
  }
}

class PublicProfileScreen extends ConsumerWidget {
  const PublicProfileScreen(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _ProfileView(
    id,
    key: ValueKey(id),
    own: id == ref.watch(account.select((user) => user.value?.profile?.id)),
  );
}

class _ProfileView extends ConsumerStatefulWidget {
  const _ProfileView(this.id, {required this.own, super.key});
  final String id;
  final bool own;

  @override
  ConsumerState<_ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends ConsumerState<_ProfileView> {
  var _section = ProfileSection.posts;
  var _offset = 0;

  @override
  Widget build(BuildContext context) {
    final profile = profileDetails(widget.id);
    final section = profileContent((
      id: widget.id,
      section: _section,
      offset: _offset,
    ));
    return ref
        .watch(profile)
        .when(
          skipLoadingOnRefresh: false,
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => FeatureState(
            'No pudimos cargar el perfil',
            'Revisa tu conexión.',
            onRetry: () => ref.invalidate(profile),
          ),
          data: (student) {
            if (student == null) {
              return const FeatureState(
                'Perfil no disponible',
                'No se puede mostrar este perfil.',
              );
            }
            final entries = ref.watch(section);
            return RefreshIndicator(
              onRefresh: () async {
                if (!widget.own) ref.invalidate(connection(widget.id));
                await Future.wait([
                  ref.refresh(profile.future),
                  ref.refresh(section.future),
                ]);
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(Space.lg),
                children: [
                  _ProfileHeader(student),
                  const SizedBox(height: Space.md),
                  if (widget.own)
                    Wrap(
                      spacing: Space.sm,
                      runSpacing: Space.xs,
                      children: [
                        FilledButton.icon(
                          onPressed: () => context.push('/perfil/editar'),
                          icon: const Icon(Icons.edit_outlined),
                          label: const Text('Editar perfil'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => context.push('/amistades'),
                          icon: const Icon(Icons.people_outline),
                          label: const Text('Amistades y solicitudes'),
                        ),
                        TextButton.icon(
                          onPressed: () => context.push('/preferencias'),
                          icon: const Icon(Icons.settings_outlined),
                          label: const Text('Preferencias'),
                        ),
                      ],
                    )
                  else
                    _Relationship(student),
                  const SizedBox(height: Space.lg),
                  Wrap(
                    spacing: Space.sm,
                    children: [
                      for (final choice in ProfileSection.values)
                        if (choice != ProfileSection.history || widget.own)
                          ChoiceChip(
                            label: Text(choice.label),
                            selected: _section == choice,
                            onSelected: (_) => setState(() {
                              _section = choice;
                              _offset = 0;
                            }),
                          ),
                    ],
                  ),
                  const SizedBox(height: Space.sm),
                  if (entries.isLoading)
                    const LinearProgressIndicator()
                  else if (entries.hasError)
                    FeatureState(
                      'No pudimos cargar el contenido',
                      'Revisa tu conexión.',
                      onRetry: () => ref.invalidate(section),
                    )
                  else ...[
                    _Content(
                      _section,
                      entries.asData!.value.take(profilePageSize).toList(),
                    ),
                    PageControls(
                      previous: _offset == 0
                          ? null
                          : () => setState(() => _offset -= profilePageSize),
                      next: entries.asData!.value.length <= profilePageSize
                          ? null
                          : () => setState(() => _offset += profilePageSize),
                    ),
                  ],
                ],
              ),
            );
          },
        );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader(this.student);
  final ProfileDetails student;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Stack(
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 36),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: SizedBox(
                  width: double.infinity,
                  height: 144,
                  child: PrivateProfileImage(
                    kind: ProfileImage.cover,
                    path: student.coverPath,
                    label: 'Portada de ${student.displayName}',
                    placeholder: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            colors.primaryContainer,
                            colors.secondaryContainer,
                          ],
                        ),
                      ),
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: Space.xxl,
                          ),
                          child: Icon(
                            Icons.school_outlined,
                            size: 60,
                            color: colors.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              start: Space.md,
              bottom: 0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.surface,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: ClipOval(
                    child: SizedBox.square(
                      dimension: 72,
                      child: PrivateProfileImage(
                        kind: ProfileImage.avatar,
                        path: student.avatarPath,
                        label: 'Avatar de ${student.displayName}',
                        placeholder: StudentAvatar(student.displayName),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.sm),
        Semantics(
          header: true,
          child: Text(
            student.displayName,
            style: theme.textTheme.headlineMedium,
          ),
        ),
        Text(
          '@${student.nickname}',
          style: theme.textTheme.bodyLarge?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        if (student.bio.isNotEmpty) ...[
          const SizedBox(height: Space.md),
          Text(student.bio),
        ],
        if (student.careerName.isNotEmpty) ...[
          const SizedBox(height: Space.md),
          Text(
            [
              student.careerName,
              if (student.semester case final level?)
                level == 0 ? 'Nivelación' : 'Nivel $level',
            ].join(' · '),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class _Relationship extends ConsumerWidget {
  const _Relationship(this.student);
  final ProfileDetails student;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = connection(student.id);
    final relation = ref.watch(provider);
    final state = relation.asData?.value;
    final actions = switch (state) {
      FriendshipState.none => [ConnectionAction.request],
      FriendshipState.incoming => [
        ConnectionAction.accept,
        ConnectionAction.reject,
      ],
      FriendshipState.outgoing => [ConnectionAction.cancel],
      FriendshipState.friends => [ConnectionAction.remove],
      FriendshipState.declined || null => <ConnectionAction>[],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (relation.isLoading)
          const LinearProgressIndicator()
        else if (relation.hasError)
          TextButton(
            onPressed: () => ref.invalidate(provider),
            child: const Text('Reintentar estado de amistad'),
          )
        else if (state == FriendshipState.incoming)
          const Text('Te envió una solicitud de amistad')
        else if (state == FriendshipState.outgoing)
          const Text('Solicitud enviada')
        else if (state == FriendshipState.friends)
          const Text('Son amigos')
        else if (state == FriendshipState.declined)
          const Text('Solicitud rechazada'),
        Wrap(
          spacing: Space.sm,
          runSpacing: Space.xs,
          children: [
            for (final action in [...actions, ConnectionAction.block])
              ConnectionButton(
                id: student.id,
                name: student.displayName,
                action: action,
                primary:
                    action == ConnectionAction.request ||
                    action == ConnectionAction.accept,
              ),
          ],
        ),
      ],
    );
  }
}

class _Content extends StatelessWidget {
  const _Content(this.section, this.entries);
  final ProfileSection section;
  final List<ProfileEntry> entries;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return FeatureState(
        switch (section) {
          ProfileSection.posts => 'Sin publicaciones visibles',
          ProfileSection.photos => 'Sin fotos visibles',
          ProfileSection.activity => 'Sin eventos vigentes',
          ProfileSection.history => 'Sin eventos en el historial',
        },
        switch (section) {
          ProfileSection.posts =>
            'Las publicaciones que puedas ver aparecerán aquí.',
          ProfileSection.photos =>
            'Aquí aparecen las fotos de las publicaciones visibles.',
          ProfileSection.activity =>
            'Aquí aparecen los eventos compartidos que siguen vigentes.',
          ProfileSection.history =>
            'Aquí puedes volver a los eventos que compartiste y ya terminaron.',
        },
        icon: switch (section) {
          ProfileSection.photos => Icons.photo_library_outlined,
          ProfileSection.posts => Icons.article_outlined,
          _ => Icons.event_outlined,
        },
      );
    }
    if (section == ProfileSection.photos) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 560 ? 4 : 2;
          final width =
              (constraints.maxWidth - (columns - 1) * Space.sm) / columns;
          return Wrap(
            spacing: Space.sm,
            runSpacing: Space.sm,
            children: [
              for (final entry in entries)
                SizedBox.square(
                  dimension: width,
                  child: Material(
                    borderRadius: BorderRadius.circular(16),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        PrivateProfileImage(
                          kind: ProfileImage.publication,
                          path: entry.photoPath,
                          label: 'Foto de la publicación',
                          placeholder: const Center(
                            child: Icon(Icons.image_outlined),
                          ),
                        ),
                        Material(
                          type: MaterialType.transparency,
                          child: InkWell(
                            onTap: () =>
                                context.push('/publicaciones/${entry.id}'),
                            child: Semantics(
                              label: 'Abrir publicación con foto',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      );
    }
    return Column(
      children: [
        for (final entry in entries)
          Card(
            margin: const EdgeInsets.only(bottom: Space.sm),
            child: ListTile(
              leading: Icon(
                entry.eventId == null
                    ? Icons.article_outlined
                    : Icons.event_outlined,
              ),
              title: Text(
                entry.eventTitle ?? entry.body,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                _date(
                  context,
                  entry.eventStart ?? entry.publishedAt,
                  entry.eventId != null,
                ),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(
                entry.eventId == null
                    ? '/publicaciones/${entry.id}'
                    : '/eventos/${entry.eventId}',
              ),
            ),
          ),
      ],
    );
  }

  String _date(BuildContext context, DateTime value, bool includeTime) {
    final local = tz.TZDateTime.from(
      value,
      tz.getLocation('America/Guayaquil'),
    );
    final date = MaterialLocalizations.of(context).formatMediumDate(local);
    return includeTime
        ? '$date · ${TimeOfDay.fromDateTime(local).format(context)}'
        : date;
  }
}
