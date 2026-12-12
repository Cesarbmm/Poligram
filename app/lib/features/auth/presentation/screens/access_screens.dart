import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/poligram_theme.dart';
import '../../../../core/errors/user_message.dart';
import '../../../../shared/widgets/ui.dart';
import '../../domain/repositories/account_repository.dart';
import '../providers/account.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return EntryPage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Align(alignment: Alignment.centerLeft, child: Brand()),
          const SizedBox(height: Space.xxl),
          Container(
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            padding: const EdgeInsets.all(Space.xxl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.people_alt_outlined,
                  size: 42,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: Space.xl),
                Text(
                  'Encuentra tu gente en la Poli',
                  style: theme.textTheme.headlineLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: Space.md),
                Text(
                  'Conoce estudiantes, comparte lo que haces y descubre planes en el campus.',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.xxl),
          FilledButton(
            onPressed: () => context.push('/login'),
            child: const Text('Iniciar sesión'),
          ),
          const SizedBox(height: Space.md),
          OutlinedButton(
            onPressed: () => context.push('/registro'),
            child: const Text('Crear cuenta'),
          ),
        ],
      ),
    );
  }
}

enum EntryKind { signIn, register, recover, newPassword }

class CredentialsScreen extends ConsumerStatefulWidget {
  const CredentialsScreen(this.kind, {super.key});
  final EntryKind kind;

  @override
  ConsumerState<CredentialsScreen> createState() => _CredentialsScreenState();
}

class _CredentialsScreenState extends ConsumerState<CredentialsScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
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
    setState(() {
      _busy = true;
      _error = null;
    });
    final controller = ref.read(account.notifier);
    final journey = ref.read(authJourney.notifier);
    try {
      switch (widget.kind) {
        case EntryKind.signIn:
          await controller.signIn(_email.text, _password.text);
        case EntryKind.register:
          await controller.register(_email.text, _password.text);
          if (!mounted) return;
          journey.challenge(_email.text, CodePurpose.registration);
          context.push('/verificar');
        case EntryKind.recover:
          await controller.sendCode(_email.text, CodePurpose.recovery);
          if (!mounted) return;
          journey.challenge(_email.text, CodePurpose.recovery);
          context.push('/verificar');
        case EntryKind.newPassword:
          await controller.updatePassword(_password.text);
          await journey.clear();
      }
    } catch (error) {
      if (mounted) setState(() => _error = userMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final kind = widget.kind;
    final (title, helper, action) = switch (kind) {
      EntryKind.signIn => (
        'Inicia sesión',
        'Usa tu correo institucional para entrar a Poligram.',
        'Entrar',
      ),
      EntryKind.register => (
        'Crea tu cuenta',
        'Enviaremos un código al correo institucional que ingreses.',
        'Enviar código',
      ),
      EntryKind.recover => (
        'Recupera tu acceso',
        'Te enviaremos un código para cambiar tu contraseña.',
        'Enviar código',
      ),
      EntryKind.newPassword => (
        'Nueva contraseña',
        'Usa al menos 12 caracteres.',
        'Guardar contraseña',
      ),
    };
    return EntryPage(
      back: kind != EntryKind.newPassword,
      child: AutofillGroup(
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              EntryHeading(title, helper),
              if (kind != EntryKind.newPassword) ...[
                TextFormField(
                  controller: _email,
                  autofillHints: const [AutofillHints.email],
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: kind == EntryKind.recover
                      ? TextInputAction.done
                      : TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Correo institucional',
                    hintText: 'nombre@epn.edu.ec',
                  ),
                  validator: (text) => isInstitutionalEmail(text ?? '')
                      ? null
                      : 'Ingresa un correo @epn.edu.ec.',
                  onFieldSubmitted: kind == EntryKind.recover
                      ? (_) => _submit()
                      : null,
                ),
                const SizedBox(height: Space.lg),
              ],
              if (kind != EntryKind.recover)
                TextFormField(
                  controller: _password,
                  obscureText: !_visible,
                  autofillHints: [
                    kind == EntryKind.signIn
                        ? AutofillHints.password
                        : AutofillHints.newPassword,
                  ],
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: 'Contraseña',
                    helperText: kind == EntryKind.register
                        ? 'Al menos 12 caracteres'
                        : null,
                    suffixIcon: IconButton(
                      tooltip: _visible
                          ? 'Ocultar contraseña'
                          : 'Mostrar contraseña',
                      onPressed: () => setState(() => _visible = !_visible),
                      icon: Icon(
                        _visible
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                    ),
                  ),
                  validator: (text) =>
                      (text?.length ?? 0) >= (kind == EntryKind.signIn ? 1 : 12)
                      ? null
                      : (kind == EntryKind.signIn
                            ? 'Ingresa tu contraseña.'
                            : 'Usa al menos 12 caracteres.'),
                  onFieldSubmitted: (_) => _submit(),
                ),
              const SizedBox(height: Space.lg),
              if (_error case final message?) ...[
                InlineError(message),
                const SizedBox(height: Space.lg),
              ],
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: Text(_busy ? 'Procesando…' : action),
              ),
              if (kind == EntryKind.signIn) ...[
                TextButton(
                  onPressed: () => context.push('/recuperar'),
                  child: const Text('Olvidé mi contraseña'),
                ),
                OutlinedButton(
                  onPressed: () => context.push('/registro'),
                  child: const Text('Crear cuenta'),
                ),
                TextButton(
                  onPressed: () => context.push('/verificar'),
                  child: const Text('Ya tengo un código'),
                ),
              ],
              if (kind == EntryKind.newPassword)
                TextButton(
                  onPressed: _busy
                      ? null
                      : () async {
                          try {
                            await ref.read(account.notifier).signOut();
                            await ref.read(authJourney.notifier).clear();
                          } catch (error) {
                            if (mounted) {
                              setState(() => _error = userMessage(error));
                            }
                          }
                        },
                  child: const Text('Cancelar recuperación'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class VerifyScreen extends ConsumerStatefulWidget {
  const VerifyScreen({super.key});

  @override
  ConsumerState<VerifyScreen> createState() => _VerifyScreenState();
}

class _VerifyScreenState extends ConsumerState<VerifyScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _message;
  DateTime? _resent;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit(Journey journey, {bool resend = false}) async {
    if (_busy) return;
    final email = journey.email ?? _email.text;
    final purpose = journey.purpose ?? CodePurpose.registration;
    if (resend && !isInstitutionalEmail(email)) {
      setState(
        () =>
            _error = 'Ingresa tu correo institucional para reenviar el código.',
      );
      return;
    }
    if (resend &&
        _resent != null &&
        DateTime.now().difference(_resent!).inSeconds < 15) {
      setState(
        () => _error = 'Espera 15 segundos antes de solicitar otro código.',
      );
      return;
    }
    if (!resend && !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    final controller = ref.read(account.notifier);
    final flow = ref.read(authJourney.notifier);
    try {
      if (resend) {
        await controller.sendCode(email, purpose);
        if (mounted) {
          setState(() {
            _resent = DateTime.now();
            _message =
                'Si la cuenta permite el reenvío, recibirás un código nuevo.';
          });
        }
      } else {
        if (purpose == CodePurpose.recovery) await flow.startRecovery();
        await controller.verifyCode(email, _code.text, purpose);
        if (purpose == CodePurpose.registration) await flow.clear();
      }
    } catch (error) {
      if (!resend && purpose == CodePurpose.recovery) {
        await flow.clear();
        flow.challenge(email, purpose);
      }
      if (mounted) setState(() => _error = userMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final journey = ref.watch(authJourney);
    return EntryPage(
      back: true,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            EntryHeading(
              'Verifica tu correo',
              journey.email == null
                  ? 'Escribe tu correo y el código recibido.'
                  : 'Ingresa el código de seis dígitos enviado a ${journey.email}.',
            ),
            if (journey.email == null) ...[
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Correo institucional',
                ),
                validator: (text) => isInstitutionalEmail(text ?? '')
                    ? null
                    : 'Ingresa un correo @epn.edu.ec.',
              ),
              const SizedBox(height: Space.lg),
            ],
            TextFormField(
              controller: _code,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              decoration: const InputDecoration(
                labelText: 'Código de verificación',
              ),
              validator: (text) => text?.length == 6
                  ? null
                  : 'Ingresa el código de seis dígitos.',
              onFieldSubmitted: (_) => _submit(journey),
            ),
            const SizedBox(height: Space.lg),
            if (_error case final message?) InlineError(message),
            if (_message case final message?) Text(message),
            FilledButton(
              onPressed: _busy ? null : () => _submit(journey),
              child: Text(_busy ? 'Procesando…' : 'Verificar'),
            ),
            TextButton(
              onPressed: _busy ? null : () => _submit(journey, resend: true),
              child: const Text('Reenviar código'),
            ),
          ],
        ),
      ),
    );
  }
}

class EntryPage extends StatelessWidget {
  const EntryPage({
    required this.child,
    this.back = false,
    this.actions,
    super.key,
  });
  final Widget child;
  final bool back;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: back || actions != null ? AppBar(actions: actions) : null,
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(Space.xl),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - Space.xl * 2).clamp(
                0,
                double.infinity,
              ),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: child,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class EntryHeading extends StatelessWidget {
  const EntryHeading(this.title, this.helper, {super.key});
  final String title;
  final String helper;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Brand(width: 128),
        const SizedBox(height: Space.xxl),
        Semantics(
          header: true,
          child: Text(
            title,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(height: Space.sm),
        Text(
          helper,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: Space.xl),
      ],
    );
  }
}
