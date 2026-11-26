import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'expressive_shapes.dart';

/// Official Budgetin Aja brand icon asset.
class AppBrandIcon extends StatelessWidget {
  const AppBrandIcon({super.key, this.size = 68});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/app_icon.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
    );
  }
}

class AppCard extends StatefulWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.backgroundColor,
    this.borderColor,
    this.radius = 28,
    this.borderRadius,
    this.elevated = true,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;
  final Color? borderColor;
  final double radius;
  final BorderRadius? borderRadius;
  final bool elevated;
  final VoidCallback? onTap;

  @override
  State<AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final bg = widget.backgroundColor ?? AppColors.surface;
    final hasCustomSurface =
        widget.backgroundColor != null && widget.backgroundColor != AppColors.surface;
    final useShadow = widget.elevated && !hasCustomSurface && widget.borderColor == null;

    final effectiveRadius = widget.onTap != null && _pressed
        ? BorderRadius.circular(math.max(14.0, widget.radius - 12))
        : (widget.borderRadius ?? BorderRadius.circular(widget.radius));

    final outerDecoration = BoxDecoration(
      borderRadius: effectiveRadius,
      border: widget.borderColor != null
          ? Border.all(color: widget.borderColor!, width: 1.2)
          : null,
      boxShadow: useShadow
          ? const [
              BoxShadow(
                color: Color(0x0E132252),
                blurRadius: 24,
                offset: Offset(0, 8),
              ),
              BoxShadow(
                color: Color(0x06132252),
                blurRadius: 5,
                offset: Offset(0, 2),
              ),
            ]
          : null,
    );

    if (widget.onTap == null) {
      return AnimatedContainer(
        duration: AppTheme.expressiveDuration,
        curve: Curves.easeOutCubic,
        decoration: outerDecoration,
        child: Material(
          color: bg,
          borderRadius: effectiveRadius,
          clipBehavior: Clip.antiAlias,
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
      );
    }

    return AnimatedScale(
      scale: _pressed ? 0.978 : 1.0,
      duration: AppTheme.expressiveDuration,
      curve: AppTheme.expressiveSpringCurve,
      child: AnimatedContainer(
        duration: AppTheme.expressiveDuration,
        curve: Curves.easeOutCubic,
        decoration: outerDecoration,
        child: Material(
          color: bg,
          borderRadius: effectiveRadius,
          clipBehavior: Clip.antiAlias,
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
        ),
      ),
    );
  }
}

class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 44,
        height: 4.5,
        decoration: BoxDecoration(
          color: AppColors.border,
          borderRadius: BorderRadius.circular(999),
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 22, 4, 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: -0.45,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.onPrimaryContainer,
                backgroundColor: AppColors.primarySoft,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                minimumSize: Size.zero,
                shape: const StadiumBorder(),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                actionLabel!,
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
            ),
        ],
      ),
    );
  }
}

class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.95,
                    height: 1.12,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.icon = Icons.savings_outlined,
  });

  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 74,
              height: 74,
              child: Material(
                color: AppColors.tertiarySoft,
                shape: const ScallopedShapeBorder(lobes: 8, depth: 0.10),
                child: Icon(icon, color: AppColors.tertiary, size: 32),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 17.5,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: -0.35,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13.5,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onAction,
                icon: const Icon(Icons.add, size: 18),
                label: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.color,
    required this.softColor,
    this.icon,
    this.onTap,
  });

  final String label;
  final Color color;
  final Color softColor;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // Interactive triggers get an expressive stadium pill;
    // static status tags stay distinct as compact tonal squircles.
    final radius = onTap != null ? 999.0 : 12.0;
    final badge = Container(
      padding: EdgeInsets.symmetric(
        horizontal: onTap != null ? 13 : 10,
        vertical: onTap != null ? 7 : 4.5,
      ),
      decoration: BoxDecoration(
        color: softColor,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: color,
              fontFeatures: AppTheme.tabularFigures,
            ),
          ),
          if (onTap != null) ...[
            const SizedBox(width: 3),
            Icon(Icons.chevron_right_rounded, size: 15, color: color),
          ],
        ],
      ),
    );
    if (onTap == null) return badge;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(radius),
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: onTap,
        child: badge,
      ),
    );
  }
}

class LabeledProgress extends StatelessWidget {
  const LabeledProgress({
    super.key,
    required this.percent,
    required this.color,
    this.height = 13,
    this.wavy = true,
  });

  final double? percent;
  final Color color;
  final double height;
  final bool wavy;

  @override
  Widget build(BuildContext context) {
    final clamped = percent == null ? null : (percent! / 100).clamp(0.0, 1.0);
    if (wavy) {
      return ExpressiveWavyProgress(
        value: clamped,
        color: color,
        height: height,
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: LinearProgressIndicator(
        value: clamped,
        minHeight: height,
        backgroundColor: AppColors.surfaceMuted,
        valueColor: AlwaysStoppedAnimation<Color>(color),
      ),
    );
  }
}

class KeyValueRow extends StatelessWidget {
  const KeyValueRow({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
    this.trailing,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (trailing != null) ...[trailing!, const SizedBox(width: 6)],
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: valueColor ?? AppColors.textPrimary,
              fontFeatures: AppTheme.tabularFigures,
            ),
          ),
        ],
      ),
    );
  }
}

class SegmentedChoice<T> extends StatelessWidget {
  const SegmentedChoice({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(options[i].$1),
                child: AnimatedContainer(
                  duration: AppTheme.expressiveDuration,
                  curve: AppTheme.expressiveSpringCurve,
                  padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
                  decoration: BoxDecoration(
                    color: options[i].$1 == value
                        ? AppColors.primarySoft
                        : AppColors.surfaceContainerLow,
                    borderRadius: options[i].$1 == value
                        ? BorderRadius.circular(999)
                        : expressiveHorizontalGroupRadius(
                            i,
                            options.length,
                            outer: 999,
                            inner: 12,
                          ),
                  ),
                  child: AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    style: TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 14,
                      fontWeight:
                          options[i].$1 == value ? FontWeight.w800 : FontWeight.w600,
                      color: options[i].$1 == value
                          ? AppColors.onPrimaryContainer
                          : AppColors.textSecondary,
                    ),
                    child: Text(
                      options[i].$2,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
