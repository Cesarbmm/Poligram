import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/widgets/ui.dart';
import '../providers/account.dart';
import '../providers/preview.dart';
import '../widgets/art.dart';
import '../widgets/campus_scene.dart';
import '../widgets/entry_ui.dart';
import '../widgets/owl.dart';
import '../widgets/preview_hold.dart';

class AnimatedBrand extends StatelessWidget {
  const AnimatedBrand({this.width = 112, super.key});
  final double width;
  @override
  Widget build(BuildContext context) {
    final mark = Brand(width: width, symbol: true);
    if (MediaQuery.disableAnimationsOf(context)) return mark;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: motion(context, 520),
      curve: Curves.easeOutBack,
      child: mark,
      builder: (_, value, child) => Transform.rotate(
        angle: (value - 1) * .25,
        child: Transform.scale(scale: .68 + value * .32, child: child),
      ),
    );
  }
}

class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({this.complete = false, super.key});
  final bool complete;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final preview = kDebugMode ? ref.watch(previewSession) : null;
    final padding = MediaQuery.paddingOf(context);
    final available = MediaQuery.sizeOf(context).height - padding.vertical;
    final short = available < 590;
    final art =
        (available -
                (complete
                    ? 281
                    : short
                    ? 350
                    : 390))
            .clamp(124.0, complete ? 285.0 : 270.0);
    final title = theme.textTheme.headlineLarge?.copyWith(
      fontSize: short ? 30 : 36,
      fontWeight: FontWeight.w800,
      letterSpacing: -1.25,
      height: 1.04,
    );
    void finish() {
      if (preview != null) {
        context.go('/bienvenida');
        return;
      }
      ref.read(finishing.notifier).dismiss();
      context.go('/inicio');
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: complete && theme.brightness == Brightness.light
          ? SystemUiOverlayStyle.dark
          : SystemUiOverlayStyle.light,
      child: Scaffold(
        body: SingleChildScrollView(
          child: Column(
            children: [
              Stack(
                alignment: Alignment.topCenter,
                children: [
                  if (!complete)
                    Positioned.fill(
                      bottom: art * .19,
                      child: ClipPath(
                        clipper: const _Wave(),
                        child: const CustomPaint(painter: Sky(Scene.campus)),
                      ),
                    ),
                  Padding(
                    padding: EdgeInsets.only(
                      top: padding.top + (short ? 14 : 30),
                    ),
                    child: Column(
                      children: [
                        Brand(
                          width: short ? 162 : 195,
                          bright: complete ? null : true,
                        ),
                        SizedBox(height: short ? 6 : 14),
                        SizedBox(
                          width: MediaQuery.sizeOf(context).width,
                          height: art,
                          child: complete
                              ? const OwlFlight()
                              : const FractionallySizedBox(
                                  widthFactor: .94,
                                  child: CampusScene(),
                                ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  22,
                  short ? 6 : 10,
                  22,
                  padding.bottom + (short ? 12 : 24),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 430),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Rise(
                        duration: complete ? 860 : 410,
                        child: Semantics(
                          header: true,
                          child: complete
                              ? Text(
                                  '¡Todo está listo!',
                                  style: title,
                                  textAlign: TextAlign.center,
                                )
                              : Text.rich(
                                  TextSpan(
                                    children: [
                                      const TextSpan(text: 'Encuentra a tu\n'),
                                      TextSpan(
                                        text: 'gente en la Poli',
                                        style: TextStyle(color: c.primary),
                                      ),
                                    ],
                                  ),
                                  style: title,
                                  textAlign: TextAlign.center,
                                ),
                        ),
                      ),
                      SizedBox(height: short ? 9 : 14),
                      Text(
                        complete
                            ? preview != null
                                  ? 'Fin de la vista previa. Tus cambios no se guardaron.'
                                  : 'Tus intereses y tu actividad en la Poli te ayudarán a descubrir personas y publicaciones.'
                            : 'Conoce estudiantes de la EPN, comparte intereses y arma planes en el campus.',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: c.onSurfaceVariant,
                          fontSize: short ? 14 : 16,
                          height: 1.35,
                          letterSpacing: 0,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      SizedBox(height: short ? 16 : 26),
                      if (complete)
                        PrimaryAction(
                          preview != null
                              ? 'Volver a la bienvenida'
                              : 'Ir a Inicio',
                          finish,
                        )
                      else ...[
                        PrimaryAction(
                          'Iniciar sesión',
                          () => context.push('/login'),
                        ),
                        const SizedBox(height: 10),
                        const CreateAccountButton(),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Wave extends CustomClipper<Path> {
  const _Wave();
  @override
  Path getClip(Size s) => Path()
    ..lineTo(s.width, 0)
    ..lineTo(s.width, s.height * .77)
    ..cubicTo(
      s.width * .83,
      s.height * .72,
      s.width * .29,
      s.height * 1.18,
      0,
      s.height * .89,
    )
    ..close();
  @override
  bool shouldReclip(_Wave old) => false;
}
