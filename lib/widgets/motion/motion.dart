// lib/widgets/motion/motion.dart
// Kit de mouvement maison, sans dépendance. Tous les widgets respectent
// MediaQuery.disableAnimationsOf.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/formatters.dart';

/// Apparition en fondu + glissement vertical, en cascade (40 ms par index,
/// plafonnée à 8). Instantanée si les animations sont désactivées.
class FadeSlideIn extends StatefulWidget {
  final Widget child;
  final int index;
  final Duration duration;
  final double offset;

  const FadeSlideIn({
    super.key,
    required this.child,
    this.index = 0,
    this.duration = const Duration(milliseconds: 280),
    this.offset = 14,
  });

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Duration _delay;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _delay = Duration(milliseconds: 40 * widget.index.clamp(0, 8));
    // Durée totale (délai de cascade compris) plafonnée à 600 ms.
    _controller = AnimationController(
      vsync: this,
      duration: _delay + widget.duration,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 1;
    } else if (!_started) {
      _started = true;
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    final totalMs = (_delay + widget.duration).inMilliseconds;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = ((_controller.value * totalMs - _delay.inMilliseconds) /
                widget.duration.inMilliseconds)
            .clamp(0.0, 1.0);
        final eased = Curves.easeOutCubic.transform(t);
        return Opacity(
          opacity: eased,
          child: Transform.translate(
            offset: Offset(0, widget.offset * (1 - eased)),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// Compteur animé de 600 ms sur un montant FCFA formaté.
class AnimatedAmount extends StatefulWidget {
  final int amount;
  final TextStyle? style;
  final Color? color;
  final bool showCurrency;
  final TextAlign? textAlign;
  final AmountVisualSize size;

  const AnimatedAmount({
    super.key,
    required this.amount,
    this.style,
    this.color,
    this.showCurrency = true,
    this.textAlign,
    this.size = AmountVisualSize.medium,
  });

  @override
  State<AnimatedAmount> createState() => _AnimatedAmountState();
}

enum AmountVisualSize { hero, large, medium, small }

class _AnimatedAmountState extends State<AnimatedAmount>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late int _from;
  late int _to;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _from = 0;
    _to = widget.amount;
    _controller = AnimationController(
      vsync: this,
      duration: kMotionAmount,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 1;
    } else if (!_started) {
      _started = true;
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(covariant AnimatedAmount oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.amount != widget.amount) {
      _from = oldWidget.amount;
      _to = widget.amount;
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.stop();
        _controller.value = 1;
      } else {
        _started = true;
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  TextStyle _resolvedStyle(BuildContext context) {
    if (widget.style != null) {
      return widget.style!.copyWith(
        color: widget.color ?? widget.style!.color,
      );
    }
    final base = switch (widget.size) {
      AmountVisualSize.hero => AppTypography.heroAmount,
      AmountVisualSize.large =>
        Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700) ??
            AppTypography.heroAmount,
      AmountVisualSize.medium =>
        Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700) ??
            AppTypography.heroAmount,
      AmountVisualSize.small =>
        Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600) ??
            AppTypography.heroAmount,
    };
    final colors = AppColors.of(context);
    return AppTypography.withTabular(base).copyWith(
          color: widget.color ?? colors.textStrong,
        );
  }

  @override
  Widget build(BuildContext context) {
    final style = _resolvedStyle(context);
    final disable = MediaQuery.disableAnimationsOf(context);
    String label(int v) =>
        widget.showCurrency ? formatCurrency(v) : formatNumber(v);
    final spoken = widget.showCurrency
        ? formatCurrencySpoken(_to)
        : formatNumberSpoken(_to);
    final Widget content = disable
        ? Text(
            label(_to),
            textAlign: widget.textAlign,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: style,
          )
        : AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = Curves.easeOutCubic.transform(_controller.value);
              final current = (_from + (_to - _from) * t).round();
              return Text(
                label(current),
                textAlign: widget.textAlign,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: style,
              );
            },
          );
    return Semantics(
      label: spoken,
      excludeSemantics: true,
      child: content,
    );
  }
}

/// Réduction douce à l'appui (0,97), respecte les animations désactivées.
class PressableScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double scale;

  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.scale = 0.97,
  });

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final disable = MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: widget.onTap == null || disable
          ? null
          : (_) => setState(() => _pressed = true),
      onTapUp: widget.onTap == null || disable
          ? null
          : (_) => setState(() => _pressed = false),
      onTapCancel: widget.onTap == null || disable
          ? null
          : () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? widget.scale : 1,
        duration: disable
            ? Duration.zero
            : const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Coche de succès animée (700 ms, CustomPainter).
class SuccessCheck extends StatefulWidget {
  final double size;
  final Color? color;
  final VoidCallback? onCompleted;

  const SuccessCheck({
    super.key,
    this.size = 72,
    this.color,
    this.onCompleted,
  });

  @override
  State<SuccessCheck> createState() => _SuccessCheckState();
}

class _SuccessCheckState extends State<SuccessCheck>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _started = false;
  bool _notified = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: kMotionSuccess,
    );
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _notified = true;
        widget.onCompleted?.call();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 1;
      if (!_notified) {
        _notified = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onCompleted?.call();
        });
      }
    } else if (!_started) {
      _started = true;
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final color = widget.color ?? colors.success;
    final disable = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: disable
          ? CustomPaint(painter: _CheckPainter(1, color))
          : AnimatedBuilder(
              animation: _controller,
              builder: (context, _) => CustomPaint(
                painter: _CheckPainter(
                  Curves.easeOutCubic.transform(_controller.value),
                  color,
                ),
              ),
            ),
    );
  }
}

class _CheckPainter extends CustomPainter {
  final double progress;
  final Color color;

  _CheckPainter(this.progress, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;
    final fill = Paint()..color = color;
    final circleProgress = (progress / 0.45).clamp(0.0, 1.0);
    canvas.drawCircle(
      center,
      radius * Curves.easeOutBack.transform(circleProgress),
      fill,
    );
    final checkProgress = ((progress - 0.35) / 0.65).clamp(0.0, 1.0);
    if (checkProgress <= 0) return;
    final stroke = Paint()
      ..color = PaperColors.sheet
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * 0.16
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final p1 = Offset(center.dx - radius * 0.38, center.dy + radius * 0.02);
    final p2 = Offset(center.dx - radius * 0.10, center.dy + radius * 0.30);
    final p3 = Offset(center.dx + radius * 0.42, center.dy - radius * 0.26);
    final path = Path()..moveTo(p1.dx, p1.dy);
    if (checkProgress <= 0.5) {
      final t = checkProgress / 0.5;
      path.lineTo(p1.dx + (p2.dx - p1.dx) * t, p1.dy + (p2.dy - p1.dy) * t);
    } else {
      path.lineTo(p2.dx, p2.dy);
      final t = (checkProgress - 0.5) / 0.5;
      path.lineTo(p2.dx + (p3.dx - p2.dx) * t, p2.dy + (p3.dy - p2.dy) * t);
    }
    canvas.drawPath(path, stroke);
  }

  @override
  bool shouldRepaint(covariant _CheckPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

/// Bloc scintillant de chargement (utilisé par SkeletonLoader).
class ShimmerBox extends StatefulWidget {
  final double width;
  final double height;
  final double radius;

  const ShimmerBox({
    super.key,
    this.width = double.infinity,
    this.height = 20,
    this.radius = 8,
  });

  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: kMotionShimmer,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      if (_controller.isAnimating) _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final base = Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: colors.border,
        borderRadius: BorderRadius.circular(widget.radius),
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) return base;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = Curves.easeInOut.transform(_controller.value);
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(-1 + 2 * t, 0),
              end: Alignment(-0.4 + 2 * t, 0),
              colors: [
                colors.border.withValues(alpha: 0.55),
                colors.surfaceAlt,
                colors.border.withValues(alpha: 0.55),
              ],
            ),
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        );
      },
    );
  }
}

/// Espacement standard des animations (documentation / tests).
const Duration kMotionAmount = Duration(milliseconds: 600);
const Duration kMotionSuccess = Duration(milliseconds: 600);
const Duration kMotionShimmer = Duration(milliseconds: 600);
const int kMotionCascadeStepMs = 40;
const int kMotionCascadeCap = 8;
const double kMinMotionTapTarget = kMinTapTarget;
