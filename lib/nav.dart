import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'screens/home_screen.dart';
import 'screens/symptom_check_screen.dart';
import 'screens/daily_plan_screen.dart';
import 'screens/exercise_screen.dart';
import 'screens/aerobic_screen.dart';
import 'screens/progress_screen.dart';
import 'screens/education_screen.dart';
import 'screens/education_topic_screen.dart';
import 'screens/exercises_hub_screen.dart';
import 'screens/daily_completion_screen.dart';
import 'screens/cognitive_screen.dart';
import 'screens/exercise_category_screen.dart';
import 'screens/aerobic_setup_screen.dart';

/// Navigation args for opening an exercise.
///
/// We keep this small and `const`-friendly so we can pass richer data through
/// `GoRouterState.extra` without changing URL routing.
class ExerciseNavArgs {
  const ExerciseNavArgs({required this.exerciseId, this.level});
  final String exerciseId;
  final int? level;
}

class AppRouter {
  static final GoRouter router = GoRouter(
    initialLocation: AppRoutes.home,
    routes: [
      ShellRoute(
        builder: (context, state, child) => _AppShell(child: child),
        routes: [
          GoRoute(
            path: AppRoutes.home,
            name: 'home',
            pageBuilder: (context, state) => NoTransitionPage(child: const HomeScreen()),
          ),
          GoRoute(
            path: AppRoutes.dailyPlan,
            name: 'dailyPlan',
            pageBuilder: (context, state) => NoTransitionPage(child: const DailyPlanScreen()),
          ),
          GoRoute(
            path: AppRoutes.symptomLog,
            name: 'symptomLog',
            pageBuilder: (context, state) => NoTransitionPage(child: const SymptomCheckScreen()),
          ),
          GoRoute(
            path: AppRoutes.exercises,
            name: 'exercises',
            pageBuilder: (context, state) => NoTransitionPage(child: const ExercisesHubScreen()),
          ),
          GoRoute(
            path: AppRoutes.exerciseCategory,
            name: 'exerciseCategory',
            pageBuilder: (context, state) {
              final category = state.pathParameters['category'] ?? 'aerobic';
              return NoTransitionPage(child: ExerciseCategoryScreen(category: category));
            },
          ),
          GoRoute(
            path: AppRoutes.cognitive,
            name: 'cognitive',
            pageBuilder: (context, state) => NoTransitionPage(child: const CognitiveScreen()),
          ),
          GoRoute(
            path: AppRoutes.education,
            name: 'education',
            pageBuilder: (context, state) => NoTransitionPage(child: const EducationScreen()),
          ),
          GoRoute(
            path: AppRoutes.progress,
            name: 'progress',
            pageBuilder: (context, state) => NoTransitionPage(child: const ProgressScreen()),
          ),
        ],
      ),
      // Modal/secondary pages (no bottom nav)
      GoRoute(
        path: AppRoutes.symptomCheck,
        name: 'symptomCheck',
        pageBuilder: (context, state) {
          final prompt = state.uri.queryParameters['prompt'];
          return NoTransitionPage(
            child: SymptomCheckScreen(
              isModal: true,
              title: 'Quick symptom check',
              question: prompt ?? 'How are your symptoms right now?',
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.exercise,
        name: 'exercise',
        pageBuilder: (context, state) {
          final extra = state.extra;
          if (extra is ExerciseNavArgs) {
            return NoTransitionPage(child: ExerciseScreen(exerciseId: extra.exerciseId, level: extra.level));
          }
          final exerciseId = extra as String?;
          return NoTransitionPage(child: ExerciseScreen(exerciseId: exerciseId ?? ''));
        },
      ),
      GoRoute(
        path: AppRoutes.aerobic,
        name: 'aerobic',
        pageBuilder: (context, state) {
          final exerciseId = state.extra as String?;
          return NoTransitionPage(child: AerobicScreen(exerciseId: exerciseId ?? ''));
        },
      ),
      GoRoute(
        path: AppRoutes.aerobicSetup,
        name: 'aerobicSetup',
        pageBuilder: (context, state) => const NoTransitionPage(child: AerobicSetupScreen()),
      ),
      GoRoute(
        path: AppRoutes.educationTopic,
        name: 'educationTopic',
        pageBuilder: (context, state) {
          final topicId = state.extra as String?;
          return NoTransitionPage(child: EducationTopicScreen(topicId: topicId ?? ''));
        },
      ),
      GoRoute(
        path: AppRoutes.dailyComplete,
        name: 'dailyComplete',
        pageBuilder: (context, state) => const NoTransitionPage(child: DailyCompletionScreen()),
      ),
    ],
  );
}

class _AppShell extends StatelessWidget {
  const _AppShell({required this.child});
  final Widget child;

  static const _tabs = <_ShellTab>[
    _ShellTab(label: 'Home', icon: Icons.home_rounded, route: AppRoutes.home),
    _ShellTab(label: "Today", icon: Icons.today_rounded, route: AppRoutes.dailyPlan),
    _ShellTab(label: 'Symptoms', icon: Icons.monitor_heart_rounded, route: AppRoutes.symptomLog),
    _ShellTab(label: 'Exercises', icon: Icons.fitness_center_rounded, route: AppRoutes.exercises),
    _ShellTab(label: 'Cognitive', icon: Icons.extension_rounded, route: AppRoutes.cognitive),
    _ShellTab(label: 'Education', icon: Icons.menu_book_rounded, route: AppRoutes.education),
    _ShellTab(label: 'Progress', icon: Icons.insights_rounded, route: AppRoutes.progress),
  ];

  int _locationToIndex(String location) {
    final idx = _tabs.indexWhere((t) => location == t.route || location.startsWith('${t.route}/'));
    return idx >= 0 ? idx : 0;
  }

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).uri.toString();
    final currentIndex = _locationToIndex(location);
    final theme = Theme.of(context);

    return Scaffold(
      body: child,
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            border: Border(top: BorderSide(color: theme.dividerColor.withValues(alpha: 0.25))),
          ),
          child: NavigationBar(
            selectedIndex: currentIndex,
            onDestinationSelected: (i) {
              final dest = _tabs[i];
              if (dest.route != location) context.go(dest.route);
            },
            destinations: [
              for (final tab in _tabs)
                NavigationDestination(
                  icon: Icon(tab.icon),
                  label: tab.label,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShellTab {
  const _ShellTab({required this.label, required this.icon, required this.route});
  final String label;
  final IconData icon;
  final String route;
}

class AppRoutes {
  static const String home = '/';
  static const String symptomLog = '/symptoms';
  static const String symptomCheck = '/symptoms/check';
  static const String dailyPlan = '/dailyPlan';
  static const String exercises = '/exercises';
  static const String exerciseCategory = '/exercises/:category';
  static const String exercise = '/exercise';
  static const String aerobic = '/aerobic';
  static const String aerobicSetup = '/aerobic/setup';
  static const String progress = '/progress';
  static const String cognitive = '/cognitive';
  static const String education = '/education';
  static const String educationTopic = '/education/topic';
  static const String dailyComplete = '/dailyComplete';
}
