import 'dart:async';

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

typedef ManualCode = ({String email, CodePurpose purpose});

class VerifyScreen extends ConsumerStatefulWidget {
  const VerifyScreen({this.manual, super.key});
  final ManualCode? manual;
  @override
  ConsumerState<VerifyScreen> createState() => _VerifyScreenState();
}

class _VerifyScreenState extends ConsumerState<VerifyScreen> {
  final _code = TextEditingController();
  late final _email = TextEditingController(
    text: widget.manual?.email ?? ref.read(authJourney).email,
  );
  late final CodePurpose _purpose =
      widget.manual?.purpose ??
      ref.read(authJourney).purpose ??
      CodePurpose.registration;
  late bool _manual = widget.manual != null || _email.text.isEmpty;
  late final Timer _timer;
  int? _lastTick;
  bool _busy = false;
  bool _sending = false;
  String? _error;
  String? _message;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final challenge = ref.read(authJourney);
      if (challenge.sentAt == null) return;
      final now = ref.read(currentTime)();
      final tick = challenge.remaining(now, seconds: 600) == 0
          ? -1
          : challenge.remaining(now);
      if (_lastTick != tick) setState(() => _lastTick = tick);
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    _code.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _leave({bool change = false}) async {
    if (_busy) return;
    final destination = _purpose == CodePurpose.recovery
        ? '/recuperar'
        : '/registro';
    if (change) {
      try {
        await ref.read(authJourney.notifier).clear();
      } catch (error) {
        if (mounted) setState(() => _error = userMessage(error));
        return;
      }
    }
    if (!mounted) return;
    if (change) {
      context.go(destination, extra: _email.text);
    } else if (context.canPop()) {
      context.pop();
    } else {
      context.go('/bienvenida');
    }
  }

  Future<void> _submit({bool resend = false}) async {
    if (_busy) return;
    final email = normalizedEmail(_email.text);
    if (!isInstitutionalEmail(email) || (!resend && _code.text.length != 6)) {
      setState(
        () => _error = !isInstitutionalEmail(email)
            ? 'Ingresa un correo @epn.edu.ec.'
            : 'Escribe los seis dígitos del código.',
      );
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _sending = resend;
      _error = null;
      _message = null;
    });
    final flow = ref.read(authJourney.notifier);
    try {
      if (resend) {
        await flow.send(email, _purpose);
        if (mounted) {
          setState(() {
            _code.clear();
            _manual = false;
            _message = 'Si la cuenta lo permite, recibirás un nuevo código.';
          });
        }
      } else {
        await flow.verify(email, _code.text, _purpose);
      }
    } catch (error) {
      if (mounted) setState(() => _error = userMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final journey = ref.watch(authJourney);
    final now = ref.read(currentTime)();
    final same =
        journey.email == normalizedEmail(_email.text) &&
        journey.purpose == _purpose;
    final remaining = same ? journey.remaining(now) : 0;
    final expired =
        same &&
        journey.sentAt != null &&
        journey.remaining(now, seconds: 600) == 0;
    final colors = Theme.of(context).colorScheme;
    return EntryPage(
      symbol: Icons.mark_email_unread_outlined,
      busy: _busy,
      onBack: _leave,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EntryHeading(
            _purpose == CodePurpose.registration
                ? 'Verifica tu correo'
                : 'Revisa tu correo',
            _manual
                ? 'Ingresa tu correo y el código de seis dígitos que recibiste.'
                : 'Escribe el código de seis dígitos que enviamos a ${_email.text}.',
          ),
          if (_manual) ...[
            const InputLabel('Correo institucional'),
            Semantics(
              label: 'Correo institucional',
              child: TextFormField(
                controller: _email,
                readOnly: _busy,
                autocorrect: false,
                enableSuggestions: false,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                decoration: InputDecoration(
                  hintText: MediaQuery.textScalerOf(context).scale(16) > 20
                      ? '@epn.edu.ec'
                      : 'nombre@epn.edu.ec',
                ),
                onChanged: (_) => setState(() => _error = null),
              ),
            ),
            const SizedBox(height: Space.lg),
          ],
          _CodeInput(
            controller: _code,
            busy: _busy,
            onChanged: () => setState(() {
              _error = null;
              _message = null;
            }),
            onSubmit: _submit,
          ),
          const SizedBox(height: 12),
          Text(
            expired
                ? 'El código venció. Pide otro para continuar.'
                : 'El código vence en 10 minutos.',
            style: TextStyle(
              color: expired ? colors.error : colors.onSurfaceVariant,
            ),
          ),
          if (_error case final message?)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: InlineError(message),
            ),
          if (_message case final message?)
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(message, style: TextStyle(color: colors.primary)),
              ),
            ),
          const SizedBox(height: Space.xl),
          PrimaryAction(
            'Verificar',
            _busy ? null : _submit,
            busy: _busy && !_sending,
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _busy || remaining > 0
                ? null
                : () => _submit(resend: true),
            child: Text(
              _busy && _sending
                  ? 'Enviando…'
                  : remaining > 0
                  ? 'Reenviar en ${remaining}s'
                  : 'Reenviar código',
              style: remaining > 0
                  ? TextStyle(color: colors.onSurfaceVariant)
                  : null,
            ),
          ),
          TextButton(
            onPressed: _busy ? null : () => _leave(change: true),
            child: const Text('Cambiar correo'),
          ),
        ],
      ),
    );
  }
}

/// A single editable control keeps paste, autofill and TalkBack intact.
class _CodeInput extends StatefulWidget {
  const _CodeInput({
    required this.controller,
    required this.busy,
    required this.onChanged,
    required this.onSubmit,
  });
  final TextEditingController controller;
  final bool busy;
  final VoidCallback onChanged;
  final VoidCallback onSubmit;
  @override
  State<_CodeInput> createState() => _CodeInputState();
}

class _CodeInputState extends State<_CodeInput> {
  final focus = FocusNode();
  @override
  void dispose() {
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final controller = widget.controller;
    return Stack(
      alignment: Alignment.center,
      children: [
        ExcludeSemantics(
          child: ListenableBuilder(
            listenable: Listenable.merge([focus, controller]),
            builder: (_, _) {
              final position = controller.selection.extentOffset.clamp(0, 5);
              return Row(
                children: [
                  for (var i = 0; i < 6; i++)
                    Expanded(
                      child: AnimatedContainer(
                        duration: motion(context, 130),
                        height: 62,
                        alignment: Alignment.center,
                        margin: EdgeInsets.only(
                          right: i == 5
                              ? 0
                              : i == 2
                              ? 12
                              : 5,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(13),
                          color: c.surface,
                          border: Border.all(
                            color: focus.hasFocus && i == position
                                ? c.primary
                                : c.outline,
                            width: focus.hasFocus && i == position ? 2 : 1,
                          ),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            i < controller.text.length
                                ? controller.text[i]
                                : '·',
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                              color: i < controller.text.length
                                  ? c.onSurface
                                  : c.outline,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        Positioned.fill(
          child: Semantics(
            label: 'Código de verificación de seis dígitos',
            child: TextField(
              focusNode: focus,
              controller: controller,
              readOnly: widget.busy,
              textAlign: TextAlign.center,
              showCursor: false,
              style: const TextStyle(
                color: Colors.transparent,
                fontSize: 22,
                letterSpacing: 14,
              ),
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.done,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              decoration: null,
              onChanged: (_) => widget.onChanged(),
              onSubmitted: (_) => widget.onSubmit(),
            ),
          ),
        ),
      ],
    );
  }
}
