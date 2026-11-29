import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../app_state.dart';
import '../nav.dart';
import '../theme.dart';

class EducationScreen extends StatefulWidget {
  const EducationScreen({super.key});

  @override
  State<EducationScreen> createState() => _EducationScreenState();
}

class _EducationScreenState extends State<EducationScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Education')),
      body: Consumer<AppState>(
        builder: (context, appState, child) {
          final topics = appState.articles;
          if (topics.isEmpty) return const Center(child: CircularProgressIndicator());
          final theme = Theme.of(context);
          final daily = appState.getDailyEducationPicks(maxCount: 3);

          return SafeArea(
            child: ListView(
              padding: AppSpacing.paddingXl,
              children: [
                Text(
                  'Today’s picks',
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 8),
                Text(
                  'Each day, we’ll nudge 1–3 short topics. You can also browse the full library any time.',
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 14),
                for (final t in daily) ...[
                  _TopicListTile(topic: t, onOpen: () => context.push(AppRoutes.educationTopic, extra: t.id)),
                  const SizedBox(height: 10),
                ],
                const SizedBox(height: 18),
                Text(
                  'All topics',
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 10),
                for (final t in topics) ...[
                  _TopicListTile(topic: t, onOpen: () => context.push(AppRoutes.educationTopic, extra: t.id)),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TopicListTile extends StatelessWidget {
  const _TopicListTile({required this.topic, required this.onOpen});
  final Article topic;
  final VoidCallback onOpen;

  IconData _iconFor(String id) {
    switch (id) {
      case 'art_1':
        return Icons.psychology;
      case 'art_2':
        return Icons.trending_up;
      case 'art_3':
        return Icons.bedtime;
      case 'art_4':
        return Icons.phone_android;
      default:
        return Icons.menu_book;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        side: BorderSide(color: theme.colorScheme.outline.withValues(alpha: 0.12)),
      ),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: theme.colorScheme.primaryContainer, shape: BoxShape.circle),
                child: Icon(_iconFor(topic.id), color: theme.colorScheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(topic.title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(topic.content, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant, height: 1.4)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: theme.colorScheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}


