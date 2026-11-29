import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../app_state.dart';
import '../theme.dart';

class SymptomCheckScreen extends StatefulWidget {
  const SymptomCheckScreen({super.key, this.isModal = false, this.onSaved, this.title, this.question});

  final bool isModal;
  final void Function(SymptomLog log)? onSaved;
  final String? title;
  final String? question;

  @override
  State<SymptomCheckScreen> createState() => _SymptomCheckScreenState();
}

class _SymptomCheckScreenState extends State<SymptomCheckScreen> {
  int _score = 5;
  final Set<SymptomType> _selectedSymptoms = {};
  bool _showScaleHelp = true;

  @override
  void initState() {
    super.initState();
    final todayLog = context.read<AppState>().getSymptomForToday();
    if (todayLog != null) {
      _score = todayLog.score;
      _selectedSymptoms
        ..clear()
        ..addAll(todayLog.symptoms);
      _showScaleHelp = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title ?? 'Daily Check-in'),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: AppSpacing.paddingXl,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: AppSpacing.xxl),
                      Text(
                        widget.question ?? 'How are your symptoms today?',
                        style: context.textStyles.headlineLarge,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      _ScaleHelpPanel(
                        isExpanded: _showScaleHelp,
                        onToggle: () => setState(() => _showScaleHelp = !_showScaleHelp),
                      ),
                      const SizedBox(height: AppSpacing.xxl),
                      Container(
                        padding: AppSpacing.paddingXl,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: theme.colorScheme.primaryContainer,
                        ),
                        child: Text(
                          _score.toString(),
                          style: context.textStyles.displayLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      Text(
                        _getScoreDescription(_score),
                        style: context.textStyles.titleLarge?.copyWith(color: theme.colorScheme.secondary),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.xxl),
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 12.0,
                          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 18.0),
                          overlayShape: const RoundSliderOverlayShape(overlayRadius: 36.0),
                        ),
                        child: Slider(
                          value: _score.toDouble(),
                          min: 0,
                          max: 10,
                          divisions: 10,
                          activeColor: theme.colorScheme.primary,
                          inactiveColor: theme.colorScheme.surfaceContainerHighest,
                          onChanged: (value) => setState(() => _score = value.toInt()),
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('0 - None', style: context.textStyles.bodyLarge),
                          Text('10 - Worst', style: context.textStyles.bodyLarge),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      Text(
                        'Which symptoms are present? (tap all that apply)',
                        style: context.textStyles.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          for (final symptom in SymptomType.values)
                            FilterChip(
                              label: Text(symptom.label),
                              selected: _selectedSymptoms.contains(symptom),
                              onSelected: (selected) {
                                setState(() {
                                  if (selected) {
                                    _selectedSymptoms.add(symptom);
                                  } else {
                                    _selectedSymptoms.remove(symptom);
                                  }
                                });
                              },
                              showCheckmark: false,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(AppRadius.xl),
                                side: BorderSide(color: theme.colorScheme.outline.withValues(alpha: 0.2)),
                              ),
                              selectedColor: theme.colorScheme.primaryContainer,
                              labelStyle: context.textStyles.bodyMedium?.copyWith(
                                color: _selectedSymptoms.contains(symptom)
                                    ? theme.colorScheme.onPrimaryContainer
                                    : theme.colorScheme.onSurface,
                              ),
                            ),
                        ],
                      ),
                      const Spacer(),
                      SizedBox(
                        height: 64,
                        child: ElevatedButton(
                          onPressed: () async {
                            final log = await context.read<AppState>().logSymptom(score: _score, symptoms: _selectedSymptoms);
                            widget.onSaved?.call(log);
                            if (context.mounted) context.pop(log);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.colorScheme.primary,
                            foregroundColor: theme.colorScheme.onPrimary,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
                          ),
                          child: Text(
                            'Save Log',
                            style: context.textStyles.headlineSmall?.copyWith(color: theme.colorScheme.onPrimary),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  String _getScoreDescription(int score) {
    if (score == 0) return 'No symptoms at all';
    if (score <= 3) return 'Mild symptoms, barely noticeable';
    if (score <= 6) return 'Moderate symptoms, somewhat distracting';
    if (score <= 8) return 'Severe symptoms, hard to push through';
    return 'Very severe, need immediate rest';
  }
}

class _ScaleHelpPanel extends StatelessWidget {
  final bool isExpanded;
  final VoidCallback onToggle;

  const _ScaleHelpPanel({required this.isExpanded, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: AppSpacing.paddingLg,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'About the 0–10 symptom scale',
                    style: context.textStyles.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
                Icon(
                  isExpanded ? Icons.expand_less : Icons.info_outline,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
          AnimatedCrossFade(
            firstChild: const SizedBox.shrink(),
            secondChild: Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: Text(
                'This is a simple “how bad is it right now?” rating.\n\n'
                '0 = no symptoms.\n'
                '7 = you feel like crying and you have to stop or modify most activity.\n'
                '10 = immediate stop — the worst you can imagine.\n\n'
                'Try to be consistent day-to-day. If an activity makes symptoms jump a lot, slow down or stop and rest.',
                style: context.textStyles.bodyMedium?.copyWith(height: 1.5),
              ),
            ),
            crossFadeState: isExpanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 250),
          ),
        ],
      ),
    );
  }
}
