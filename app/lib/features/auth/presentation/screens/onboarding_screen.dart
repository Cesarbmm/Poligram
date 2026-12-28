import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/poligram_theme.dart';
import '../../../../core/errors/user_message.dart';
import '../../../../shared/widgets/ui.dart';
import '../../domain/repositories/account_repository.dart';
import '../providers/account.dart';
import '../providers/preview.dart';

import '../../domain/repositories/progress_repository.dart';
import '../widgets/entry_ui.dart';
import '../widgets/study_fields.dart';
import '../widgets/setup_page.dart';
import 'topics.dart';

enum OnboardingStep { identity, academics, interests }

class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen(this.step, {this.edit = false, super.key});
  final OnboardingStep step;
  final bool edit;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preview = kDebugMode ? ref.watch(previewSession) : null;
    if (preview != null) {
      final local = AccountProfile(
        'preview',
        null,
        null,
        preview.draft.career,
        preview.draft.semester,
        false,
      );
      return step == OnboardingStep.interests
          ? TopicsScreen(profile: local, draft: preview.draft)
          : _Details(
              profile: local,
              draft: preview.draft,
              identity: step == OnboardingStep.identity,
            );
    }
    final profile = ref.watch(account).value?.profile;
    if (profile == null) return const SizedBox.shrink();
    if (edit) return TopicsScreen(profile: profile, edit: true);
    final draftProvider = profileDraft((profile.id, step.index));
    return ref
        .watch(draftProvider)
        .when(
          loading: () =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
          error: (_, _) => Scaffold(
            body: FeatureState(
              'No se pudo abrir el borrador',
              'Vuelve a intentarlo para continuar.',
              onRetry: () => ref.invalidate(draftProvider),
            ),
          ),
          data: (draft) => step == OnboardingStep.interests
              ? TopicsScreen(profile: profile, draft: draft)
              : _Details(
                  key: ValueKey((profile.id, step)),
                  profile: profile,
                  draft: draft,
                  identity: step == OnboardingStep.identity,
                ),
        );
  }
}

class _Details extends ConsumerStatefulWidget {
  const _Details({
    required this.identity,
    required this.profile,
    required this.draft,
    super.key,
  });
  final bool identity;
  final AccountProfile profile;
  final ProfileDraft draft;
  @override
  ConsumerState<_Details> createState() => _DetailsState();
}

class _DetailsState extends ConsumerState<_Details> {
  final _form = GlobalKey<FormState>();
  late ProfileDraft _draft = widget.draft;
  late final _name = TextEditingController(
    text: _draft.name ?? widget.profile.displayName,
  );
  late final _nickname = TextEditingController(
    text: _draft.nickname ?? widget.profile.nickname,
  );
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _nickname.dispose();
    super.dispose();
  }

  void _change(ProfileDraft next) {
    setState(() {
      _draft = next;
      _error = null;
    });
    final preview = kDebugMode ? ref.read(previewSession) : null;
    if (preview != null) {
      preview.draft = next;
      return;
    }
    ref.read(draftWriter).save(widget.profile.id, next);
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final preview = kDebugMode ? ref.read(previewSession) : null;
    if (preview != null) {
      preview.draft = _draft;
      preview.next();
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final controller = ref.read(account.notifier);
    try {
      if (widget.identity) {
        await controller.saveIdentity(_name.text, _nickname.text);
      } else {
        await controller.saveAcademics(
          _draft.career ?? widget.profile.careerId!,
          _draft.unit == null ? widget.profile.semester : _draft.semester,
        );
      }
      if (mounted) {
        context.go(
          widget.identity ? '/onboarding/estudios' : '/onboarding/intereses',
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = userMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final identity = widget.identity;
    final c = Theme.of(context).colorScheme;
    final handle = _nickname.text.trim().toLowerCase();
    final check = identity && isNickname(handle)
        ? ref.watch(nicknameCheck(handle))
        : null;
    final available = check?.value;
    final catalog = identity ? null : ref.watch(careers);
    final selected = _draft.unit == null
        ? widget.profile.careerId
        : _draft.career;
    final level = _draft.unit == null
        ? widget.profile.semester
        : _draft.semester;
    final validCareer =
        catalog?.value?.any(
          (choice) =>
              choice.id == selected &&
              (choice.accepts(level) ||
                  (choice.id == widget.profile.careerId &&
                      level == widget.profile.semester)) &&
              (_draft.unit == null || choice.unitId == _draft.unit),
        ) ??
        false;
    final canSave = identity ? available != false : validCareer;
    void update(String _) =>
        _change(_draft.identity(_name.text, _nickname.text));
    return SetupPage(
      step: identity ? 1 : 2,
      busy: _busy,
      child: EntryBody(
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (identity) ...[
                if (MediaQuery.viewInsetsOf(context).bottom == 0)
                  const EntryHeading(
                    '¿Cómo te llamas?',
                    'Así te encontrarán en la Poli. Tu correo es privado.',
                  ),
                const InputLabel('Nombre visible'),
                Semantics(
                  label: 'Nombre visible',
                  child: TextFormField(
                    controller: _name,
                    readOnly: _busy,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 80,
                    textInputAction: TextInputAction.next,
                    onChanged: update,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.person_outline_rounded),
                      hintText: 'Tu nombre',
                      counterText: '',
                    ),
                    validator: (text) {
                      final name = text?.trim() ?? '';
                      if (name.runes.length < 2 || name.runes.length > 80) {
                        return 'Usa entre 2 y 80 caracteres.';
                      }
                      if (name.contains('@')) {
                        return 'Usa tu nombre en lugar del correo.';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(height: 18),
                const InputLabel('Nickname'),
                Semantics(
                  label: 'Nickname',
                  child: TextFormField(
                    controller: _nickname,
                    readOnly: _busy,
                    autocorrect: false,
                    enableSuggestions: false,
                    maxLength: 24,
                    onChanged: update,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(
                        Icons.alternate_email_rounded,
                        size: 21,
                      ),
                      hintText: 'tu_nickname',
                      counterText: '',
                      suffixIcon: check?.isLoading == true
                          ? const Padding(
                              padding: EdgeInsets.all(15),
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : available == true
                          ? TweenAnimationBuilder<double>(
                              duration: motion(context, 290),
                              curve: Curves.easeOutBack,
                              tween: Tween(begin: .4, end: 1),
                              builder: (_, v, child) =>
                                  Transform.scale(scale: v, child: child),
                              child: Icon(
                                Icons.check_circle_rounded,
                                color: Theme.of(context)
                                    .extension<PoligramColors>()!
                                    .success,
                              ),
                            )
                          : null,
                    ),
                    validator: (value) => isNickname(value ?? '') ? null : 'Usa de 3 a 24 letras sin tildes, números o guiones bajos.',
                    onFieldSubmitted: (_) {
                      if (canSave) _save();
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    available == false
                        ? 'Ese nickname ya está en uso.'
                        : available == true
                        ? '@$handle está disponible.'
                        : check?.hasError == true
                        ? 'No pudimos comprobarlo. Vuelve a intentarlo al continuar.'
                        : check?.isLoading == true
                        ? 'Comprobando disponibilidad…'
                        : 'Letras sin tildes, números y guion bajo.',
                    style: TextStyle(
                      fontSize: 13,
                      color: available == false
                          ? c.error
                          : available == true
                          ? Theme.of(context)
                                .extension<PoligramColors>()!
                                .success
                          : c.onSurfaceVariant,
                    ),
                  ),
                ),
              ] else ...[
                const EntryHeading(
                  'Tus estudios',
                  'Conecta con estudiantes de tu carrera y facultad.',
                ),
                catalog!.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, _) => FeatureState(
                    'Catálogo no disponible',
                    'Revisa tu conexión.',
                    onRetry: () => ref.invalidate(careers),
                  ),
                  data: (choices) => StudyFields(
                    choices: choices,
                    draft: _draft,
                    profile: widget.profile,
                    busy: _busy,
                    onChange: _change,
                  ),
                ),
              ],
              if (_error case final message?)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: InlineError(message),
                ),
              const SizedBox(height: 24),
              PrimaryAction('Continuar', canSave ? _save : null, busy: _busy),
            ],
          ),
        ),
      ),
    );
  }
}
