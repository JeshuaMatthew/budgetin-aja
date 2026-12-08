import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'app_theme.dart';

const Curve _expressivePageCurve = Cubic(0.05, 0.7, 0.1, 1.0);

Widget _buildExpressiveTabTransition({
  required Animation<double> animation,
  required Animation<double> secondaryAnimation,
  required Widget child,
}) {
  final inCurve = CurvedAnimation(
    parent: animation,
    curve: _expressivePageCurve,
    reverseCurve: Curves.easeInCubic,
  );
  final inFade = CurvedAnimation(
    parent: animation,
    curve: const Interval(0.18, 0.85, curve: Curves.easeOutCubic),
    reverseCurve: const Interval(0.0, 0.45, curve: Curves.easeInCubic),
  );
  final outFade = CurvedAnimation(
    parent: secondaryAnimation,
    curve: const Interval(0.0, 0.35, curve: Curves.easeOut),
  );

  return FadeTransition(
    opacity: Tween<double>(begin: 1.0, end: 0.0).animate(outFade),
    child: FadeTransition(
      opacity: inFade,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.024),
          end: Offset.zero,
        ).animate(inCurve),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.975, end: 1.0).animate(inCurve),
          child: child,
        ),
      ),
    ),
  );
}

Widget _buildExpressiveRouteTransition({
  required Animation<double> animation,
  required Animation<double> secondaryAnimation,
  required Widget child,
}) {
  final inCurve = CurvedAnimation(
    parent: animation,
    curve: _expressivePageCurve,
    reverseCurve: Curves.easeInCubic,
  );
  final inFade = CurvedAnimation(
    parent: animation,
    curve: const Interval(0.0, 0.45, curve: Curves.easeOutCubic),
    reverseCurve: const Interval(0.45, 1.0, curve: Curves.easeInCubic),
  );
  final outCurve = CurvedAnimation(
    parent: secondaryAnimation,
    curve: _expressivePageCurve,
    reverseCurve: Curves.easeOutCubic,
  );

  return SlideTransition(
    position: Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(-0.06, 0),
    ).animate(outCurve),
    child: FadeTransition(
      opacity: inFade,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.14, 0),
          end: Offset.zero,
        ).animate(inCurve),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.975, end: 1.0).animate(inCurve),
          child: child,
        ),
      ),
    ),
  );
}

/// Material 3 Expressive page transition for top-level shell tabs (Fade-Through + Subtle Lift).
CustomTransitionPage<T> expressiveTabPage<T>({
  required LocalKey key,
  required Widget child,
}) {
  return CustomTransitionPage<T>(
    key: key,
    child: child,
    transitionDuration: const Duration(milliseconds: 300),
    reverseTransitionDuration: const Duration(milliseconds: 240),
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        _buildExpressiveTabTransition(
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      child: child,
    ),
  );
}

/// Material 3 Expressive page transition for pushed/standalone routes (Shared-Axis X).
CustomTransitionPage<T> expressiveRoutePage<T>({
  required LocalKey key,
  required Widget child,
}) {
  return CustomTransitionPage<T>(
    key: key,
    child: child,
    transitionDuration: const Duration(milliseconds: 340),
    reverseTransitionDuration: const Duration(milliseconds: 280),
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        _buildExpressiveRouteTransition(
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      child: child,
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
    return _buildExpressiveRouteTransition(
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      child: child,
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
