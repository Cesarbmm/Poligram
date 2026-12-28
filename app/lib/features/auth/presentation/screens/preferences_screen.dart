import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/poligram_theme.dart';
import '../../../../core/errors/user_message.dart';
import '../../../../app/theme/appearance.dart';

import '../providers/account.dart';

class PreferencesScreen extends ConsumerWidget {
  const PreferencesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(appearance);
    final profile = ref.watch(account).value?.profile;
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    void fail(Object error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(userMessage(error))));
      }
    }

    Widget heading(String title) => Semantics(
      header: true,
      child: Text(
        title,
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.bold,
        ),
      ),
    );
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            heading('Apariencia'),
            const SizedBox(height: Space.md),
            LayoutBuilder(
              builder: (context, constraints) {
                final large =
                    MediaQuery.textScalerOf(context).scale(14) > 19 ||
                    constraints.maxWidth < 280;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (mode, title, icon) in [
                      (
                        ThemeMode.system,
                        'Sistema',
                        Icons.brightness_auto_outlined,
                      ),
                      (ThemeMode.light, 'Claro', Icons.light_mode_outlined),
                      (ThemeMode.dark, 'Oscuro', Icons.dark_mode_outlined),
                    ])
                      SizedBox(
                        width: large
                            ? constraints.maxWidth
                            : (constraints.maxWidth - 16) / 3,
                        child: Semantics(
                          selected: current == mode,
                          button: true,
                          child: Material(
                            color: current == mode
                                ? c.primaryContainer
                                : c.surface,
                            clipBehavior: Clip.antiAlias,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(
                                color: current == mode
                                    ? c.primary
                                    : c.outlineVariant,
                              ),
                            ),
                            child: InkWell(
                              onTap: () async {
                                try {
                                  await ref
                                      .read(appearance.notifier)
                                      .choose(mode);
                                } catch (error) {
                                  fail(error);
                                }
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Flex(
                                  direction: large
                                      ? Axis.horizontal
                                      : Axis.vertical,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      icon,
                                      color: current == mode
                                          ? c.primary
                                          : c.onSurfaceVariant,
                                    ),
                                    const SizedBox(height: 7, width: 12),
                                    Text(
                                      title,
                                      style: theme.textTheme.labelLarge,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 30),
            heading('Mi cuenta'),
            const SizedBox(height: Space.sm),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.verified_user_outlined, color: c.primary),
              title: Text('@${profile?.nickname ?? ''}'),
              subtitle: const Text('Correo de la EPN verificado'),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.interests_outlined),
              title: const Text('Mis intereses'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/preferencias/intereses'),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.logout_rounded),
              textColor: c.error,
              iconColor: c.error,
              title: const Text('Cerrar sesión'),
              onTap: () async {
                try {
                  await ref.read(account.notifier).signOut();
                } catch (error) {
                  fail(error);
                }
              },
            ),
            if (kDebugMode) ...[
              const Divider(height: 36),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.code_rounded),
                title: const Text('Catálogo de componentes'),
                onTap: () => context.push('/desarrollo/componentes'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
