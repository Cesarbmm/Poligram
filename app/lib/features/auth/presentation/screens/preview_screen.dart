import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/catalog.dart';
import '../providers/account.dart';
import '../providers/preview.dart';
import '../widgets/entry_ui.dart';
import 'onboarding_screen.dart';
import 'welcome.dart';

/// A distinct container, with no parent, session, Supabase or device store.
class PreviewScreen extends StatefulWidget {
  const PreviewScreen({super.key});
  @override
  State<PreviewScreen> createState() => _PreviewScreenState();
}

class _PreviewScreenState extends State<PreviewScreen> {
  final flow = PreviewSession();
  final catalog = PreviewCatalog();
  late final scope = ProviderContainer(
    overrides: [
      previewSession.overrideWithValue(flow),
      accountRepository.overrideWith(
        (_) => throw StateError('Vista previa sin cuenta'),
      ),
      progressRepository.overrideWith(
        (_) => throw StateError('Vista previa sin almacenamiento'),
      ),
      careers.overrideWith((_) async => catalog.careers),
      interests.overrideWith((_) async => catalog.interests),
      selectedInterests.overrideWith((_, id) async => <String>{}),
      nicknameCheck.overrideWith((_, name) async => name != 'ocupado'),
    ],
  );

  @override
  void dispose() {
    scope.dispose();
    flow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) return const SizedBox.shrink();
    return UncontrolledProviderScope(
      container: scope,
      child: ValueListenableBuilder(
        valueListenable: flow,
        builder: (context, step, _) => AnimatedSwitcher(
          duration: motion(context, 260),
          switchInCurve: Curves.easeOutCubic,
          layoutBuilder: (current, previous) => Stack(
            fit: StackFit.expand,
            children: [
              for (final page in previous) IgnorePointer(child: page),
              ?current,
            ],
          ),
          child: step == 4
              ? const WelcomeScreen(complete: true)
              : OnboardingScreen(
                  OnboardingStep.values[step - 1],
                  key: ValueKey(step),
                ),
        ),
      ),
    );
  }
}
