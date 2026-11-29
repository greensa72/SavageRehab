import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../app_state.dart';
import '../nav.dart';
import '../theme.dart';
import 'package:savage_rehab_for_concussion/widgets/level_badge.dart';

class DailyPlanScreen extends StatelessWidget {
  const DailyPlanScreen({super.key});

  int? _extractLevel(String title) {
    final m = RegExp(r'\bLevel\s+(\d+)\b', caseSensitive: false).firstMatch(title);
    if (m == null) return null;
    return int.tryParse(m.group(1) ?? '');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Today's Plan"),
      ),
      body: Consumer<AppState>(
        builder: (context, appState, child) {
          final plan = appState.todayPlan;
          if (plan == null) {
            return Center(
              child: Text(
                'No plan available for today.',
                style: context.textStyles.headlineSmall,
              ),
            );
          }

          return SafeArea(
            child: ListView.separated(
              padding: AppSpacing.paddingXl,
              itemCount: plan.exercises.length + 1,
              separatorBuilder: (context, index) => const SizedBox(height: AppSpacing.lg),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                    child: Text(
                      'Complete these exercises slowly. If symptoms increase by more than 4 points, stop and rest.',
                      style: context.textStyles.titleLarge?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  );
                }

                final exercise = plan.exercises[index - 1];
                final isCompleted = appState.isExerciseCompleted(exercise.id);

                return _ExerciseCard(
                  exercise: exercise,
                  isCompleted: isCompleted,
                  onTap: () {
                    if (exercise.type == ExerciseType.aerobic) {
                      context.push(AppRoutes.aerobic, extra: exercise.id);
                    } else {
                      context.push(
                        AppRoutes.exercise,
                        extra: ExerciseNavArgs(exerciseId: exercise.id, level: _extractLevel(exercise.title)),
                      );
                    }
                  },
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _ExerciseCard extends StatelessWidget {
  final Exercise exercise;
  final bool isCompleted;
  final VoidCallback onTap;

  const _ExerciseCard({
    required this.exercise,
    required this.isCompleted,
    required this.onTap,
  });

  IconData _getIconForType(ExerciseType type) {
    switch (type) {
      case ExerciseType.aerobic:
        return Icons.directions_run;
      case ExerciseType.visual:
        return Icons.remove_red_eye;
      case ExerciseType.vestibular:
        return Icons.sync;
      case ExerciseType.balance:
        return Icons.accessibility_new;
      case ExerciseType.cognitive:
        return Icons.psychology;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final minutes = (exercise.durationSeconds / 60).round();

    return Card(
      color: isCompleted 
          ? theme.colorScheme.primaryContainer.withValues(alpha: 0.5) 
          : theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(
          color: isCompleted ? Colors.green.withValues(alpha: 0.5) : theme.colorScheme.outline.withValues(alpha: 0.2),
          width: 2,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Padding(
          padding: AppSpacing.paddingXl,
          child: Row(
            children: [
              Container(
                padding: AppSpacing.paddingLg,
                decoration: BoxDecoration(
                  color: isCompleted ? Colors.green.withValues(alpha: 0.2) : theme.colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isCompleted ? Icons.check : _getIconForType(exercise.type),
                  size: 32,
                  color: isCompleted ? Colors.green : theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: AppSpacing.xl),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      exercise.title,
                      style: context.textStyles.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        decoration: isCompleted ? TextDecoration.lineThrough : null,
                        color: isCompleted ? theme.colorScheme.onSurfaceVariant : theme.colorScheme.onSurface,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '$minutes min • ${exercise.type.name.capitalize()}',
                      style: context.textStyles.bodyLarge?.copyWith(
                        color: theme.colorScheme.secondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  LevelBadge(level: parseExerciseLevel(exercise.id)),
                  const SizedBox(height: 6),
                  Icon(Icons.chevron_right, size: 28, color: theme.colorScheme.onSurfaceVariant),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

extension StringExtension on String {
  String capitalize() {
    return "${this[0].toUpperCase()}${substring(1)}";
  }
}