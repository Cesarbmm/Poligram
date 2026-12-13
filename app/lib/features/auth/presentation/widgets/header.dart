import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../../shared/widgets/ui.dart';
import 'art.dart';
import 'entry_ui.dart';
import 'entry_theme.dart';

class EntryHeader extends StatelessWidget {
  const EntryHeader({
    super.key,
    required this.scene,
    required this.child,
    this.step,
    this.leading,
    this.action,
    this.preview = false,
  });
  final Scene scene;
  final Widget child;
  final int? step;
  final Widget? leading, action;
  final bool preview;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final top = MediaQuery.paddingOf(context).top;
    final height =
        MediaQuery.sizeOf(context).height -
        MediaQuery.paddingOf(context).vertical;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final compact =
        height < 614 || MediaQuery.textScalerOf(context).scale(14) > 19;
    final artHeight = keyboard || scene == Scene.topics
        ? 0.0
        : compact
        ? 40.0
        : (height * (step == 2 ? .104 : .14)).clamp(58.0, 126.0);
    final bar = top + 54 + (step == null ? 0 : 36) + artHeight;
    final ink = scene.ink;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: scene == Scene.studies
          ? SystemUiOverlayStyle.dark
          : SystemUiOverlayStyle.light,
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        body: Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              right: 0,
              height: bar + 32,
              child: CustomPaint(painter: Sky(scene)),
            ),
            Column(
              children: [
                SizedBox(height: top),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: IconTheme(
                    data: IconThemeData(color: ink),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (leading != null)
                          Positioned(left: 6, child: leading!),
                        if (kDebugMode && preview)
                          Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: step == 3 ? 100 : 62,
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'Vista previa',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: ink,
                                ),
                              ),
                            ),
                          )
                        else
                          Brand(
                            width: step == null ? 124 : 111,
                            bright: scene != Scene.studies,
                          ),
                        if (action != null)
                          Positioned(right: 6, child: action!),
                      ],
                    ),
                  ),
                ),
                if (step != null)
                  SizedBox(
                    height: 36,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      child: Row(
                        children: [
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 105),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'Paso $step de 3',
                                style: TextStyle(
                                  color: ink,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          for (int n = 1; n <= 3; n++)
                            Expanded(
                              child: Container(
                                height: 6,
                                margin: const EdgeInsets.only(left: 5),
                                clipBehavior: Clip.antiAlias,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(9),
                                  color: ink.withValues(alpha: .22),
                                ),
                                child: TweenAnimationBuilder<double>(
                                  duration: motion(context, 480),
                                  curve: Curves.easeOutQuart,
                                  tween: Tween(
                                    begin: n < step! ? 1 : 0,
                                    end: n <= step! ? 1 : 0,
                                  ),
                                  builder: (_, v, _) => Align(
                                    alignment: Alignment.centerLeft,
                                    child: FractionallySizedBox(
                                      widthFactor: v,
                                      child: ColoredBox(
                                        color: scene == Scene.studies
                                            ? EntryInk.night
                                            : EntryInk.gold,
                                        child: const SizedBox.expand(),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                if (artHeight > 0)
                  SizedBox(
                    height: artHeight,
                    width: double.infinity,
                    child: Rise(
                      duration: 470,
                      child: CustomPaint(painter: Sticker(scene)),
                    ),
                  ),
                Expanded(
                  child: Material(
                    color: theme.scaffoldBackgroundColor,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(30),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: SafeArea(
                      top: false,
                      child: Rise(duration: 320, child: child),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
