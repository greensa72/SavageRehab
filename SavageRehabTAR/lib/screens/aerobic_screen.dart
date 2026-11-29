import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../app_state.dart';
import '../nav.dart';
import '../theme.dart';

class AerobicScreen extends StatefulWidget {
  final String exerciseId;

  const AerobicScreen({super.key, required this.exerciseId});

  @override
  State<AerobicScreen> createState() => _AerobicScreenState();
}

class _AerobicScreenState extends State<AerobicScreen> {
  Timer? _timer;
  int _remainingSeconds = 0;
  int _totalSeconds = 0;
  bool _isRunning = false;
  Exercise? _exercise;

  bool _promptedStart = false;
  bool _promptedHalf = false;
  bool _promptedEnd = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybeRunAerobicSetup();
      final appState = context.read<AppState>();
      final exercise = appState.getExerciseById(widget.exerciseId);
      if (exercise != null) {
        setState(() {
          _exercise = exercise;
          _remainingSeconds = exercise.durationSeconds;
            _totalSeconds = exercise.durationSeconds;
        });
      }
    });
  }

  Future<void> _maybeRunAerobicSetup() async {
    final appState = context.read<AppState>();
    // Aerobic setup now runs before the aerobic progression list is shown.
    // Keep this as a no-op for backwards compatibility in case AerobicScreen
    // is deep-linked directly.
    if (!appState.isAerobicSetupComplete) {
      await context.push('/aerobic/setup');
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _toggleTimer() async {
    if (_isRunning) {
      _timer?.cancel();
      setState(() => _isRunning = false);
      return;
    }

    if (!_promptedStart) {
      final didPrompt = await _promptSymptoms('Start');
      if (!didPrompt) return;
      _promptedStart = true;
    }

    setState(() => _isRunning = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      if (!mounted) return;

      if (_remainingSeconds > 0) {
        setState(() => _remainingSeconds--);

        final halfPoint = (_totalSeconds / 2).round();
        if (!_promptedHalf && _remainingSeconds == halfPoint) {
          _timer?.cancel();
          setState(() => _isRunning = false);
          final didPrompt = await _promptSymptoms('Halfway');
          if (didPrompt) {
            _promptedHalf = true;
            if (mounted) _toggleTimer();
          }
        }
      } else {
        _timer?.cancel();
        setState(() => _isRunning = false);
        if (!_promptedEnd) {
          await _promptSymptoms('End');
          _promptedEnd = true;
        }
      }
    });
  }

  Future<bool> _promptSymptoms(String phase) async {
    if (!mounted) return false;
    final theme = Theme.of(context);

    return await showModalBottomSheet<bool>(
          context: context,
          isScrollControlled: true,
          backgroundColor: theme.colorScheme.surface,
          builder: (context) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('$phase symptom check', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 8),
                    Text(
                      'Please rate symptoms now so we can keep the dose safe and consistent.',
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () async {
                        Navigator.of(context).pop(true);
                        await Future<void>.delayed(const Duration(milliseconds: 50));
                        if (!mounted) return;
                        await context.push('/symptoms/check');
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: theme.colorScheme.primary,
                        foregroundColor: theme.colorScheme.onPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
                      ),
                      child: const Text('Rate symptoms'),
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('Not now'),
                    ),
                  ],
                ),
              ),
            );
          },
        ) ??
        false;
  }

  void _markCompleted() {
    final isAllDone = context.read<AppState>().markExerciseCompleted(widget.exerciseId);
    if (!mounted) return;
    if (isAllDone) {
      context.go(AppRoutes.dailyComplete);
    } else {
      context.pop();
    }
  }

  String _formatTime(int totalSeconds) {
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    if (_exercise == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    final theme = Theme.of(context);
    final isCompleted = context.watch<AppState>().isExerciseCompleted(widget.exerciseId);

    return Scaffold(
      appBar: AppBar(
        title: Text(_exercise!.title),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.paddingXl,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Heart Rate Guidance
              Container(
                padding: AppSpacing.paddingXl,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.favorite,
                      size: 48,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: AppSpacing.xl),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Target Heart Rate',
                            style: context.textStyles.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Keep HR below 120 bpm.\nStop if symptoms rise by >4 points.',
                            style: context.textStyles.bodyLarge?.copyWith(
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
              
              Text(
                'Instructions',
                style: context.textStyles.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              
              Container(
                padding: AppSpacing.paddingLg,
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.2)),
                ),
                child: Column(
                  children: _exercise!.instructions.map((inst) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '• ',
                          style: context.textStyles.titleLarge?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            inst,
                            style: context.textStyles.bodyLarge,
                          ),
                        ),
                      ],
                    ),
                  )).toList(),
                ),
              ),
              
              const SizedBox(height: AppSpacing.xxl),
              
              // Timer Display
              Center(
                child: Text(
                  _formatTime(_remainingSeconds),
                  style: context.textStyles.displayLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: _remainingSeconds == 0 ? Colors.green : theme.colorScheme.primary,
                  ),
                ),
              ),
              
              const SizedBox(height: AppSpacing.xxl),
              
              // Controls
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  SizedBox(
                    height: 64,
                    width: 140,
                    child: OutlinedButton(
                      onPressed: _remainingSeconds == 0 ? null : () => _toggleTimer(),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: theme.colorScheme.primary, width: 2),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.lg),
                        ),
                      ),
                      child: Text(
                        _isRunning ? 'Pause' : 'Start Timer',
                        style: context.textStyles.titleLarge?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 64,
                    width: 160,
                    child: ElevatedButton(
                      onPressed: isCompleted ? null : _markCompleted,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isCompleted ? Colors.green : theme.colorScheme.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.lg),
                        ),
                      ),
                      child: Text(
                        isCompleted ? 'Done' : 'Mark Complete',
                        style: context.textStyles.titleMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
            ],
          ),
        ),
      ),
    );
  }
}

// Aerobic setup wizard moved to lib/screens/aerobic_setup_screen.dart
