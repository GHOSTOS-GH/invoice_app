import 'package:flutter/material.dart';

import '../services/demo_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

class DemoBanner extends StatefulWidget {
  const DemoBanner({
    super.key,
    required this.service,
    required this.onExpired,
    required this.onActivate,
  });

  final DemoService service;
  final VoidCallback onExpired;
  final VoidCallback onActivate;

  @override
  State<DemoBanner> createState() => _DemoBannerState();
}

class _DemoBannerState extends State<DemoBanner> {
  late Duration _remaining;
  bool _expirationReported = false;

  @override
  void initState() {
    super.initState();
    _remaining = widget.service.remaining;
    widget.service.addListener(_onDemoChanged);
    _reportExpirationIfNeeded();
  }

  @override
  void didUpdateWidget(covariant DemoBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.service != widget.service) {
      oldWidget.service.removeListener(_onDemoChanged);
      widget.service.addListener(_onDemoChanged);
    }
    _remaining = widget.service.remaining;
    _reportExpirationIfNeeded();
  }

  @override
  void dispose() {
    widget.service.removeListener(_onDemoChanged);
    super.dispose();
  }

  void _onDemoChanged() {
    final remaining = widget.service.remaining;
    if (!mounted) return;
    if (remaining != _remaining) {
      setState(() => _remaining = remaining);
    }
    _reportExpirationIfNeeded();
  }

  void _reportExpirationIfNeeded() {
    if (_remaining > Duration.zero || _expirationReported) return;
    _expirationReported = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onExpired();
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final seconds =
        (_remaining.inMilliseconds + 999) ~/ Duration.millisecondsPerSecond;
    final countdown = '${(seconds ~/ 60).toString().padLeft(2, '0')}:'
        '${(seconds % 60).toString().padLeft(2, '0')}';
    return Material(
      color: colors.primary.withValues(alpha: 0.10),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Démo : $countdown restantes',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
              TextButton(
                onPressed: widget.onActivate,
                child: const Text('Payer maintenant'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
