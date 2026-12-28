import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/user_message.dart';
import '../providers/account.dart';
import '../providers/preview.dart';
import 'art.dart';
import 'header.dart';

class SetupPage extends ConsumerWidget {
  const SetupPage({
    required this.child,
    required this.step,
    this.busy = false,
    this.onSkip,
    super.key,
  });
  final Widget child;
  final int step;
  final bool busy;
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preview = kDebugMode ? ref.watch(previewSession) : null;
    final scene = [Scene.identity, Scene.studies, Scene.topics][step - 1];
    void close() =>
        context.canPop() ? context.pop() : context.go('/bienvenida');
    void back() {
      if (preview != null) {
        if (step == 1) {
          close();
        } else {
          preview.previous();
        }
      } else {
        context.go(
          step == 3 ? '/onboarding/estudios' : '/onboarding/identidad',
        );
      }
    }

    Future<void> signOut() async {
      try {
        await ref.read(account.notifier).signOut();
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(userMessage(e))));
        }
      }
    }

    return PopScope(
      canPop: !busy && step == 1,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !busy && step > 1) back();
      },
      child: EntryHeader(
        scene: scene,
        preview: preview != null,
        step: step,
        leading: step == 1
            ? null
            : BackButton(color: scene.ink, onPressed: busy ? () {} : back),
        action: step == 3
            ? TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: scene.ink,
                  disabledForegroundColor: scene.ink,
                ),
                onPressed: busy ? null : onSkip,
                child: const Text('Omitir'),
              )
            : IconButton(
                color: scene.ink,
                tooltip: preview != null
                    ? 'Salir de la vista previa'
                    : 'Cerrar sesión',
                icon: Icon(
                  preview != null ? Icons.close_rounded : Icons.logout_rounded,
                ),
                onPressed: busy
                    ? null
                    : preview != null
                    ? close
                    : signOut,
              ),
        child: child,
      ),
    );
  }
}
