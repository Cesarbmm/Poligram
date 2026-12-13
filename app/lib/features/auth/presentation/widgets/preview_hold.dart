import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/preview.dart';

/// Keep the standard button and its keyboard and accessibility actions.
class CreateAccountButton extends ConsumerStatefulWidget {
  const CreateAccountButton({
    super.key,
    this.email,
    this.compact = false,
    this.busy = false,
  });
  final bool compact, busy;
  final String? email;
  @override
  ConsumerState<CreateAccountButton> createState() =>
      _CreateAccountButtonState();
}

class _CreateAccountButtonState extends ConsumerState<CreateAccountButton>
    with WidgetsBindingObserver {
  Timer? _timer;
  int? _pointer;
  Offset? _down;
  Timer? _tapWindow;
  bool _suppressTap = false;
  @override
  void initState() {
    super.initState();
    if (kDebugMode) WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    if (kDebugMode) WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _tapWindow?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _pointer != null) _cancel();
  }

  void _cancel() {
    _timer?.cancel();
    _tapWindow?.cancel();
    _pointer = null;
    _suppressTap = true;
  }

  void _start(PointerDownEvent event) {
    if (_pointer != null) {
      _cancel();
      return;
    }
    _pointer = event.pointer;
    _down = event.position;
    _suppressTap = false;
    _tapWindow = Timer(
      const Duration(milliseconds: 500),
      () => _suppressTap = true,
    );
    _timer = Timer(const Duration(seconds: 5), () {
      _cancel();
      if (mounted &&
          !widget.busy &&
          ModalRoute.of(context)?.isCurrent == true &&
          ref.read(allowPreview)) {
        context.push('/desarrollo/vista-previa');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final debug = kDebugMode && ref.watch(allowPreview) && !widget.busy;
    void register() {
      if (debug && _suppressTap) return;
      context.push('/registro', extra: widget.email);
    }

    const label = Text('Crear cuenta');
    final button = widget.compact
        ? TextButton(onPressed: widget.busy ? null : register, child: label)
        : OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 52),
              textStyle: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            onPressed: register,
            child: label,
          );
    if (!debug) return button;
    return Listener(
      onPointerDown: _start,
      onPointerMove: (e) {
        if (e.pointer == _pointer && (e.position - _down!).distance > 18) {
          _cancel();
        }
      },
      onPointerCancel: (_) => _cancel(),
      onPointerUp: (e) {
        if (e.pointer == _pointer) {
          _timer?.cancel();
          _pointer = null;
          _tapWindow?.cancel();
        }
        // InkWell finishes its tap in the same pointer dispatch.
        scheduleMicrotask(() => _suppressTap = false);
      },
      child: button,
    );
  }
}
