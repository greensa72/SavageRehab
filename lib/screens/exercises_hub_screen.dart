import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:savage_rehab_for_concussion/nav.dart';
import 'package:savage_rehab_for_concussion/app_state.dart';

class ExercisesHubScreen extends StatelessWidget {
  const ExercisesHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Exercises'),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Text(
            'Pick a category. Each exercise is designed to be simple, calm, and repeatable.',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          _ExerciseCategoryCard(
            title: 'Aerobic',
            subtitle: 'Guided walk / bike dose with symptom check-ins.',
            icon: Icons.directions_walk_rounded,
            onTap: () {
              final appState = context.read<AppState>();
              () async {
                if (!appState.isAerobicSetupComplete) {
                  final completed = await context.push<bool>(AppRoutes.aerobicSetup);
                  if (completed != true || !context.mounted) return;
                }
                context.go('/exercises/aerobic');
              }();
            },
          ),
          const SizedBox(height: 12),
          _ExerciseCategoryCard(
            title: 'Visual',
            subtitle: 'Convergence and visual tolerance.',
            icon: Icons.visibility_rounded,
            onTap: () => context.go('/exercises/visual'),
          ),
          const SizedBox(height: 12),
          _ExerciseCategoryCard(
            title: 'Vestibular',
            subtitle: 'VOR x1 with metronome pacing.',
            icon: Icons.sync_alt_rounded,
            onTap: () => context.go('/exercises/vestibular'),
          ),
          const SizedBox(height: 12),
          _ExerciseCategoryCard(
            title: 'Balance',
            subtitle: 'Start with feet-together, then progress step-by-step.',
            icon: Icons.accessibility_new_rounded,
            onTap: () => context.go('/exercises/balance'),
          ),
        ],
      ),
    );
  }
}

class _ExerciseCategoryCard extends StatelessWidget {
  const _ExerciseCategoryCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    return InkWell(
      onTap: onTap,
      splashColor: Colors.transparent,
      highlightColor: theme.colorScheme.primary.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: theme.dividerColor.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: theme.colorScheme.onPrimaryContainer),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(subtitle, style: textTheme.bodySmall),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: theme.colorScheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
