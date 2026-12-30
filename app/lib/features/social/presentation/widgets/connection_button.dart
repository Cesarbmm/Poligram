import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/repositories/social_repository.dart';
import '../providers/discovery.dart';

class ConnectionButton extends ConsumerWidget {
  const ConnectionButton({
    required this.id,
    required this.name,
    required this.action,
    this.primary = false,
    super.key,
  });

  final String id;
  final String name;
  final ConnectionAction action;
  final bool primary;

  String get _label => switch (action) {
    ConnectionAction.request => 'Añadir amistad',
    ConnectionAction.accept => 'Aceptar',
    ConnectionAction.reject => 'Rechazar',
    ConnectionAction.cancel => 'Cancelar solicitud',
    ConnectionAction.remove => 'Quitar amistad',
    ConnectionAction.block => 'Bloquear',
    ConnectionAction.unblock => 'Desbloquear',
  };

  Future<void> _apply(BuildContext context, WidgetRef ref) async {
    final message = switch (action) {
      ConnectionAction.block => 'Dejarán de verse en Explorar y se restringirán las interacciones entre ambos. Si hay una amistad o una solicitud, se eliminará.',
      ConnectionAction.remove =>
        'Si quieren volver a conectar, tendrán que enviar una nueva solicitud.',
      _ => null,
    };
    if (message != null) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: Text('¿$_label a $name?'),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Volver'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(_label),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
    }
    try {
      await ref.read(connectionActions(id).notifier).apply(action);
    } on Exception {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No pudimos actualizar la relación. Revisa su estado e inténtalo de nuevo.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final busy = ref.watch(connectionActions(id));
    final run = busy ? null : () => _apply(context, ref);
    return primary
        ? FilledButton(onPressed: run, child: Text(_label))
        : OutlinedButton(onPressed: run, child: Text(_label));
  }
}
