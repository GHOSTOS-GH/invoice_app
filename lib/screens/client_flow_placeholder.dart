import 'dart:async';

import 'package:flutter/material.dart';

import '../services/demo_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

class ClientFlowPlaceholder extends StatelessWidget {
  const ClientFlowPlaceholder({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
  });

  final String title;
  final String description;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 56, color: colors.primary),
              const SizedBox(height: AppSpacing.lg),
              Text(
                description,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DemoBanner extends StatefulWidget {
  const DemoBanner({
    super.key,
    required this.remaining,
    required this.onExpired,
    required this.onActivate,
  });

  final Duration remaining;
  final VoidCallback onExpired;
  final VoidCallback onActivate;

  @override
  State<DemoBanner> createState() => _DemoBannerState();
}

class _DemoBannerState extends State<DemoBanner> {
  Timer? _timer;
  late DateTime _expiresAt;
  late DateTime _lastPersistedAt;
  late Duration _remaining;
  bool _expirationReported = false;

  @override
  void initState() {
    super.initState();
    _setExpiration(widget.remaining);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _update());
  }

  @override
  void didUpdateWidget(covariant DemoBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.remaining != widget.remaining) {
      _expirationReported = false;
      _setExpiration(widget.remaining);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _setExpiration(Duration remaining) {
    _remaining = remaining;
    final now = DateTime.now();
    _expiresAt = now.add(remaining);
    _lastPersistedAt = now;
  }

  void _update() {
    final now = DateTime.now();
    final remaining = _expiresAt.difference(now);
    if (remaining <= Duration.zero) {
      _reportExpiration();
      return;
    }
    if (remaining.inSeconds != _remaining.inSeconds && mounted) {
      setState(() => _remaining = remaining);
    }
    if (now.difference(_lastPersistedAt) >= const Duration(seconds: 15)) {
      _lastPersistedAt = now;
      unawaited(_persistClock());
    }
  }

  Future<void> _persistClock() async {
    final remaining = await DemoService.instance.refreshRemaining();
    if (!mounted) return;
    if (remaining <= Duration.zero) _reportExpiration();
  }

  void _reportExpiration() {
    if (mounted) setState(() => _remaining = Duration.zero);
    if (!_expirationReported && mounted) {
      _expirationReported = true;
      widget.onExpired();
    }
    _timer?.cancel();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final countdown = '${_remaining.inMinutes.toString().padLeft(2, '0')}:'
        '${(_remaining.inSeconds % 60).toString().padLeft(2, '0')}';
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
                child: const Text('Activer'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
