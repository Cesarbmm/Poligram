import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/poligram_theme.dart';
import '../../../../core/errors/user_message.dart';
import '../../../../shared/widgets/ui.dart';
import '../../domain/repositories/account_repository.dart';
import '../providers/account.dart';

import '../widgets/entry_ui.dart';
import '../widgets/preview_hold.dart';

enum EntryKind { signIn, register, recover, newPassword }

class CredentialsScreen extends ConsumerStatefulWidget {
  const CredentialsScreen(this.kind, {this.email, super.key});
  final EntryKind kind;
  final String? email;
  @override
  ConsumerState<CredentialsScreen> createState() => _CredentialsScreenState();
}

class _CredentialsScreenState extends ConsumerState<CredentialsScreen> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.email);
  final _password = TextEditingController();
  bool _busy = false;
  bool _visible = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final journey = ref.read(authJourney.notifier);
    final email = _email.text;
    try {
      switch (widget.kind) {
        case EntryKind.signIn:
          await ref.read(account.notifier).signIn(email, _password.text);
        case EntryKind.register:
          await journey.register(email, _password.text);
        case EntryKind.recover:
          await journey.send(email, CodePurpose.recovery);
        case EntryKind.newPassword:
          await journey.updatePassword(_password.text);
      }
      if (widget.kind != EntryKind.recover) TextInput.finishAutofillContext();
      if (!mounted) return;
      if (widget.kind == EntryKind.register ||
          widget.kind == EntryKind.recover) {
        _password.clear();
        context.push('/verificar');
      } else if (widget.kind == EntryKind.newPassword) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Contraseña actualizada.')),
        );
      }
    } on UnconfirmedEmail {
      if (mounted) _pending();
    } catch (error) {
      if (mounted) setState(() => _error = userMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _pending() {
    context.push(
      '/verificar',
      extra: (
        email: _email.text,
        purpose: widget.kind == EntryKind.recover
            ? CodePurpose.recovery
            : CodePurpose.registration,
      ),
    );
  }

  Future<void> _cancel() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(account.notifier).signOut();
    } catch (error) {
      if (mounted) setState(() => _error = userMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final kind = widget.kind;
    final login = kind == EntryKind.signIn;
    final newPassword = kind == EntryKind.newPassword;
    final recover = kind == EntryKind.recover;
    final (title, helper, action, icon) = switch (kind) {
      EntryKind.signIn => (
        'Inicia sesión',
        'Usa tu correo de la EPN y tu clave de Poligram.',
        'Entrar',
        Icons.login_rounded,
      ),
      EntryKind.register => (
        'Crea tu cuenta',
        'Confirmamos tu correo para mantener Poligram dentro de la EPN.',
        'Enviar código',
        Icons.person_add_alt_1_rounded,
      ),
      EntryKind.recover => (
        'Recupera tu acceso',
        'Si tienes una cuenta, recibirás un código para cambiar tu contraseña de Poligram.',
        'Enviar código',
        Icons.key_rounded,
      ),
      EntryKind.newPassword => (
        'Nueva contraseña',
        'Elige una clave diferente a la anterior, solo para Poligram.',
        'Guardar contraseña',
        Icons.lock_reset_rounded,
      ),
    };
    final theme = Theme.of(context);
    final enlarged = MediaQuery.textScalerOf(context).scale(16) > 20;
    return EntryPage(
      symbol: icon,
      busy: _busy,
      onBack: newPassword ? _cancel : null,
      child: AutofillGroup(
        onDisposeAction: AutofillContextAction.cancel,
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (MediaQuery.viewInsetsOf(context).bottom == 0)
                EntryHeading(title, helper),
              if (!newPassword) ...[
                const InputLabel('Correo institucional'),
                Semantics(
                  label: 'Correo institucional',
                  child: TextFormField(
                    controller: _email,
                    readOnly: _busy,
                    autocorrect: false,
                    autofillHints: const [
                      AutofillHints.username,
                      AutofillHints.email,
                    ],
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: recover
                        ? TextInputAction.done
                        : TextInputAction.next,
                    decoration: InputDecoration(
                      prefixIcon: enlarged
                          ? null
                          : const Icon(Icons.alternate_email_rounded, size: 20),
                      hintText: enlarged ? '@epn.edu.ec' : 'nombre@epn.edu.ec',
                    ),
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    validator: (text) => isInstitutionalEmail(text ?? '')
                        ? null
                        : 'Ingresa un correo @epn.edu.ec.',
                    onChanged: (_) {
                      if (_error != null) setState(() => _error = null);
                    },
                    onFieldSubmitted: recover ? (_) => _submit() : null,
                  ),
                ),
                const SizedBox(height: Space.lg),
              ],
              if (!recover) ...[
                InputLabel(login ? 'Contraseña' : 'Contraseña de Poligram'),
                Semantics(
                  label: 'Contraseña de Poligram',
                  child: TextFormField(
                    controller: _password,
                    readOnly: _busy,
                    obscureText: !_visible,
                    autocorrect: false,
                    enableSuggestions: false,
                    keyboardType: TextInputType.visiblePassword,
                    autofillHints: [
                      login
                          ? AutofillHints.password
                          : AutofillHints.newPassword,
                    ],
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      hintText: enlarged
                          ? 'Tu clave'
                          : login
                          ? 'Tu contraseña'
                          : 'Mínimo 12 caracteres',
                      helperText: enlarged && !login
                          ? 'Mínimo 12 caracteres'
                          : null,
                      helperStyle: TextStyle(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      prefixIcon: enlarged
                          ? null
                          : const Icon(Icons.lock_outline_rounded, size: 20),
                      suffixIcon: IconButton(
                        tooltip: _visible
                            ? 'Ocultar contraseña'
                            : 'Mostrar contraseña',
                        onPressed: () => setState(() => _visible = !_visible),
                        icon: Icon(
                          _visible
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 22,
                        ),
                      ),
                    ),
                    autovalidateMode: login
                        ? AutovalidateMode.disabled
                        : AutovalidateMode.onUserInteraction,
                    validator: (text) =>
                        (text?.runes.length ?? 0) >= (login ? 1 : 12)
                        ? null
                        : login
                        ? 'Ingresa tu contraseña.'
                        : 'Usa al menos 12 caracteres.',
                    onChanged: (_) {
                      if (_error != null) setState(() => _error = null);
                    },
                    onFieldSubmitted: (_) => _submit(),
                  ),
                ),
                if (kind == EntryKind.register)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Usa una clave distinta a la de tu correo institucional.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
              if (login)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _busy
                        ? null
                        : () => context.push('/recuperar', extra: _email.text),
                    child: const Text('Olvidé mi contraseña'),
                  ),
                ),
              if (_error case final message?)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: InlineError(message),
                ),
              SizedBox(height: login ? 8 : 20),
              PrimaryAction(action, _submit, busy: _busy),
              const SizedBox(height: 12),
              if (login)
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text('¿Aún no tienes cuenta?'),
                    CreateAccountButton(
                      compact: true,
                      email: _email.text,
                      busy: _busy,
                    ),
                  ],
                )
              else if (newPassword)
                TextButton(
                  onPressed: _busy ? null : _cancel,
                  child: const Text('Cancelar recuperación'),
                )
              else
                TextButton(
                  onPressed: _busy ? null : _pending,
                  child: const Text('Ya tengo un código'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
