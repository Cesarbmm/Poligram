import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/poligram_theme.dart';
import '../../../../shared/widgets/page_controls.dart';
import '../../../../shared/widgets/ui.dart';
import '../../domain/repositories/social_repository.dart';
import '../providers/discovery.dart';
import '../widgets/connection_button.dart';

class ConnectionsScreen extends ConsumerStatefulWidget {
  const ConnectionsScreen({super.key});

  @override
  ConsumerState<ConnectionsScreen> createState() => _ConnectionsScreenState();
}

class _ConnectionsScreenState extends ConsumerState<ConnectionsScreen> {
  var _section = ConnectionList.incoming;
  var _offset = 0;

  @override
  Widget build(BuildContext context) {
    final page = connections((section: _section, offset: _offset));
    final results = ref.watch(page);
    final items = results.asData?.value ?? const <DiscoveryPerson>[];
    final actions = switch (_section) {
      ConnectionList.incoming => [
        ConnectionAction.accept,
        ConnectionAction.reject,
      ],
      ConnectionList.outgoing => [ConnectionAction.cancel],
      ConnectionList.friends => [ConnectionAction.remove],
      ConnectionList.blocked => [ConnectionAction.unblock],
    };
    return RefreshIndicator(
      onRefresh: () => ref.refresh(page.future),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(Space.lg),
        children: [
          Wrap(
            spacing: Space.sm,
            children: [
              for (final section in ConnectionList.values)
                ChoiceChip(
                  label: Text(section.label),
                  selected: section == _section,
                  onSelected: (_) => setState(() {
                    _section = section;
                    _offset = 0;
                  }),
                ),
            ],
          ),
          const SizedBox(height: Space.md),
          if (results.isLoading)
            const LinearProgressIndicator()
          else if (results.hasError)
            FeatureState(
              'No pudimos cargar la lista',
              'Revisa tu conexión.',
              onRetry: () => ref.invalidate(page),
            )
          else if (items.isEmpty)
            FeatureState(
              switch (_section) {
                ConnectionList.incoming => 'Sin solicitudes recibidas',
                ConnectionList.outgoing => 'Sin solicitudes enviadas',
                ConnectionList.friends => 'Todavía no tienes amistades',
                ConnectionList.blocked => 'Sin personas bloqueadas',
              },
              _section == ConnectionList.friends
                  ? 'Encuentra estudiantes de la EPN en Explorar.'
                  : 'Las novedades de esta lista aparecerán aquí.',
              icon: Icons.people_outline,
            )
          else
            for (final person in items.take(socialPageSize))
              Card(
                margin: const EdgeInsets.only(bottom: Space.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ListTile(
                      leading: StudentAvatar(person.displayName),
                      titleTextStyle: Theme.of(context).textTheme.titleMedium,
                      title: Text(person.displayName),
                      subtitle: Text('@${person.nickname}'),
                      trailing: _section == ConnectionList.blocked
                          ? null
                          : const Icon(Icons.chevron_right),
                      onTap: _section == ConnectionList.blocked
                          ? null
                          : () async {
                              await context.push('/personas/${person.id}');
                              if (mounted) ref.invalidate(page);
                            },
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        Space.md,
                        0,
                        Space.md,
                        Space.sm,
                      ),
                      child: Wrap(
                        spacing: Space.sm,
                        children: [
                          for (final action in actions)
                            ConnectionButton(
                              id: person.id,
                              name: person.displayName,
                              action: action,
                              primary: action == ConnectionAction.accept,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          if (!results.isLoading && !results.hasError)
            PageControls(
              previous: _offset == 0
                  ? null
                  : () => setState(() => _offset -= socialPageSize),
              next: items.length <= socialPageSize
                  ? null
                  : () => setState(() => _offset += socialPageSize),
            ),
        ],
      ),
    );
  }
}
