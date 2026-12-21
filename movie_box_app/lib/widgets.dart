import 'package:flutter/material.dart';

import 'theme.dart';

/// Performance-friendly dark glass surface without expensive BackdropFilter blurs.
class GlassSurface extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final BorderRadius? borderRadius;
  final Color color;
  final Color borderColor;
  final double borderWidth;

  const GlassSurface({
    super.key,
    required this.child,
    this.padding,
    this.borderRadius,
    this.color = AppColors.surfaceGlass,
    this.borderColor = AppColors.border,
    this.borderWidth = 1,
  });

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? AppRadii.lgAll;
    return Material(
      color: color,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: borderColor, width: borderWidth),
      ),
      child: padding == null
          ? child
          : Padding(padding: padding!, child: child),
    );
  }
}

/// Lightweight press scale micro-interaction optimized for low-end Android devices.
class PressScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final BorderRadius? borderRadius;
  final double pressedScale;

  const PressScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.borderRadius,
    this.pressedScale = 0.965,
  });

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value || !mounted) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final scaled = AnimatedScale(
      scale: _pressed && !reduce ? widget.pressedScale : 1,
      duration: reduce ? Duration.zero : AppMotion.fast,
      curve: Curves.easeOutCubic,
      child: widget.child,
    );
    if (widget.onTap == null && widget.onLongPress == null) return scaled;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        borderRadius: widget.borderRadius ?? AppRadii.mdAll,
        focusColor: AppColors.focusRing,
        splashColor: AppColors.accentGlow,
        highlightColor: Colors.transparent,
        child: scaled,
      ),
    );
  }
}

/// Low-overhead shimmer box that stops ticking when offstage, paused, or reduced motion is on.
class ShimmerBox extends StatefulWidget {
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;

  const ShimmerBox({
    super.key,
    this.width,
    this.height,
    this.borderRadius,
  });

  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  bool _foreground = true;
  bool _motionEnabled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motionEnabled =
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context) &&
        !MediaQuery.accessibleNavigationOf(context);
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  void _sync() {
    if (_motionEnabled && _foreground) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final radius = widget.borderRadius ?? AppRadii.mdAll;
    if (!_motionEnabled) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: radius,
        ),
      );
    }
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final shift = _controller.value * 2 - 1;
          return Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                begin: Alignment(shift - 1.0, -0.2),
                end: Alignment(shift + 1.0, 0.2),
                colors: const [
                  AppColors.surface,
                  AppColors.surfaceHighlight,
                  AppColors.surface,
                ],
                stops: const [0.1, 0.5, 0.9],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Compact pill displaying a rating value from real API metadata.
class RatingBadge extends StatelessWidget {
  final String rating;
  final bool compact;

  const RatingBadge({super.key, required this.rating, this.compact = false});

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(
      horizontal: compact ? 6 : 8,
      vertical: compact ? 3 : 4,
    ),
    decoration: BoxDecoration(
      color: const Color(0xCC08090D),
      borderRadius: AppRadii.pillAll,
      border: Border.all(color: const Color(0x33FBBF24)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.star_rounded,
          color: AppColors.star,
          size: compact ? 12 : 14,
        ),
        const SizedBox(width: 3),
        Text(
          rating,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: compact ? 11 : 12,
            fontWeight: FontWeight.w700,
            height: 1,
          ),
        ),
      ],
    ),
  );
}

/// Subtle violet pill tag for genres, media kind, or quality metadata.
class MetaPill extends StatelessWidget {
  final String label;
  final bool accent;
  final IconData? icon;

  const MetaPill({
    super.key,
    required this.label,
    this.accent = false,
    this.icon,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: accent ? AppColors.accentSoft : AppColors.surfaceElevated,
      borderRadius: AppRadii.pillAll,
      border: Border.all(
        color: accent ? AppColors.borderAccent : AppColors.border,
      ),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(
            icon,
            size: 13,
            color: accent ? AppColors.accentBright : AppColors.textSecondary,
          ),
          const SizedBox(width: 4),
        ],
        Text(
          label,
          style: TextStyle(
            color: accent ? AppColors.accentBright : AppColors.textSecondary,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
            height: 1.1,
          ),
        ),
      ],
    ),
  );
}

/// Editorial section header with a restrained violet accent bar.
class SectionHeading extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  const SectionHeading(
    this.title, {
    super.key,
    this.subtitle,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(18, 22, 18, 12),
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 3.5,
          height: subtitle == null ? 18 : 24,
          decoration: BoxDecoration(
            borderRadius: AppRadii.pillAll,
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.accentBright, AppColors.accent],
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// Clean brand mark used in the Home floating header.
class MovieBoxWordmark extends StatelessWidget {
  final String? title;

  const MovieBoxWordmark({super.key, this.title});

  @override
  Widget build(BuildContext context) {
    final text = title ?? 'MovieBox';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            borderRadius: AppRadii.smAll,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.accentBright, AppColors.accent],
            ),
          ),
          child: const Icon(
            Icons.play_arrow_rounded,
            color: AppColors.onAccent,
            size: 20,
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
            ),
          ),
        ),
      ],
    );
  }
}

/// Subtle static radial ambient lighting in the background (zero animation cost).
class AmbientGlowBackdrop extends StatelessWidget {
  final Widget child;
  final Alignment alignment;

  const AmbientGlowBackdrop({
    super.key,
    required this.child,
    this.alignment = const Alignment(0.75, -0.95),
  });

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.background,
      gradient: RadialGradient(
        center: alignment,
        radius: 1.05,
        colors: const [
          Color(0x228B5CF6),
          Color(0x0A5B21B6),
          AppColors.background,
        ],
        stops: const [0.0, 0.4, 1.0],
      ),
    ),
    child: child,
  );
}
