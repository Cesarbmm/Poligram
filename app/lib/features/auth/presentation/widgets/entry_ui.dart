import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/poligram_theme.dart';
import 'art.dart';
import 'header.dart';

Duration motion(BuildContext context, [int milliseconds = 210]) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: milliseconds);

class Rise extends StatelessWidget {
  const Rise({required this.child, this.duration = 350, super.key});
  final Widget child;
  final int duration;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      duration: motion(context, duration),
      curve: Curves.easeOutCubic,
      tween: Tween(begin: 0, end: 1),
      child: child,
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 14 * (1 - t)),
          child: child,
        ),
      ),
    );
  }
}

class EntryPage extends StatelessWidget {
  const EntryPage({
    required this.child,
    this.onBack,
    required this.symbol,
    this.busy = false,
    super.key,
  });
  final Widget child;
  final VoidCallback? onBack;
  final IconData symbol;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    void back() => context.canPop() ? context.pop() : context.go('/bienvenida');
    return PopScope(
      canPop: !busy && onBack == null && context.canPop(),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !busy) (onBack ?? back)();
      },
      child: EntryHeader(
        scene: switch (symbol) {
          Icons.login_rounded => Scene.login,
          Icons.person_add_alt_1_rounded => Scene.join,
          Icons.mark_email_unread_outlined => Scene.mail,
          _ => Scene.key,
        },
        leading: BackButton(onPressed: busy ? () {} : onBack ?? back),
        child: EntryBody(child: child),
      ),
    );
  }
}

class EntryBody extends StatelessWidget {
  const EntryBody({required this.child, this.center = false, super.key});
  final Widget child;
  final bool center;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final top = center
          ? 12.0
          : bounds.maxHeight < 420
          ? 16.0
          : (bounds.maxHeight * .048).clamp(14.0, 32.0);
      return SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(
          bounds.maxWidth < 350 ? 18 : 24,
          top,
          bounds.maxWidth < 350 ? 18 : 24,
          16,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: (bounds.maxHeight - top - 16).clamp(0, double.infinity),
          ),
          child: Align(
            alignment: center ? Alignment.center : Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 448),
              child: child,
            ),
          ),
        ),
      );
    },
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
        Semantics(
          header: true,
          child: Text(
            title,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontSize: 32,
              height: 1.12,
              letterSpacing: -.95,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: Space.sm),
        Text(
          helper,
          style: theme.textTheme.bodyLarge?.copyWith(
            fontSize: 14.5,
            height: 1.42,
            letterSpacing: 0,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

class PrimaryAction extends StatelessWidget {
  const PrimaryAction(
    this.label,
    this.onPressed, {
    this.busy = false,
    this.icon = Icons.arrow_forward_rounded,
    super.key,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final IconData icon;
  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: busy ? null : onPressed,
    style: FilledButton.styleFrom(
      minimumSize: const Size(48, 52),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      textStyle: Theme.of(context).textTheme.labelLarge
          ?.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
    ),
    child: busy
        ? Semantics(
            liveRegion: true,
            label: 'Procesando',
            child: SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          )
        : Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(child: Text(label, textAlign: TextAlign.center)),
              const SizedBox(width: 10),
              Icon(icon, size: 20),
            ],
          ),
  );
}

class InputLabel extends StatelessWidget {
  const InputLabel(this.label, {super.key});
  final String label;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge
            ?.copyWith(fontWeight: FontWeight.w700),
      ),
    ),
  );
}
