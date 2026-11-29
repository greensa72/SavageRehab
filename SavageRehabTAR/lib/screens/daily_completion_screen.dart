import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:savage_rehab_for_concussion/nav.dart';
import 'package:savage_rehab_for_concussion/theme.dart';

class DailyCompletionScreen extends StatefulWidget {
  const DailyCompletionScreen({super.key});

  @override
  State<DailyCompletionScreen> createState() => _DailyCompletionScreenState();
}

class _DailyCompletionScreenState extends State<DailyCompletionScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              theme.colorScheme.primaryContainer,
              theme.colorScheme.surface,
            ],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: AppSpacing.paddingXl,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: AppSpacing.xl),
                Expanded(
                  child: Center(
                    child: AnimatedBuilder(
                      animation: CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
                      builder: (context, _) {
                        final t = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic).value;
                        return Transform.scale(
                          scale: 0.92 + (0.08 * t),
                          child: Opacity(
                            opacity: t,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _SparkleBadge(progress: t),
                                const SizedBox(height: AppSpacing.xl),
                                Text(
                                  'Congratulations',
                                  style: context.textStyles.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: AppSpacing.md),
                                Text(
                                  'You completed today\'s rehab plan.\nNice, steady progress.',
                                  style: context.textStyles.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant, height: 1.45),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: AppSpacing.lg),
                                Container(
                                  padding: AppSpacing.paddingLg,
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.surface.withValues(alpha: 0.8),
                                    borderRadius: BorderRadius.circular(AppRadius.lg),
                                    border: Border.all(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.35)),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(Icons.menu_book_rounded, color: theme.colorScheme.primary),
                                      const SizedBox(width: AppSpacing.md),
                                      Expanded(
                                        child: Text(
                                          'Next: watch a short education module to reinforce recovery habits.',
                                          style: context.textStyles.bodyMedium?.copyWith(height: 1.35),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => context.go(AppRoutes.education),
                  icon: const Icon(Icons.play_circle_fill_rounded),
                  label: const Text('Watch Education'),
                ),
                const SizedBox(height: AppSpacing.md),
                OutlinedButton(
                  onPressed: () => context.go(AppRoutes.home),
                  child: const Text('Back to Home'),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SparkleBadge extends StatelessWidget {
  const _SparkleBadge({required this.progress});
  final double progress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 112,
          height: 112,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: theme.colorScheme.primary.withValues(alpha: 0.12),
          ),
        ),
        Transform.rotate(
          angle: (1 - progress) * 0.25,
          child: Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  theme.colorScheme.primary.withValues(alpha: 0.95),
                  theme.colorScheme.tertiary.withValues(alpha: 0.9),
                ],
              ),
            ),
            child: Icon(Icons.check_rounded, size: 44, color: theme.colorScheme.onPrimary),
          ),
        ),
        for (int i = 0; i < 7; i++) _SparkleDot(index: i, progress: progress),
      ],
    );
  }
}

class _SparkleDot extends StatelessWidget {
  const _SparkleDot({required this.index, required this.progress});

  final int index;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final angle = (index / 7) * math.pi * 2;
    final radius = 64.0 + (progress * 10);
    final dx = math.cos(angle) * radius;
    final dy = math.sin(angle) * radius;
    final size = 6.0 + (2 * (1 - (progress - 0.4).abs()).clamp(0, 1));

    return Transform.translate(
      offset: Offset(dx, dy),
      child: Opacity(
        opacity: (progress * 1.15).clamp(0, 1),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: theme.colorScheme.primary.withValues(alpha: 0.55),
          ),
        ),
      ),
    );
  }
}
