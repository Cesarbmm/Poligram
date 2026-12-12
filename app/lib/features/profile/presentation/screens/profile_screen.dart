import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/appearance.dart';
import '../../../../app/theme/poligram_theme.dart';
import '../../../../core/errors/user_message.dart';
import '../../../../shared/widgets/ui.dart';
import '../../../auth/presentation/providers/account.dart';
import '../../../social/presentation/providers/discovery.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(account).value?.profile;
    if (profile == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return ListView(
      padding: const EdgeInsets.all(Space.lg),
      children: [
        Card(
          child: ListTile(
            leading: StudentAvatar(profile.displayName ?? ''),
            title: Text(profile.displayName ?? ''),
            subtitle: Text('@${profile.nickname ?? ''}'),
          ),
        ),
        const SizedBox(height: Space.lg),
        ListTile(
          leading: const Icon(Icons.settings_outlined),
          title: const Text('Preferencias'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/preferencias'),
        ),
      ],
    );
  }
}

class PublicProfileScreen extends ConsumerWidget {
  const PublicProfileScreen(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(person(id))
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => FeatureState(
          'Perfil no disponible',
          'Revisa tu conexión.',
          onRetry: () => ref.invalidate(person(id)),
        ),
        data: (student) => student == null
            ? const FeatureState(
                'Perfil no disponible',
                'No se puede mostrar este perfil.',
              )
            : ListView(
                padding: const EdgeInsets.all(Space.lg),
                children: [
                  Card(
                    child: ListTile(
                      leading: StudentAvatar(student.displayName),
                      title: Text(student.displayName),
                      subtitle: Text('@${student.nickname}'),
                    ),
                  ),
                ],
              ),
      );
}

class PreferencesScreen extends ConsumerWidget {
  const PreferencesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(appearance);
    return ListView(
      padding: const EdgeInsets.all(Space.lg),
      children: [
        Text('Apariencia', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: Space.md),
        RadioGroup<ThemeMode>(
          groupValue: current,
          onChanged: (mode) async {
            if (mode == null) return;
            try {
              await ref.read(appearance.notifier).choose(mode);
            } catch (error) {
              if (context.mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(userMessage(error))));
              }
            }
          },
          child: const Column(
            children: [
              RadioListTile(
                value: ThemeMode.system,
                title: Text('Según el sistema'),
              ),
              RadioListTile(value: ThemeMode.light, title: Text('Claro')),
              RadioListTile(value: ThemeMode.dark, title: Text('Oscuro')),
            ],
          ),
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.interests_outlined),
          title: const Text('Mis intereses'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/preferencias/intereses'),
        ),
        if (kDebugMode)
          ListTile(
            title: const Text('Catálogo de componentes'),
            onTap: () => context.push('/desarrollo/componentes'),
          ),
        ListTile(
          leading: const Icon(Icons.logout),
          title: const Text('Cerrar sesión'),
          onTap: () async {
            try {
              await ref.read(account.notifier).signOut();
            } catch (error) {
              if (context.mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(userMessage(error))));
              }
            }
          },
        ),
      ],
    );
  }
}
