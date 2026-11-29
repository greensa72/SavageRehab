import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../app_state.dart';
import '../nav.dart';
import '../theme.dart';
import 'setup_wizard_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AppState>(
      builder: (context, appState, child) {
        if (!appState.isInitialized) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        if (!appState.onboardingComplete) {
          return const SetupWizardScreen();
        }

        final todaySymptom = appState.getSymptomForToday();
        final hasLoggedSymptoms = todaySymptom != null;

        final plan = appState.todayPlan;
        final planProgress = plan != null ? plan.progress : 0.0;
        final isPlanCompleted = plan?.isFullyCompleted ?? false;

        return Scaffold(
          body: SafeArea(
            child: SingleChildScrollView(
              padding: AppSpacing.paddingLg,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 10),
                  const _SavageRehabMark(),
                  const SizedBox(height: 18),
                  Container(
                    padding: AppSpacing.paddingXl,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(AppRadius.xl),
                      border: Border.all(color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.12)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Welcome', style: context.textStyles.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
                        const SizedBox(height: 8),
                        Text(
                          'Concussions are common — and most people improve with the right mix of rest, gentle activity, and gradual progression. This wellness app helps you log symptoms, follow a simple daily plan, and learn what to watch for as you build tolerance.',
                          style: context.textStyles.bodyLarge?.copyWith(height: 1.45),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Not medical advice. If you feel unsafe, worsening rapidly, or have “red flag” symptoms, seek medical care.',
                          style: context.textStyles.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.35),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxl),

                  _HomeCard(
                    title: '1. Symptom Check',
                    subtitle: hasLoggedSymptoms
                        ? 'Completed today (Score: ${todaySymptom.score}/10)'
                        : 'Log your daily symptoms to start your plan',
                    icon: Icons.favorite,
                    isCompleted: hasLoggedSymptoms,
                    onTap: () => context.push(AppRoutes.symptomCheck),
                  ),

                  const SizedBox(height: AppSpacing.lg),

                  _HomeCard(
                    title: "2. Today's Plan",
                    subtitle: isPlanCompleted ? 'All exercises completed!' : 'Tap to view and start your exercises',
                    icon: Icons.fitness_center,
                    isCompleted: isPlanCompleted,
                    progress: planProgress,
                    isEnabled: hasLoggedSymptoms,
                    onTap: () {
                      if (hasLoggedSymptoms) {
                        context.push(AppRoutes.dailyPlan);
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Please log your symptoms first.')),
                        );
                      }
                    },
                  ),

                  const SizedBox(height: AppSpacing.lg),

                  _HomeCard(
                    title: 'Progress & Trends',
                    subtitle: 'View your symptom and exercise history',
                    icon: Icons.trending_up,
                    onTap: () => context.push(AppRoutes.progress),
                  ),

                  const SizedBox(height: AppSpacing.lg),

                  _HomeCard(
                    title: 'Education Library',
                    subtitle: 'Learn more about concussion recovery',
                    icon: Icons.menu_book,
                    onTap: () => context.push(AppRoutes.education),
                  ),

                  const SizedBox(height: AppSpacing.lg),
                  _HomeCard(
                    title: 'Cognitive Activities',
                    subtitle: 'Simple, calming brain games (symptom-limited).',
                    icon: Icons.extension_rounded,
                    onTap: () => context.go(AppRoutes.cognitive),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SavageRehabMark extends StatelessWidget {
  const _SavageRehabMark();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(
          'S',
          style: theme.textTheme.displayLarge?.copyWith(fontWeight: FontWeight.w900, letterSpacing: -2),
        ),
        Transform.translate(
          offset: const Offset(0, -10),
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.diagonal3Values(-1, 1, 1),
            child: Text(
              'R',
              style: theme.textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w900, letterSpacing: -1),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Savage Rehab for Concussion',
          style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant, fontWeight: FontWeight.w700),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _HomeCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool isCompleted;
  final double? progress;
  final bool isEnabled;
  final VoidCallback onTap;

  const _HomeCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.isCompleted = false,
    this.progress,
    this.isEnabled = true,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final opacity = isEnabled ? 1.0 : 0.5;

    return Opacity(
      opacity: opacity,
      child: Card(
        color: isCompleted ? theme.colorScheme.primaryContainer.withValues(alpha: 0.5) : theme.colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(
            color: theme.colorScheme.primary.withValues(alpha: 0.2),
            width: 2,
          ),
        ),
        child: InkWell(
          onTap: isEnabled ? onTap : null,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: Padding(
            padding: AppSpacing.paddingXl,
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 40,
                  color: isCompleted ? Colors.green : theme.colorScheme.primary,
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: context.textStyles.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        subtitle,
                        style: context.textStyles.bodyLarge?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (progress != null && progress! > 0 && !isCompleted) ...[
                        const SizedBox(height: AppSpacing.sm),
                        LinearProgressIndicator(
                          value: progress,
                          backgroundColor: theme.colorScheme.surfaceContainerHighest,
                          valueColor: AlwaysStoppedAnimation<Color>(theme.colorScheme.primary),
                          minHeight: 8,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Icon(
                  isCompleted ? Icons.check_circle : Icons.chevron_right,
                  size: 32,
                  color: isCompleted ? Colors.green : theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
