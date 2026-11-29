import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:savage_rehab_for_concussion/app_state.dart';
import 'package:savage_rehab_for_concussion/theme.dart';

class SetupWizardScreen extends StatefulWidget {
  const SetupWizardScreen({super.key});

  @override
  State<SetupWizardScreen> createState() => _SetupWizardScreenState();
}

class _SetupWizardScreenState extends State<SetupWizardScreen> {
  final PageController _controller = PageController();
  int _page = 0;

  int _aerobicMinutes = 10;
  int _balanceSeconds = 30;
  bool _audioCues = true;

  final PageController _learnController = PageController();
  int _learnPage = 0;

  @override
  void initState() {
    super.initState();
    final profile = context.read<AppState>().userProfile;
    _aerobicMinutes = profile.aerobicMinutes;
    _balanceSeconds = profile.balanceHoldSeconds;
    _audioCues = profile.audioCuesEnabled;
  }

  @override
  void dispose() {
    _controller.dispose();
    _learnController.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    final now = DateTime.now();
    final appState = context.read<AppState>();
    final base = appState.userProfile;
    final profile = base.copyWith(
      aerobicMinutes: _aerobicMinutes,
      balanceHoldSeconds: _balanceSeconds,
      audioCuesEnabled: _audioCues,
      updatedAt: now,
    );

    await appState.completeOnboarding(profile);
  }

  void _next() {
    if (_page >= 3) return;
    _controller.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOutCubic);
  }

  void _back() {
    if (_page <= 0) return;
    _controller.previousPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: AppSpacing.paddingXl,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Start here',
                style: context.textStyles.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'A quick overview, then we\'ll choose gentle starting doses.',
                style: context.textStyles.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.xl),

              _WizardDots(page: _page),
              const SizedBox(height: AppSpacing.xl),

              Expanded(
                child: PageView(
                  controller: _controller,
                  onPageChanged: (p) => setState(() => _page = p),
                  children: [
                    _WizardCard(
                      title: 'What you\'re doing (and why)',
                      subtitle: 'A simple rehab plan that builds tolerance without big spikes.',
                      icon: Icons.school,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: PageView(
                              controller: _learnController,
                              onPageChanged: (p) => setState(() => _learnPage = p),
                              children: const [
                                _LearnSlide(
                                  icon: Icons.psychology,
                                  title: 'What is a concussion?',
                                  body:
                                      'A concussion is a functional brain injury. The brain is temporarily less efficient at processing information—so things like light, motion, screens, and exertion can trigger symptoms.',
                                ),
                                _LearnSlide(
                                  icon: Icons.trending_up,
                                  title: 'Why active rehab matters',
                                  body:
                                      'Avoiding everything can keep tolerance low. The goal is steady, symptom-limited activity that gently trains your system to handle normal life again.',
                                ),
                                _LearnSlide(
                                  icon: Icons.directions_walk,
                                  title: 'Why you\'ll be asked to walk',
                                  body:
                                      'Light aerobic exercise can help regulate symptoms and improve overall tolerance. We keep it gentle and track your response.',
                                ),
                                _LearnSlide(
                                  icon: Icons.visibility,
                                  title: 'Why vestibular + vision work',
                                  body:
                                      'Many symptoms come from the eye/brain/inner-ear system. Short doses of gaze and visual exercises can reduce dizziness, blur, and motion sensitivity over time.',
                                ),
                                _LearnSlide(
                                  icon: Icons.rule,
                                  title: 'How to rate symptoms',
                                  body:
                                      'You\'ll rate symptoms from 0–10.\n0 = no symptoms.\n7 = you feel like crying and must stop/modify most activity.\n10 = immediate stop — worst you can imagine.',
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          _LearnDots(page: _learnPage, count: 5),
                        ],
                      ),
                    ),
                    _WizardCard(
                      title: 'Aerobic starting dose',
                      subtitle: 'Pick a gentle starting time for walking.',
                      icon: Icons.directions_walk,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            '${_aerobicMinutes} minutes',
                            style: context.textStyles.displaySmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.primary,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Slider(
                            value: _aerobicMinutes.toDouble(),
                            min: 5,
                            max: 20,
                            divisions: 15,
                            onChanged: (v) => setState(() => _aerobicMinutes = v.round()),
                          ),
                          Text(
                            'Tip: start easy. Stop if symptoms rise by >4 points.',
                            style: context.textStyles.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              height: 1.4,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                    _WizardCard(
                      title: 'Balance hold time',
                      subtitle: 'How long should each balance hold be?',
                      icon: Icons.accessibility_new,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            '${_balanceSeconds} seconds',
                            style: context.textStyles.displaySmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.primary,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Slider(
                            value: _balanceSeconds.toDouble(),
                            min: 15,
                            max: 45,
                            divisions: 6,
                            onChanged: (v) => setState(() => _balanceSeconds = v.round()),
                          ),
                          Text(
                            'Safety first: stand near a wall or corner.',
                            style: context.textStyles.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              height: 1.4,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                    _WizardCard(
                      title: 'Audio cues',
                      subtitle: 'Do you want gentle sounds for timers?',
                      icon: Icons.volume_up,
                      child: Column(
                        children: [
                          SwitchListTile.adaptive(
                            value: _audioCues,
                            onChanged: (v) => setState(() => _audioCues = v),
                            title: Text('Enable audio cues', style: context.textStyles.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                            subtitle: Text('Timer beeps + metronome for VOR X1', style: context.textStyles.bodyMedium),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            'You can always change this later.',
                            style: context.textStyles.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _page == 0 ? null : _back,
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: theme.colorScheme.primary, width: 2),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
                        padding: const EdgeInsets.symmetric(vertical: 18),
                      ),
                      child: Text('Back', style: context.textStyles.titleMedium?.copyWith(color: theme.colorScheme.primary)),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _page == 3 ? _finish : _next,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.colorScheme.primary,
                        foregroundColor: theme.colorScheme.onPrimary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
                        padding: const EdgeInsets.symmetric(vertical: 18),
                      ),
                      child: Text(
                        _page == 3 ? 'Start' : 'Next',
                        style: context.textStyles.titleMedium?.copyWith(
                          color: theme.colorScheme.onPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ),
        ),
      ),
    );
  }
}

class _WizardDots extends StatelessWidget {
  final int page;

  const _WizardDots({required this.page});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (int i = 0; i < 4; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.symmetric(horizontal: 6),
            height: 10,
            width: i == page ? 28 : 10,
            decoration: BoxDecoration(
              color: i == page ? theme.colorScheme.primary : theme.colorScheme.outline.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
      ],
    );
  }
}

class _LearnSlide extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;

  const _LearnSlide({required this.icon, required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Container(
        padding: AppSpacing.paddingXl,
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(AppRadius.xl),
          border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.12)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: AppSpacing.paddingLg,
                  decoration: BoxDecoration(color: theme.colorScheme.primaryContainer, shape: BoxShape.circle),
                  child: Icon(icon, color: theme.colorScheme.primary, size: 28),
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: Text(title, style: context.textStyles.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(body, style: context.textStyles.bodyLarge?.copyWith(height: 1.5)),
          ],
        ),
      ),
    );
  }
}

class _LearnDots extends StatelessWidget {
  final int page;
  final int count;

  const _LearnDots({required this.page, required this.count});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (int i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.symmetric(horizontal: 5),
            height: 8,
            width: i == page ? 22 : 8,
            decoration: BoxDecoration(
              color: i == page ? theme.colorScheme.primary : theme.colorScheme.outline.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
      ],
    );
  }
}

class _WizardCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Widget child;

  const _WizardCard({required this.title, required this.subtitle, required this.icon, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: AppSpacing.paddingXl,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: AppSpacing.paddingLg,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: theme.colorScheme.primary, size: 30),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: context.textStyles.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: AppSpacing.xs),
                    Text(subtitle, style: context.textStyles.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant, height: 1.4)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Expanded(child: child),
        ],
      ),
    );
  }
}
