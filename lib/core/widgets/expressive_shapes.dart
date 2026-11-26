import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Material 3 Expressive scalloped / "cookie" organic polygon border.
class ScallopedShapeBorder extends OutlinedBorder {
  const ScallopedShapeBorder({
    this.lobes = 8,
    this.depth = 0.085,
    super.side,
  });

  final int lobes;
  final double depth;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(side.width);

  @override
  ShapeBorder scale(double t) {
    return ScallopedShapeBorder(
      lobes: lobes,
      depth: depth,
      side: side.scale(t),
    );
  }

  @override
  OutlinedBorder copyWith({BorderSide? side}) {
    return ScallopedShapeBorder(
      lobes: lobes,
      depth: depth,
      side: side ?? this.side,
    );
  }

  Path _buildPath(Rect rect) {
    final center = rect.center;
    final outerRadius = math.min(rect.width, rect.height) / 2;
    final innerRadius = outerRadius * (1.0 - depth);
    final midRadius = (outerRadius + innerRadius) / 2;
    final amplitude = (outerRadius - innerRadius) / 2;

    final path = Path();
    const steps = 96;
    for (var i = 0; i <= steps; i++) {
      final t = (i / steps) * 2 * math.pi;
      final r = midRadius + amplitude * math.cos(lobes * t);
      final x = center.dx + r * math.cos(t - math.pi / 2);
      final y = center.dy + r * math.sin(t - math.pi / 2);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    return path;
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) {
    return _buildPath(rect.deflate(side.width));
  }

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    return _buildPath(rect);
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none || side.width <= 0) return;
    canvas.drawPath(_buildPath(rect.deflate(side.width / 2)), side.toPaint());
  }
}

/// Decorative M3 Expressive scalloped polygon silhouette for hero backgrounds.
class ExpressiveScallopDecor extends StatelessWidget {
  const ExpressiveScallopDecor({
    super.key,
    required this.size,
    required this.color,
    this.lobes = 8,
    this.depth = 0.10,
  });

  final double size;
  final Color color;
  final int lobes;
  final double depth;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Material(
        color: color,
        shape: ScallopedShapeBorder(lobes: lobes, depth: depth),
      ),
    );
  }
}

/// Official Material 3 Expressive Loading Indicator:
/// Continuously rotates and spring-morphs through 6 expressive geometric polygons
/// (Soft Burst -> Cookie 7 -> Rounded Pentagon -> Pill -> Clover 4 -> Sunny 9)
/// rendered directly as the filled expressive shape without any outer background container.
class ExpressiveLoadingIndicator extends StatefulWidget {
  const ExpressiveLoadingIndicator({
    super.key,
    this.size = 48,
    this.color,
  });

  final double size;
  final Color? color;

  @override
  State<ExpressiveLoadingIndicator> createState() =>
      _ExpressiveLoadingIndicatorState();
}

class _ExpressiveLoadingIndicatorState extends State<ExpressiveLoadingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shapeColor = widget.color ?? AppColors.primary;
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          final progress = disableAnim ? 0.12 : _ctrl.value;
          return CustomPaint(
            size: Size.square(widget.size),
            painter: _MorphingLoadingPainter(
              progress: progress,
              color: shapeColor,
            ),
          );
        },
      ),
    );
  }
}

class _MorphingLoadingPainter extends CustomPainter {
  const _MorphingLoadingPainter({
    required this.progress,
    required this.color,
  });

  final double progress;
  final Color color;

  static const int _shapeCount = 6;
  static const int _samples = 96;
  static const Curve _morphCurve = Cubic(0.34, 1.45, 0.64, 1.0);

  double _shapeRadius(int shapeIdx, double theta) {
    switch (shapeIdx % _shapeCount) {
      case 0:
        // Soft Burst (10 points)
        return 0.78 + 0.22 * math.cos(10 * theta);
      case 1:
        // Cookie 7
        return 0.86 + 0.14 * math.cos(7 * theta);
      case 2:
        // Rounded Pentagon
        const sector = (2 * math.pi) / 5;
        final a = ((theta % sector) + sector) % sector - (sector / 2);
        final raw = math.cos(sector / 2) / math.cos(a);
        return (0.82 + 0.18 * ((raw - 0.80) / 0.24)).clamp(0.76, 1.0);
      case 3:
        // Pill / Superellipse oval
        final c = (math.cos(theta) / 1.0).abs();
        final s = (math.sin(theta) / 0.60).abs();
        final denom = math.pow(math.pow(c, 3.2) + math.pow(s, 3.2), 1 / 3.2);
        return (denom == 0 ? 1.0 : (1.0 / denom)).clamp(0.55, 1.0);
      case 4:
        // Clover / Cookie 4
        return 0.82 + 0.18 * math.cos(4 * theta);
      case 5:
      default:
        // Sunny (9 lobes)
        return 0.88 + 0.12 * math.cos(9 * theta);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = math.min(size.width, size.height) * 0.48;

    final scaled = progress * _shapeCount;
    final fromIdx = scaled.floor() % _shapeCount;
    final toIdx = (fromIdx + 1) % _shapeCount;
    final localT = scaled - scaled.floor();

    // Morph smoothly during the first 68% of each beat, then rest briefly
    final morphPhase = (localT / 0.68).clamp(0.0, 1.0);
    final eased = _morphCurve.transform(morphPhase);
    final rotation = progress * 2 * math.pi;

    final path = Path();
    for (var i = 0; i <= _samples; i++) {
      final theta = (i / _samples) * 2 * math.pi;
      final rA = _shapeRadius(fromIdx, theta);
      final rB = _shapeRadius(toIdx, theta);
      final r = (rA + (rB - rA) * eased) * maxR;
      final angle = theta + rotation - math.pi / 2;
      final x = center.dx + r * math.cos(angle);
      final y = center.dy + r * math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _MorphingLoadingPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}

/// Material 3 Expressive animated wavy linear progress bar.
/// - Determinate (`value != null`): spring-smooth fill transitions, traveling wave,
///   and automatic wave flattening at 0% & 100%, plus gap and stop indicator dot.
/// - Indeterminate (`value == null`): continuous sweeping wavy segment.
class ExpressiveWavyProgress extends StatefulWidget {
  const ExpressiveWavyProgress({
    super.key,
    required this.value,
    required this.color,
    this.trackColor,
    this.height = 14,
  });

  final double? value;
  final Color color;
  final Color? trackColor;
  final double height;

  @override
  State<ExpressiveWavyProgress> createState() => _ExpressiveWavyProgressState();
}

class _ExpressiveWavyProgressState extends State<ExpressiveWavyProgress>
    with TickerProviderStateMixin {
  late final AnimationController _waveCtrl;
  late final AnimationController _valueCtrl;
  late Animation<double> _valueAnim;
  double _currentValue = 0.0;

  @override
  void initState() {
    super.initState();
    _currentValue = (widget.value ?? 0.0).clamp(0.0, 1.0);
    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
    _valueCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _valueAnim = AlwaysStoppedAnimation<double>(_currentValue);
  }

  @override
  void didUpdateWidget(covariant ExpressiveWavyProgress oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != null && widget.value != oldWidget.value) {
      final target = widget.value!.clamp(0.0, 1.0);
      final begin = _valueAnim.value;
      _valueAnim = Tween<double>(begin: begin, end: target).animate(
        CurvedAnimation(
          parent: _valueCtrl,
          curve: AppTheme.expressiveSpringCurve,
        ),
      );
      _valueCtrl.forward(from: 0);
      _currentValue = target;
    }
  }

  @override
  void dispose() {
    _waveCtrl.dispose();
    _valueCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final isIndeterminate = widget.value == null;

    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: AnimatedBuilder(
        animation: Listenable.merge([_waveCtrl, _valueCtrl]),
        builder: (context, _) {
          final wavePhase = disableAnim ? 0.0 : _waveCtrl.value * 2 * math.pi;
          final effectiveValue = isIndeterminate
              ? null
              : (disableAnim ? _currentValue : _valueAnim.value).clamp(0.0, 1.0);
          return CustomPaint(
            painter: _WavyProgressPainter(
              value: effectiveValue,
              sweepProgress: disableAnim ? 0.35 : _waveCtrl.value,
              wavePhase: wavePhase,
              color: widget.color,
              trackColor: widget.trackColor ?? AppColors.surfaceMuted,
            ),
          );
        },
      ),
    );
  }
}

class _WavyProgressPainter extends CustomPainter {
  const _WavyProgressPainter({
    required this.value,
    required this.sweepProgress,
    required this.wavePhase,
    required this.color,
    required this.trackColor,
  });

  final double? value;
  final double sweepProgress;
  final double wavePhase;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final strokeW = math.max(3.6, size.height * 0.32);
    final pad = strokeW / 2 + 1;
    final usableW = math.max(0.0, size.width - pad * 2);
    if (usableW <= 0) return;

    final trackPaint = Paint()
      ..color = trackColor
      ..strokeWidth = strokeW
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    const waveLen = 22.0;
    final maxAmp = math.min(size.height * 0.25, 3.2);

    if (value == null) {
      // Indeterminate sweeping wavy bar
      canvas.drawLine(Offset(pad, cy), Offset(pad + usableW, cy), trackPaint);
      final segW = math.max(24.0, usableW * 0.36);
      final easedT = Curves.easeInOutCubic.transform(sweepProgress);
      final startX = pad - segW * 0.3 + (usableW + segW * 0.6) * easedT;
      final clampedStart = startX.clamp(pad, pad + usableW);
      final clampedEnd = (startX + segW).clamp(pad, pad + usableW);
      if (clampedEnd - clampedStart > 4) {
        _drawWavySegment(
          canvas: canvas,
          startX: clampedStart,
          endX: clampedEnd,
          cy: cy,
          amp: maxAmp,
          waveLen: waveLen,
          phase: wavePhase,
          strokeW: strokeW,
        );
      }
      return;
    }

    final v = value!.clamp(0.0, 1.0);
    final activeEndX = pad + usableW * v;
    final trackStartX = v <= 0.01 ? pad : math.min(pad + usableW, activeEndX + 6);

    // Remaining track
    if (trackStartX < pad + usableW) {
      canvas.drawLine(
        Offset(trackStartX, cy),
        Offset(pad + usableW, cy),
        trackPaint,
      );
    }

    // M3 Expressive end-stop indicator dot
    final stopPaint = Paint()
      ..color = color.withAlpha(120)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(pad + usableW, cy), strokeW * 0.42, stopPaint);

    // Smoothly flatten wave near 0% and 100% per M3 Expressive spec
    final ampEnvelope = v >= 0.96
        ? ((1.0 - v) / 0.04).clamp(0.0, 1.0)
        : v <= 0.06
            ? (v / 0.06).clamp(0.0, 1.0)
            : 1.0;

    if (v > 0.005) {
      _drawWavySegment(
        canvas: canvas,
        startX: pad,
        endX: activeEndX,
        cy: cy,
        amp: maxAmp * ampEnvelope,
        waveLen: waveLen,
        phase: wavePhase,
        strokeW: strokeW,
      );
    }
  }

  void _drawWavySegment({
    required Canvas canvas,
    required double startX,
    required double endX,
    required double cy,
    required double amp,
    required double waveLen,
    required double phase,
    required double strokeW,
  }) {
    final wavePaint = Paint()
      ..color = color
      ..strokeWidth = strokeW
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final span = endX - startX;
    if (span < 8 || amp <= 0.1) {
      canvas.drawLine(Offset(startX, cy), Offset(endX, cy), wavePaint);
      return;
    }

    final path = Path()..moveTo(startX, cy);
    final steps = math.max(12, (span / 2.5).round());
    for (var i = 1; i <= steps; i++) {
      final x = startX + (span * i / steps);
      final theta = ((x - startX) / waveLen) * 2 * math.pi - phase;
      final edgeFade = math.sin((i / steps) * math.pi).clamp(0.2, 1.0);
      final y = cy + math.sin(theta) * amp * edgeFade;
      path.lineTo(x, y);
    }
    canvas.drawPath(path, wavePaint);
  }

  @override
  bool shouldRepaint(covariant _WavyProgressPainter oldDelegate) {
    return oldDelegate.value != value ||
        oldDelegate.sweepProgress != sweepProgress ||
        oldDelegate.wavePhase != wavePhase ||
        oldDelegate.color != color ||
        oldDelegate.trackColor != trackColor;
  }
}

/// Returns M3 Expressive segmented group BorderRadius:
/// Outer top/bottom corners are generously rounded (24), inner joints are tighter (8).
BorderRadius expressiveGroupRadius(
  int index,
  int count, {
  double outer = 24,
  double inner = 8,
}) {
  if (count <= 1) return BorderRadius.circular(outer);
  if (index == 0) {
    return BorderRadius.only(
      topLeft: Radius.circular(outer),
      topRight: Radius.circular(outer),
      bottomLeft: Radius.circular(inner),
      bottomRight: Radius.circular(inner),
    );
  }
  if (index == count - 1) {
    return BorderRadius.only(
      topLeft: Radius.circular(inner),
      topRight: Radius.circular(inner),
      bottomLeft: Radius.circular(outer),
      bottomRight: Radius.circular(outer),
    );
  }
  return BorderRadius.circular(inner);
}

/// Returns M3 Expressive horizontal segmented group BorderRadius:
/// Outer left/right ends are pill/generous, inner joints are crisp squircles.
BorderRadius expressiveHorizontalGroupRadius(
  int index,
  int count, {
  double outer = 999,
  double inner = 10,
}) {
  if (count <= 1) return BorderRadius.circular(outer);
  if (index == 0) {
    return BorderRadius.horizontal(
      left: Radius.circular(outer),
      right: Radius.circular(inner),
    );
  }
  if (index == count - 1) {
    return BorderRadius.horizontal(
      left: Radius.circular(inner),
      right: Radius.circular(outer),
    );
  }
  return BorderRadius.circular(inner);
}

/// Returns a shape-morphing WidgetStateProperty for horizontal M3 Expressive button groups.
WidgetStateProperty<OutlinedBorder?> expressiveHorizontalGroupShape(
  int index,
  int count, {
  double outer = 999,
  double inner = 10,
  double pressedRadius = 14,
}) {
  final restRadius = expressiveHorizontalGroupRadius(
    index,
    count,
    outer: outer,
    inner: inner,
  );
  return WidgetStateProperty.resolveWith((states) {
    if (states.contains(WidgetState.pressed)) {
      return RoundedRectangleBorder(borderRadius: BorderRadius.circular(pressedRadius));
    }
    return RoundedRectangleBorder(borderRadius: restRadius);
  });
}

/// Material 3 Expressive hero card with rich multi-stop gradient,
/// subtle scalloped organic silhouettes, procedural film-grain texture,
/// and spring press-morphing when interactive.
class ExpressiveGrainyCard extends StatefulWidget {
  const ExpressiveGrainyCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(22),
    this.radius = 32,
    this.gradientColors = const [
      AppColors.primary,
      Color(0xFF4338CA),
      AppColors.tertiary,
    ],
    this.shadowColor = const Color(0x362855FF),
    this.grainOpacity = 0.065,
    this.showScallops = true,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final List<Color> gradientColors;
  final Color shadowColor;
  final double grainOpacity;
  final bool showScallops;
  final VoidCallback? onTap;

  @override
  State<ExpressiveGrainyCard> createState() => _ExpressiveGrainyCardState();
}

class _ExpressiveGrainyCardState extends State<ExpressiveGrainyCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final effectiveRadius = widget.onTap != null && _pressed
        ? BorderRadius.circular(math.max(16.0, widget.radius - 14))
        : BorderRadius.circular(widget.radius);

    final card = AnimatedContainer(
      duration: AppTheme.expressiveDuration,
      curve: Curves.easeOutCubic,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: widget.gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: effectiveRadius,
        border: Border.all(color: Colors.white.withAlpha(42), width: 1),
        boxShadow: [
          BoxShadow(
            color: widget.shadowColor,
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Stack(
        children: [
          if (widget.showScallops) ...[
            Positioned(
              right: -34,
              top: -34,
              child: ExpressiveScallopDecor(
                size: 164,
                lobes: 8,
                depth: 0.11,
                color: Colors.white.withAlpha(24),
              ),
            ),
            Positioned(
              right: 42,
              bottom: -52,
              child: ExpressiveScallopDecor(
                size: 124,
                lobes: 10,
                depth: 0.09,
                color: Colors.white.withAlpha(16),
              ),
            ),
          ],
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _GrainTexturePainter(opacity: widget.grainOpacity),
              ),
            ),
          ),
          if (widget.onTap != null)
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: effectiveRadius,
                onTap: widget.onTap,
                onHighlightChanged: (v) {
                  if (_pressed != v) setState(() => _pressed = v);
                },
                child: AnimatedSize(
                  duration: AppTheme.expressiveDuration,
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: widget.padding,
                    child: widget.child,
                  ),
                ),
              ),
            )
          else
            AnimatedSize(
              duration: AppTheme.expressiveDuration,
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: Padding(
                padding: widget.padding,
                child: widget.child,
              ),
            ),
        ],
      ),
    );

    if (widget.onTap == null) return card;
    return AnimatedScale(
      scale: _pressed ? 0.98 : 1.0,
      duration: AppTheme.expressiveDuration,
      curve: AppTheme.expressiveSpringCurve,
      child: card,
    );
  }
}

class _GrainTexturePainter extends CustomPainter {
  _GrainTexturePainter({required this.opacity});

  final double opacity;

  static final List<({double x, double y, double size, bool light, double alphaScale})> _dots =
      () {
    final rng = math.Random(20261126);
    return List.generate(1400, (i) {
      return (
        x: rng.nextDouble(),
        y: rng.nextDouble(),
        size: 0.9 + rng.nextDouble() * 0.9,
        light: i.isEven,
        alphaScale: 0.45 + rng.nextDouble() * 0.55,
      );
    });
  }();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || opacity <= 0) return;
    final lightPaint = Paint()..style = PaintingStyle.fill;
    final darkPaint = Paint()..style = PaintingStyle.fill;

    for (final d in _dots) {
      final a = (opacity * d.alphaScale).clamp(0.0, 1.0);
      final paint = d.light
          ? (lightPaint..color = Colors.white.withValues(alpha: a))
          : (darkPaint..color = Colors.black.withValues(alpha: a * 0.75));
      canvas.drawRect(
        Rect.fromLTWH(d.x * size.width, d.y * size.height, d.size, d.size),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GrainTexturePainter oldDelegate) =>
      oldDelegate.opacity != opacity;
}

/// Subtle Material 3 Expressive grainy gradient canvas for the main app background.
class ExpressiveGrainyBackground extends StatelessWidget {
  const ExpressiveGrainyBackground({
    super.key,
    required this.child,
    this.grainOpacity = 0.032,
  });

  final Widget child;
  final double grainOpacity;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Color(0xFFF4F6FF),
                Color(0xFFEDF1FF),
                Color(0xFFF6F1FF),
                Color(0xFFF2F5FD),
              ],
              stops: [0.0, 0.38, 0.72, 1.0],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        Positioned(
          top: -120,
          right: -90,
          child: IgnorePointer(
            child: Container(
              width: 340,
              height: 340,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.primary.withValues(alpha: 0.06),
                    AppColors.primary.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          bottom: -140,
          left: -100,
          child: IgnorePointer(
            child: Container(
              width: 360,
              height: 360,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.tertiary.withValues(alpha: 0.055),
                    AppColors.tertiary.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _GrainTexturePainter(opacity: grainOpacity),
            ),
          ),
        ),
        child,
      ],
    );
  }
}
