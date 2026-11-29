import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:savage_rehab_for_concussion/app_state.dart';
import 'package:savage_rehab_for_concussion/theme.dart';

class AerobicSetupScreen extends StatefulWidget {
  const AerobicSetupScreen({super.key});

  @override
  State<AerobicSetupScreen> createState() => _AerobicSetupScreenState();
}

class _AerobicSetupScreenState extends State<AerobicSetupScreen> {
  final _controller = PageController();
  int _page = 0;

  final Set<String> _equipment = {};
  final Set<String> _cardioTypes = {'walk'};
  String _mode = 'hr';

  void _next() => _controller.nextPage(duration: const Duration(milliseconds: 240), curve: Curves.easeOutCubic);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    final appState = context.read<AppState>();
    await appState.completeOnboarding(
      appState.userProfile.copyWith(
        aerobicSetupComplete: true,
        aerobicSetupVersion: kAerobicSetupVersion,
        aerobicEquipment: _equipment,
        aerobicPreferredActivities: _cardioTypes,
        aerobicProgressMode: _mode,
      ),
    );
    if (!mounted) return;
    context.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Aerobic setup'),
        leading: IconButton(
          tooltip: 'Close',
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.pop(false),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await context.read<AppState>().resetAerobicSetupForTesting();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Aerobic intro reset.')));
                context.pop(false);
              }
            },
            child: const Text('Reset'),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  Expanded(child: Text('Step ${_page + 1} of 8', style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant))),
                  if (_page >= 3)
                    Text('Quick setup', style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.primary, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: PageView(
                controller: _controller,
                physics: const BouncingScrollPhysics(),
                onPageChanged: (p) => setState(() => _page = p),
                children: [
                  const _InfoStep(
                    title: 'What is aerobic exercise?',
                    body:
                        'Aerobic exercise is an activity that increases your heart rate, breathing, and blood pressure. It’s a great way to simulate stress, and can improve how your body reacts to physical and mental stress — with or without a concussion!',
                    icon: Icons.favorite_rounded,
                  ),
                  const _InfoStep(
                    title: 'Why does aerobic exercise matter?',
                    body:
                        'After a concussion, your brain has temporary changes in how it regulates your blood flow, breathing, and how it manages stress. Exercise increases heart rate and blood flow, which can temporarily trigger symptoms if your system isn’t ready yet.\n\nThat’s why graded aerobic exercise is so important: it helps normalize blood flow, improves stress management, and overall brain regulation.',
                    icon: Icons.auto_graph_rounded,
                  ),
                  const _InfoStep(
                    title: 'Be honest',
                    body:
                        'This tool will help us gradually increase your capacity to return to exercise and remind your brain how to manage stress. But it’s only as useful as you are honest.\n\nIf we need to scale down for a couple of days, you did NOT fail. You’re meeting your body where its current capacity is at — and gradually we’ll increase over time.',
                    icon: Icons.verified_rounded,
                  ),
                  _MultiSelectStep(
                    title: 'What equipment do you have access to?',
                    subtitle: 'Please click all that apply.',
                    options: const [
                      (AerobicEquipmentKeys.hrMonitor, 'Heart Rate monitor (pulse oximetry, chest strap, Apple Watch, Garmin, Oura Ring, etc.)'),
                      (AerobicEquipmentKeys.treadmill, 'Treadmill'),
                      (AerobicEquipmentKeys.stationaryBike, 'Stationary bike'),
                      (AerobicEquipmentKeys.outsideBike, 'Outside bike'),
                    ],
                    selected: _equipment,
                  ),
                  _MultiSelectStep(
                    title: 'What kind of cardio do you do?',
                    subtitle: 'Please click all that apply.',
                    options: const [
                      ('walk', 'Walk'),
                      ('bike', 'Bike'),
                      ('run', 'Run'),
                    ],
                    selected: _cardioTypes,
                  ),
                  _SingleSelectStep(
                    title: 'Would you like to progress based on your heart rate (recommended) or time?',
                    options: const [('hr', 'Heart rate (recommended)'), ('time', 'Time')],
                    value: _mode,
                    onChanged: (v) => setState(() => _mode = v),
                  ),
                  const _BulletStep(
                    title: 'How this will work',
                    bullets: [
                      'I will ask how you feel before, during, and after the exercise.',
                      'If your symptoms increase by too much, we will scale down.',
                      'If you’re able to complete the exercise and feel well, we’ll make it a little tougher the next day.',
                      'Over time, as your capacity increases, you can keep doing more!',
                    ],
                    icon: Icons.checklist_rounded,
                  ),
                  const _BulletStep(
                    title: 'Ready to start?',
                    bullets: [
                      'This is a wellness tool and is not medical advice.',
                      'Stop if you feel unsafe and seek guidance if needed.',
                    ],
                    icon: Icons.flag_rounded,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _page == 0
                          ? null
                          : () => _controller.previousPage(duration: const Duration(milliseconds: 240), curve: Curves.easeOutCubic),
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: const Text('Back'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        if (_page < 7) {
                          _next();
                          return;
                        }
                        _finish();
                      },
                      style: FilledButton.styleFrom(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: Text(_page < 7 ? 'Next' : 'Finish'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoStep extends StatelessWidget {
  const _InfoStep({required this.title, required this.body, required this.icon});
  final String title;
  final String body;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: theme.colorScheme.primaryContainer, shape: BoxShape.circle),
            child: Icon(icon, color: theme.colorScheme.onPrimaryContainer),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(title, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900))),
        ]),
        const SizedBox(height: 14),
        Text(body, style: theme.textTheme.bodyMedium?.copyWith(height: 1.55)),
      ]),
    );
  }
}

class _BulletStep extends StatelessWidget {
  const _BulletStep({required this.title, required this.bullets, required this.icon});
  final String title;
  final List<String> bullets;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: theme.colorScheme.primaryContainer, shape: BoxShape.circle),
            child: Icon(icon, color: theme.colorScheme.onPrimaryContainer),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(title, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900))),
        ]),
        const SizedBox(height: 14),
        for (final b in bullets)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('• ', style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.primary)),
              Expanded(child: Text(b, style: theme.textTheme.bodyMedium?.copyWith(height: 1.5))),
            ]),
          ),
      ]),
    );
  }
}

class _SingleSelectStep extends StatelessWidget {
  const _SingleSelectStep({required this.title, required this.options, required this.value, required this.onChanged});
  final String title;
  final List<(String, String)> options;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
        const SizedBox(height: 10),
        for (final (k, label) in options)
          RadioListTile<String>(
            value: k,
            groupValue: value,
            onChanged: (v) => v == null ? null : onChanged(v),
            title: Text(label, style: theme.textTheme.bodyMedium),
            dense: true,
          ),
      ]),
    );
  }
}

class _MultiSelectStep extends StatelessWidget {
  const _MultiSelectStep({required this.title, required this.subtitle, required this.options, required this.selected});
  final String title;
  final String subtitle;
  final List<(String, String)> options;
  final Set<String> selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return StatefulBuilder(
      builder: (context, setState) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            const SizedBox(height: 10),
            for (final (k, label) in options)
              CheckboxListTile(
                value: selected.contains(k),
                onChanged: (v) => setState(() {
                  if (v == true) {
                    selected.add(k);
                  } else {
                    if (selected.length > 1) selected.remove(k);
                  }
                }),
                title: Text(label, style: theme.textTheme.bodyMedium),
                dense: true,
              ),
          ]),
        );
      },
    );
  }
}
