import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'app_theme.dart';

const Curve _expressivePageCurve = Cubic(0.22, 1.06, 0.36, 1.0);

Widget _buildExpressiveTransition({
  required Animation<double> animation,
  required Animation<double> secondaryAnimation,
  required Widget child,
  required Offset enterOffset,
  required Offset exitOffset,
  double enterScale = 0.94,
  double exitScale = 0.96,
}) {
  final inCurve = CurvedAnimation(
    parent: animation,
    curve: _expressivePageCurve,
    reverseCurve: Curves.easeInCubic,
  );
  final inFade = CurvedAnimation(
    parent: animation,
    curve: const Interval(0.0, 0.65, curve: Curves.easeOutCubic),
    reverseCurve: const Interval(0.35, 1.0, curve: Curves.easeInCubic),
  );
  final outCurve = CurvedAnimation(
    parent: secondaryAnimation,
    curve: Curves.easeInOutCubic,
  );
  final outFade = CurvedAnimation(
    parent: secondaryAnimation,
    curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
  );

  return FadeTransition(
    opacity: Tween<double>(begin: 1.0, end: 0.0).animate(outFade),
    child: SlideTransition(
      position: Tween<Offset>(begin: Offset.zero, end: exitOffset).animate(outCurve),
      child: ScaleTransition(
        scale: Tween<double>(begin: 1.0, end: exitScale).animate(outCurve),
        child: FadeTransition(
          opacity: inFade,
          child: SlideTransition(
            position: Tween<Offset>(begin: enterOffset, end: Offset.zero).animate(inCurve),
            child: ScaleTransition(
              scale: Tween<double>(begin: enterScale, end: 1.0).animate(inCurve),
              child: child,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Material 3 Expressive page transition for top-level shell tabs (Fade-Through + Spring Scale/Slide).
CustomTransitionPage<T> expressiveTabPage<T>({
  required LocalKey key,
  required Widget child,
}) {
  return CustomTransitionPage<T>(
    key: key,
    child: child,
    transitionDuration: const Duration(milliseconds: 380),
    reverseTransitionDuration: const Duration(milliseconds: 280),
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        _buildExpressiveTransition(
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      child: child,
      enterOffset: const Offset(0, 0.035),
      exitOffset: const Offset(0, -0.02),
      enterScale: 0.955,
      exitScale: 0.975,
    ),
  );
}

/// Material 3 Expressive page transition for pushed/standalone routes (Shared-Axis X + Spring Scale).
CustomTransitionPage<T> expressiveRoutePage<T>({
  required LocalKey key,
  required Widget child,
}) {
  return CustomTransitionPage<T>(
    key: key,
    child: child,
    transitionDuration: const Duration(milliseconds: 420),
    reverseTransitionDuration: const Duration(milliseconds: 300),
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        _buildExpressiveTransition(
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      child: child,
      enterOffset: const Offset(0.08, 0),
      exitOffset: const Offset(-0.04, 0),
      enterScale: 0.945,
      exitScale: 0.96,
    ),
  );
}

/// Theme-level Material 3 Expressive page transition builder for Navigator.push routes.
class ExpressivePageTransitionsBuilder extends PageTransitionsBuilder {
  const ExpressivePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return _buildExpressiveTransition(
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      child: child,
      enterOffset: const Offset(0.08, 0),
      exitOffset: const Offset(-0.04, 0),
      enterScale: 0.945,
      exitScale: 0.96,
    );
  }
}

/// Opens a modal bottom sheet with Material 3 Expressive spring-overshoot motion.
Future<T?> showExpressiveModalBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool useSafeArea = true,
  bool showDragHandle = false,
  Color? backgroundColor,
  ShapeBorder? shape,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: useSafeArea,
    showDragHandle: showDragHandle,
    backgroundColor: backgroundColor,
    shape: shape,
    sheetAnimationStyle: const AnimationStyle(
      duration: Duration(milliseconds: 400),
      reverseDuration: Duration(milliseconds: 260),
      curve: Cubic(0.22, 1.0, 0.36, 1.0),
      reverseCurve: Curves.easeInCubic,
    ),
    builder: builder,
  );
}

/// Opens a dialog with Material 3 Expressive spring scale + fade + slide motion.
Future<T?> showExpressiveDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 340),
    pageBuilder: (ctx, animation, secondaryAnimation) => builder(ctx),
    transitionBuilder: (ctx, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: AppTheme.expressiveSpringCurve,
        reverseCurve: Curves.easeInCubic,
      );
      final fade = CurvedAnimation(
        parent: animation,
        curve: const Interval(0.0, 0.68, curve: Curves.easeOutCubic),
      );
      return FadeTransition(
        opacity: fade,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.04),
            end: Offset.zero,
          ).animate(curved),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.88, end: 1.0).animate(curved),
            child: child,
          ),
        ),
      );
    },
  );
}

/// Tactile Material 3 Expressive press-scale wrapper for buttons and interactive controls.
class ExpressivePressBounce extends StatefulWidget {
  const ExpressivePressBounce({
    super.key,
    required this.child,
    this.pressedScale = 0.96,
    this.enabled = true,
  });

  final Widget child;
  final double pressedScale;
  final bool enabled;

  @override
  State<ExpressivePressBounce> createState() => _ExpressivePressBounceState();
}

class _ExpressivePressBounceState extends State<ExpressivePressBounce> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return Listener(
      onPointerDown: (_) => setState(() => _pressed = true),
      onPointerUp: (_) => setState(() => _pressed = false),
      onPointerCancel: (_) => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: const Duration(milliseconds: 220),
        curve: AppTheme.expressiveSpringCurve,
        child: widget.child,
      ),
    );
  }
}
