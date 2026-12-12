import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/poligram_theme.dart';
import '../../../../shared/widgets/ui.dart';
import '../providers/discovery.dart';

class DiscoveryScreen extends ConsumerWidget {
  const DiscoveryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(people)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => FeatureState(
          'No pudimos cargar las sugerencias',
          'Revisa tu conexión.',
          onRetry: () => ref.invalidate(people),
        ),
        data: (results) => results.isEmpty
            ? const FeatureState(
                'Aún no hay sugerencias',
                'Vuelve cuando haya más estudiantes en Poligram.',
                icon: Icons.people_outline,
              )
            : RefreshIndicator(
                onRefresh: () => ref.refresh(people.future),
                child: ListView(
                  padding: const EdgeInsets.all(Space.lg),
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    Text(
                      'Personas sugeridas',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: Space.md),
                    for (final student in results)
                      Card(
                        child: ListTile(
                          leading: StudentAvatar(student.displayName),
                          title: Text(student.displayName),
                          subtitle: Text(
                            student.reasons.isEmpty
                                ? '@${student.nickname}'
                                : student.reasons.join(' · '),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => context.push('/personas/${student.id}'),
                        ),
                      ),
                  ],
                ),
              ),
      );
}
