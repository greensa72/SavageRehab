import 'package:flutter/material.dart';

import 'package:savage_rehab_for_concussion/theme.dart';

class LevelBadge extends StatelessWidget {
  const LevelBadge({super.key, required this.level, this.emphasized = false});

  final int level;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bg = emphasized ? theme.colorScheme.primary : theme.colorScheme.surfaceContainerHighest;
    final fg = emphasized ? theme.colorScheme.onPrimary : theme.colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: theme.colorScheme.outline.withValues(alpha: emphasized ? 0.0 : 0.12)),
      ),
      child: Text(
        'Level $level',
        style: theme.textTheme.labelSmall?.copyWith(color: fg, fontWeight: FontWeight.w800, letterSpacing: 0.2),
      ),
    );
  }
}

int parseExerciseLevel(String exerciseId) {
  final match = RegExp(r'_(\d+)$').firstMatch(exerciseId);
  final raw = match?.group(1);
  return int.tryParse(raw ?? '') ?? 1;
}

