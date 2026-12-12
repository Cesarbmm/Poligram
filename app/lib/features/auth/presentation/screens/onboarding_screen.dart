import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/poligram_theme.dart';
import '../../../../core/errors/user_message.dart';
import '../../../../shared/widgets/ui.dart';
import '../../domain/repositories/account_repository.dart';
import '../providers/account.dart';
import 'access_screens.dart';

enum OnboardingStep { identity, academics, interests }

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen(this.step, {this.edit = false, super.key});
  final OnboardingStep step;
  final bool edit;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _nickname = TextEditingController();
  final _interests = <String>{};
  bool _initialized = false;
  bool _busy = false;
  String? _error;
  String? _unit;
  String? _career;
  int? _semester;

  @override
  void dispose() {
    _name.dispose();
    _nickname.dispose();
    super.dispose();
  }

  Future<void> _save(Future<void> Function() operation) async {
    if (_busy || !(_form.currentState?.validate() ?? true)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await operation();
      if (mounted && widget.edit) context.pop();
    } catch (error) {
      if (mounted) setState(() => _error = userMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _button(String label, VoidCallback? action) => Padding(
    padding: const EdgeInsets.only(top: Space.lg),
    child: FilledButton(
      onPressed: _busy ? null : action,
      child: Text(_busy ? 'Guardando…' : label),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(account).value?.profile;
    final controller = ref.read(account.notifier);
    final (title, help) = switch (widget.step) {
      OnboardingStep.identity => (
        'Tu identidad',
        'Elige cómo te encontrarán otros estudiantes.',
      ),
      OnboardingStep.academics => (
        'Tus estudios',
        'Selecciona tu unidad académica, carrera y semestre.',
      ),
      OnboardingStep.interests => (
        'Tus intereses',
        'Elige temas para personalizar tu inicio. Puedes cambiarlos en Preferencias.',
      ),
    };
    final fields = switch (widget.step) {
      OnboardingStep.identity => _identity(profile, controller),
      OnboardingStep.academics => _academics(ref.watch(careers), controller),
      OnboardingStep.interests => _topics(profile, controller),
    };
    return EntryPage(
      back: widget.edit,
      actions: widget.edit
          ? null
          : [
              TextButton(
                onPressed: _busy ? null : () => _save(controller.signOut),
                child: const Text('Cerrar sesión'),
              ),
            ],
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            EntryHeading(title, help),
            if (!widget.edit) ...[
              Semantics(
                label: 'Paso ${widget.step.index + 1} de 3',
                child: LinearProgressIndicator(
                  value: (widget.step.index + 1) / 3,
                ),
              ),
              const SizedBox(height: Space.xl),
            ],
            if (_error case final message?) ...[
              InlineError(message),
              const SizedBox(height: Space.lg),
            ],
            ...fields,
          ],
        ),
      ),
    );
  }

  List<Widget> _identity(
    AccountProfile? profile,
    AccountController controller,
  ) {
    if (!_initialized) {
      _name.text = profile?.displayName ?? '';
      _nickname.text = profile?.nickname ?? '';
      _initialized = true;
    }
    return [
      TextFormField(
        controller: _name,
        textCapitalization: TextCapitalization.words,
        maxLength: 80,
        textInputAction: TextInputAction.next,
        decoration: const InputDecoration(labelText: 'Nombre visible'),
        validator: (text) => (text?.trim().length ?? 0) >= 2
            ? null
            : 'Escribe tu nombre visible.',
      ),
      const SizedBox(height: Space.md),
      TextFormField(
        controller: _nickname,
        autocorrect: false,
        maxLength: 24,
        decoration: const InputDecoration(
          prefixText: '@',
          labelText: 'Nickname',
          helperText: 'Letras, números y guion bajo',
        ),
        validator: (text) => isNickname(text ?? '')
            ? null
            : 'Usa de 3 a 24 letras, números o guiones bajos.',
      ),
      _button(
        'Continuar',
        () => _save(() => controller.saveIdentity(_name.text, _nickname.text)),
      ),
    ];
  }

  List<Widget> _academics(
    AsyncValue<List<Career>> results,
    AccountController controller,
  ) => results.when(
    loading: () => const [Center(child: CircularProgressIndicator())],
    error: (_, _) => [
      FeatureState(
        'Catálogo no disponible',
        'Revisa tu conexión.',
        onRetry: () => ref.invalidate(careers),
      ),
    ],
    data: (choices) {
      final units = {for (final c in choices) c.unitId: c.unit};
      final orderedUnits = units.entries.toList()
        ..sort((a, b) => a.value.compareTo(b.value));
      return [
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: _unit,
          decoration: const InputDecoration(
            labelText: 'Facultad o unidad académica',
          ),
          items: [
            for (final u in orderedUnits)
              DropdownMenuItem(
                value: u.key,
                child: Text(u.value, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: _busy
              ? null
              : (value) => setState(() {
                  _unit = value;
                  _career = null;
                }),
        ),
        const SizedBox(height: Space.lg),
        DropdownButtonFormField<String>(
          key: ValueKey(_unit),
          isExpanded: true,
          initialValue: _career,
          decoration: const InputDecoration(labelText: 'Carrera'),
          items: [
            for (final c in choices.where((c) => c.unitId == _unit))
              DropdownMenuItem(
                value: c.id,
                child: Text(
                  c.dual ? '${c.name} (dual)' : c.name,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: _unit == null || _busy
              ? null
              : (value) => setState(() => _career = value),
        ),
        const SizedBox(height: Space.lg),
        DropdownButtonFormField<int>(
          isExpanded: true,
          initialValue: _semester,
          decoration: const InputDecoration(labelText: 'Semestre'),
          items: [
            for (var i = 1; i <= 12; i++)
              DropdownMenuItem(value: i, child: Text('$i')),
          ],
          onChanged: _busy
              ? null
              : (value) => setState(() => _semester = value),
        ),
        _button(
          'Continuar',
          _career == null || _semester == null
              ? null
              : () =>
                    _save(() => controller.saveAcademics(_career!, _semester!)),
        ),
      ];
    },
  );

  List<Widget> _topics(AccountProfile? profile, AccountController controller) {
    final results = ref.watch(interests);
    final previous = profile == null
        ? null
        : ref.watch(selectedInterests(profile.id));
    if (previous?.hasError == true || results.hasError) {
      return [
        FeatureState(
          'Intereses no disponibles',
          'Revisa tu conexión.',
          onRetry: () {
            ref.invalidate(interests);
            if (profile != null) ref.invalidate(selectedInterests(profile.id));
          },
        ),
      ];
    }
    if (previous == null || previous.isLoading || results.isLoading) {
      return const [Center(child: CircularProgressIndicator())];
    }
    if (!_initialized) {
      _interests.addAll(previous.requireValue);
      _initialized = true;
    }
    const groups = {
      'academic': 'Académicos',
      'sports': 'Deportes',
      'culture': 'Cultura',
      'hobbies': 'Hobbies',
      'campus': 'Vida universitaria',
    };
    return [
      for (final group in groups.entries) ...[
        Text(group.value, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: Space.xs),
        Wrap(
          spacing: Space.sm,
          children: [
            for (final topic in results.requireValue.where(
              (topic) => topic.category == group.key,
            ))
              FilterChip(
                label: Text(topic.name),
                selected: _interests.contains(topic.id),
                onSelected: _busy
                    ? null
                    : (selected) => setState(() {
                        if (selected) {
                          _interests.add(topic.id);
                        } else {
                          _interests.remove(topic.id);
                        }
                      }),
              ),
          ],
        ),
        const SizedBox(height: Space.lg),
      ],
      _button(
        widget.edit
            ? 'Guardar intereses'
            : _interests.isEmpty
            ? 'Continuar sin intereses'
            : 'Entrar a Poligram',
        () => _save(
          () => controller.saveInterests(_interests, complete: !widget.edit),
        ),
      ),
    ];
  }
}
