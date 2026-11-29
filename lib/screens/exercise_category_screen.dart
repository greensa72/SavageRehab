import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:savage_rehab_for_concussion/nav.dart';
import 'package:savage_rehab_for_concussion/app_state.dart';
import 'package:savage_rehab_for_concussion/theme.dart';
import 'package:savage_rehab_for_concussion/widgets/level_badge.dart';

class ExerciseCategoryScreen extends StatefulWidget {
  const ExerciseCategoryScreen({super.key, required this.category});
  final String category;

  @override
  State<ExerciseCategoryScreen> createState() => _ExerciseCategoryScreenState();
}

class _ExerciseCategoryScreenState extends State<ExerciseCategoryScreen> {
  bool _setupChecked = false;
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  final Set<String> _expandedGroups = <String>{};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // Vestibular + visual show an in-screen animated demo before “Start”.
  // No extra popups.
  void _startProgression(_Progression prog) {
    // Always drive the exercise header from the same `prog.level` shown in the list,
    // to prevent mismatches like “Level 7” → “Level 161”.
    context.push(AppRoutes.exercise, extra: ExerciseNavArgs(exerciseId: prog.exerciseId, level: prog.level));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_setupChecked) return;
    _setupChecked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _ensureAerobicSetup());
  }

  Future<void> _ensureAerobicSetup() async {
    if (widget.category != 'aerobic') return;
    final appState = context.read<AppState>();
    if (appState.isAerobicSetupComplete) return;
    final completed = await context.push<bool>(AppRoutes.aerobicSetup);
    if (completed != true) {
      if (!mounted) return;
      context.go(AppRoutes.exercises);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appState = context.watch<AppState>();
    final data = _ExerciseProgressions.forCategory(widget.category, appState);
    final recommendedLevel = data.recommendedLevel(appState);

    final isTypeBank = widget.category == 'visual' || widget.category == 'vestibular';

    return Scaffold(
      appBar: AppBar(
        title: Text(data.title),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            final router = GoRouter.of(context);
            if (router.canPop()) {
              context.pop();
            } else {
              context.go(AppRoutes.exercises);
            }
          },
        ),
      ),
      body: isTypeBank
          ? _ExerciseTypeBank(
              category: widget.category,
              subtitle: data.subtitle,
              progressions: data.progressions,
              controller: _searchController,
              query: _query,
              onQueryChanged: (v) => setState(() => _query = v),
              onStart: _startProgression,
            )
          : ListView(
              padding: AppSpacing.paddingXl,
              children: [
                Text(data.subtitle, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 16),
                ...() {
                  final grouped = _groupProgressions(data.progressions);
                  if (grouped.isEmpty) {
                    return <Widget>[Text('No exercises.', style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant))];
                  }
                  final firstKey = grouped.keys.first;
                  return <Widget>[
                    for (final group in grouped.entries)
                      _ExerciseAccordionSection(
                        title: group.key,
                        icon: _groupIconForTitle(group.key),
                        initiallyExpanded: _expandedGroups.contains(group.key) || group.key == firstKey,
                        onExpansionChanged: (expanded) {
                          setState(() {
                            if (expanded) {
                              _expandedGroups.add(group.key);
                            } else {
                              _expandedGroups.remove(group.key);
                            }
                          });
                        },
                        children: [
                          for (final prog in group.value) ...[
                            _ProgressionTile(prog: prog, isRecommended: prog.level == recommendedLevel, onTap: () => _startProgression(prog)),
                            const SizedBox(height: 10),
                          ],
                        ],
                      ),
                  ];
                }(),
              ],
            ),
    );
  }

  static Map<String, List<_Progression>> _groupProgressions(List<_Progression> progressions) {
    final out = <String, List<_Progression>>{};
    for (final p in progressions) {
      (out[p.group] ??= <_Progression>[]).add(p);
    }
    return out;
  }

  static IconData _groupIconForTitle(String title) {
    final t = title.toLowerCase();
    if (t.contains('eyes open')) return Icons.remove_red_eye_rounded;
    if (t.contains('eyes closed')) return Icons.visibility_off_rounded;
    if (t.contains('walking')) return Icons.directions_walk_rounded;
    if (t.contains('with turns') || t.contains('turn')) return Icons.sync_rounded;
    return Icons.layers_rounded;
  }
}

class _ExerciseTypeBank extends StatelessWidget {
  const _ExerciseTypeBank({
    required this.category,
    required this.subtitle,
    required this.progressions,
    required this.controller,
    required this.query,
    required this.onQueryChanged,
    required this.onStart,
  });

  final String category;
  final String subtitle;
  final List<_Progression> progressions;
  final TextEditingController controller;
  final String query;
  final ValueChanged<String> onQueryChanged;
  final void Function(_Progression prog) onStart;

  static const _vestibularKindMeta = <String, ({String label, IconData icon, List<String> aliases})>{
    'vorx1': (label: 'VOR x1', icon: Icons.sync_alt_rounded, aliases: ['vor', 'vor x1', 'vorx1', 'head turns']),
    'gaze_stabilization': (label: 'Gaze Stabilization', icon: Icons.center_focus_strong_rounded, aliases: ['gaze stabilization', 'gaze', 'stabilization', 'hand moves phone', 'moving a']),
    'vorx2': (label: 'VOR x2', icon: Icons.swap_horiz_rounded, aliases: ['vor', 'vor x2', 'vorx2']),
    'active_eye_head': (label: 'Active Eye–Head', icon: Icons.visibility_rounded, aliases: ['eye head', 'eye-head', 'active eye head']),
  };

  static const _visualKindMeta = <String, ({String label, IconData icon, List<String> aliases})>{
    'convergence': (label: 'Convergence / Vergence', icon: Icons.visibility_rounded, aliases: ['vergence', 'convergence', 'near focus']),
    'saccades': (label: 'Saccades', icon: Icons.compare_arrows_rounded, aliases: ['saccade', 'saccades', 'eye jumps']),
    'four_card_vor': (label: '4 Card VOR', icon: Icons.dashboard_customize_rounded, aliases: ['four card', '4-card', 'vor', 'attention']),
    'tracking': (label: 'Smooth Pursuit / Tracking', icon: Icons.motion_photos_on_rounded, aliases: ['smooth pursuit', 'tracking', 'pursuit', 'moving object']),
    // Intentionally exclude gaze_stabilization from Visual browsing; it appears only under Vestibular.
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final meta = category == 'vestibular' ? _vestibularKindMeta : _visualKindMeta;
    final q = query.trim().toLowerCase();

    final entries = <_ExerciseBankEntry>[];
    void addProgressions(Iterable<_Progression> items, {required int baseIndex}) {
      var i = 0;
      for (final p in items) {
        final kindKey = _extractKindKey(category: category, exerciseId: p.exerciseId);
        if (kindKey == null) continue;
        final kind = meta[kindKey];
        if (kind == null) continue;
        entries.add(
          _ExerciseBankEntry(
            kindKey: kindKey,
            kindLabel: kind.label,
            kindIcon: kind.icon,
            isBusy: p.exerciseId.contains('_busy'),
            title: _displayTitle(kindLabel: kind.label, rawTitle: p.title),
            detail: p.detail,
            searchTokens: <String>{
              p.exerciseId,
              p.title,
              p.detail,
              kind.label,
              ...kind.aliases,
            }.map((s) => s.toLowerCase()).toList(growable: false),
            progression: p,
            sourceIndex: baseIndex + i,
          ),
        );
        i++;
      }
    }

    // Primary list for this category.
    addProgressions(progressions, baseIndex: 0);

    // Add Gaze Stabilization exercises ONLY under Vestibular.
    if (category == 'vestibular') {
      final gaze = _VisualProgressionFactory.build().where((p) => p.exerciseId.startsWith('ex_vis_gaze_stabilization_'));
      addProgressions(gaze, baseIndex: 10000);
    }

    bool matches(_ExerciseBankEntry e) => q.isEmpty || e.searchTokens.any((t) => t.contains(q));
    final filtered = entries.where(matches).toList(growable: false);

    final sections = <_ExerciseBankSection>[];

    List<_ExerciseBankEntry> sortedItems(Iterable<_ExerciseBankEntry> it) {
      final out = it.toList(growable: false);
      out.sort((a, b) {
        final ka = _difficultySortKey(a.progression.exerciseId);
        final kb = _difficultySortKey(b.progression.exerciseId);
        for (var i = 0; i < ka.length && i < kb.length; i++) {
          final d = ka[i].compareTo(kb[i]);
          if (d != 0) return d;
        }
        // Prefer factory ordering as the final tie-breaker to avoid accidental clinical reshuffles.
        return a.sourceIndex.compareTo(b.sourceIndex);
      });
      return out;
    }

    if (category == 'vestibular') {
      // Required browsing order:
      // VOR x1 → Gaze Stabilization → VOR x2 → Active Eye–Head.
      final vorx1 = sortedItems(filtered.where((e) => e.kindKey == 'vorx1'));
      final gazeStab = sortedItems(filtered.where((e) => e.kindKey == 'gaze_stabilization'));
      final vorx2 = sortedItems(filtered.where((e) => e.kindKey == 'vorx2'));
      final eyeHead = sortedItems(filtered.where((e) => e.kindKey == 'active_eye_head'));

      if (vorx1.isNotEmpty) sections.add(_ExerciseBankSection(kindKey: 'vorx1', title: _vestibularKindMeta['vorx1']!.label, icon: _vestibularKindMeta['vorx1']!.icon, items: vorx1));
      if (gazeStab.isNotEmpty) sections.add(_ExerciseBankSection(kindKey: 'gaze_stabilization', title: _vestibularKindMeta['gaze_stabilization']!.label, icon: _vestibularKindMeta['gaze_stabilization']!.icon, items: gazeStab));
      if (vorx2.isNotEmpty) sections.add(_ExerciseBankSection(kindKey: 'vorx2', title: _vestibularKindMeta['vorx2']!.label, icon: _vestibularKindMeta['vorx2']!.icon, items: vorx2));
      if (eyeHead.isNotEmpty) sections.add(_ExerciseBankSection(kindKey: 'active_eye_head', title: _vestibularKindMeta['active_eye_head']!.label, icon: _vestibularKindMeta['active_eye_head']!.icon, items: eyeHead));
    } else {
      for (final kindKey in meta.keys) {
        final kind = meta[kindKey]!;
        final items = sortedItems(filtered.where((e) => e.kindKey == kindKey));
        if (items.isEmpty) continue;
        sections.add(_ExerciseBankSection(kindKey: kindKey, title: kind.label, icon: kind.icon, items: items));
      }
    }

    return ListView(
      padding: AppSpacing.paddingXl,
      children: [
        Text(subtitle, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 16),
        TextField(
          controller: controller,
          onChanged: onQueryChanged,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Search exercises (e.g., VOR, saccade, eye head)…',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: q.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear',
                    onPressed: () {
                      controller.clear();
                      onQueryChanged('');
                      FocusScope.of(context).unfocus();
                    },
                    icon: const Icon(Icons.close_rounded),
                  ),
          ),
        ),
        const SizedBox(height: 16),
        if (sections.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text('No matches.', style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ),
        for (final s in sections)
          _ExerciseAccordionSection(
            title: s.title,
            icon: s.icon,
            initiallyExpanded: q.isNotEmpty,
            children: [
              for (final item in s.items) ...[
                _ExerciseBankTile(entry: item, onTap: () => onStart(item.progression)),
                const SizedBox(height: 10),
              ],
            ],
          ),
      ],
    );
  }

  static String? _extractKindKey({required String category, required String exerciseId}) {
    if (category == 'vestibular' && exerciseId.startsWith('ex_vis_gaze_stabilization_')) return 'gaze_stabilization';
    final prefix = category == 'vestibular' ? 'ex_vest_' : 'ex_vis_';
    if (!exerciseId.startsWith(prefix)) return null;
    final remainder = exerciseId.substring(prefix.length);
    final idx = remainder.indexOf('_');
    if (idx <= 0) return null;
    return remainder.substring(0, idx);
  }

  static String _displayTitle({required String kindLabel, required String rawTitle}) {
    var t = rawTitle;
    if (t.toLowerCase().startsWith(kindLabel.toLowerCase())) {
      t = t.substring(kindLabel.length).trim();
    }
    // Many variants start with an em dash to read nicely under the type header.
    t = t.replaceFirst(RegExp(r'^—\s*'), '');
    t = t.replaceAll('— busy background', '').trim();
    if (rawTitle.contains('busy background')) t = '$t (busy background)';
    return t;
  }

  /// Returns a stable, clinically-oriented ordering key derived from exerciseId.
  ///
  /// Priority (low → high): posture → near/far → speed → visual complexity → direction.
  ///
  /// Rationale: within the same difficulty tier, we want to alternate
  /// horizontal → vertical → diagonal, rather than completing all horizontal
  /// variants before moving to vertical.
  static List<int> _difficultySortKey(String exerciseId) {
    final id = exerciseId.toLowerCase();

    final distance = id.contains('_far_') ? 1 : 0; // default near/unspecified first

    final direction = id.contains('_vertical')
        ? 1
        : (id.contains('_diagonal') ? 2 : 0); // horizontal/default first

    // Speed is inconsistently encoded; keep placeholder for future variants.
    final speed = id.contains('_fast')
        ? 2
        : (id.contains('_medium') || id.contains('_med') ? 1 : (id.contains('_slow') ? 0 : 0));

    final busy = id.contains('_busy') ? 1 : 0;
    final busyKind = id.contains('lines')
        ? 0
        : (id.contains('zig') ? 1 : (id.contains('dots') ? 2 : (id.contains('shapes') ? 3 : 9)));

    // IMPORTANT: `semi_tandem` contains the substring `tandem`, so we must detect
    // semi-tandem *before* tandem. Otherwise semi-tandem variants get mis-bucketed
    // as tandem, which intersperses posture groups.
    final posture = id.contains('walking')
        ? 5
        : (id.contains('single_leg') || id.contains('_sl_')
            ? 4
            : (id.contains('semi_tandem') || id.contains('_st_')
                ? 2
                : (id.contains('tandem') || id.contains('_tan')
                    ? 3
                    : (id.contains('feet_together') || id.contains('_ft_') || id.contains('standing')
                        ? 1
                        : 0))));

    // IMPORTANT:
    // - posture is first so we *group balance challenges together* (feet together, semi-tandem, etc.)
    // - direction is last so within the same (posture/distance/speed/busy) tier,
    //   we get horizontal → vertical → diagonal.
    return <int>[posture, distance, speed, busy, busyKind, direction];
  }
}

class _ExerciseAccordionSection extends StatelessWidget {
  const _ExerciseAccordionSection({required this.title, required this.icon, required this.children, required this.initiallyExpanded, this.onExpansionChanged});
  final String title;
  final IconData icon;
  final List<Widget> children;
  final bool initiallyExpanded;
  final ValueChanged<bool>? onExpansionChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: ExpansionTile(
            onExpansionChanged: onExpansionChanged,
            initiallyExpanded: initiallyExpanded,
            tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            collapsedBackgroundColor: theme.colorScheme.surfaceContainerHighest,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
            iconColor: theme.colorScheme.onSurfaceVariant,
            collapsedIconColor: theme.colorScheme.onSurfaceVariant,
            title: Row(
              children: [
                Icon(icon, size: 18, color: theme.colorScheme.onSurfaceVariant),
                const SizedBox(width: 10),
                Expanded(child: Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w900, color: theme.colorScheme.onSurfaceVariant))),
              ],
            ),
            children: children,
          ),
        ),
      ),
    );
  }
}

class _ExerciseBankTile extends StatelessWidget {
  const _ExerciseBankTile({required this.entry, required this.onTap});
  final _ExerciseBankEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      splashColor: Colors.transparent,
      highlightColor: theme.colorScheme.primary.withValues(alpha: 0.06),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(entry.title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(entry.detail, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.play_circle_fill_rounded, color: theme.colorScheme.primary),
          ],
        ),
      ),
    );
  }
}

class _ExerciseBankSection {
  const _ExerciseBankSection({required this.kindKey, required this.title, required this.icon, required this.items});
  final String kindKey;
  final String title;
  final IconData icon;
  final List<_ExerciseBankEntry> items;
}

class _ExerciseBankEntry {
  const _ExerciseBankEntry({
    required this.kindKey,
    required this.kindLabel,
    required this.kindIcon,
    required this.isBusy,
    required this.title,
    required this.detail,
    required this.searchTokens,
    required this.progression,
    required this.sourceIndex,
  });

  final String kindKey;
  final String kindLabel;
  final IconData kindIcon;
  final bool isBusy;
  final String title;
  final String detail;
  final List<String> searchTokens;
  final _Progression progression;
  final int sourceIndex;
}

class _ProgressionTile extends StatelessWidget {
  const _ProgressionTile({required this.prog, required this.onTap, required this.isRecommended});
  final _Progression prog;
  final VoidCallback? onTap;
  final bool isRecommended;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return InkWell(
      onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        splashColor: Colors.transparent,
        highlightColor: theme.colorScheme.primary.withValues(alpha: 0.06),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.15)),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: theme.colorScheme.primaryContainer, borderRadius: BorderRadius.circular(14)),
                child: Icon(prog.icon, color: theme.colorScheme.onPrimaryContainer),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(prog.title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
                        const SizedBox(width: 8),
                        LevelBadge(level: prog.level, emphasized: isRecommended),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(prog.detail, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                    if (isRecommended) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Recommended today',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(Icons.play_circle_fill_rounded, color: theme.colorScheme.primary),
            ],
          ),
        ),
    );
  }
}

class _ExerciseProgressions {
  const _ExerciseProgressions({required this.title, required this.subtitle, required this.progressions, required this.trackKey});
  final String title;
  final String subtitle;
  final List<_Progression> progressions;
  final String trackKey;

  int recommendedLevel(AppState appState) => appState.getRecommendedLevel(trackKey);

  static _ExerciseProgressions forCategory(String category, AppState appState) {
    switch (category) {
      case 'aerobic':
        return _ExerciseProgressions(
          title: 'Aerobic Progressions',
          subtitle: 'A gentle dose that builds tolerance. Stop if symptoms rise by >4 points.',
          trackKey: AppProgressionTracks.aerobic,
          progressions: _AerobicProgressionFactory.build(appState),
        );
      case 'visual':
        return _ExerciseProgressions(
          title: 'Visual Progressions',
          subtitle: 'Build visual tolerance step-by-step.',
          trackKey: AppProgressionTracks.visual,
          progressions: _VisualProgressionFactory.build(),
        );
      case 'vestibular':
        return _ExerciseProgressions(
          title: 'Vestibular Progressions',
          subtitle: 'Vestibular work retrains gaze stability and reduces dizziness over time.',
          trackKey: AppProgressionTracks.vestibular,
          progressions: _VestibularProgressionFactory.build(),
        );
      case 'balance':
      default:
        return _ExerciseProgressions(
          title: 'Balance Progressions',
          subtitle: 'Start simple, then add challenge. Always set up near a corner + chair.',
          trackKey: AppProgressionTracks.balance,
          progressions: _BalanceProgressionFactory.build(),
        );
    }
  }
}

class _BalanceProgressionFactory {
  static List<_Progression> build() {
    // Ordered exactly as requested.
    const baseStances = [
      ('ft', 'Feet together', Icons.accessibility_new_rounded),
      ('st', 'Semi-tandem', Icons.directions_walk_rounded),
      ('tan', 'Tandem', Icons.directions_walk_rounded),
      ('sl', 'Single leg', Icons.directions_run_rounded),
    ];

    final list = <_Progression>[];
    var level = 1;

    void addStanceSet({required String group, required String suffix, required String detail, required IconData defaultIcon}) {
      for (final (k, name, _) in baseStances) {
        final id = 'ex_bal_${k}_$suffix';
        final thisLevel = level;
        list.add(
          _Progression(
            group: group,
            level: level++,
            title: name,
            detail: detail,
            icon: defaultIcon,
            exerciseId: id,
            onStart: (ctx) => ctx.push(AppRoutes.exercise, extra: ExerciseNavArgs(exerciseId: id, level: thisLevel)),
          ),
        );
      }
    }

    // Eyes open A-D
    addStanceSet(
      group: 'Eyes open',
      suffix: 'open',
      detail: '30s × 3 reps • rest + symptom re-check',
      defaultIcon: Icons.remove_red_eye_rounded,
    );

    // Eyes closed A-D
    addStanceSet(
      group: 'Eyes closed',
      suffix: 'closed',
      detail: '30s × 3 reps • rest + symptom re-check',
      defaultIcon: Icons.visibility_off_rounded,
    );

    // Eyes open with head turns vertical/horizontal A-D
    addStanceSet(
      group: 'Head turns (eyes open) — vertical',
      suffix: 'ht_v_open',
      detail: '30s × 3 reps • steady head turns • rest + symptom re-check',
      defaultIcon: Icons.swap_vert_rounded,
    );
    addStanceSet(
      group: 'Head turns (eyes open) — horizontal',
      suffix: 'ht_h_open',
      detail: '30s × 3 reps • steady head turns • rest + symptom re-check',
      defaultIcon: Icons.swap_horiz_rounded,
    );

    // Eyes closed with head turns A-D
    addStanceSet(
      group: 'Head turns (eyes closed) — vertical',
      suffix: 'ht_v_closed',
      detail: '30s × 3 reps • steady head turns • rest + symptom re-check',
      defaultIcon: Icons.swap_vert_rounded,
    );
    addStanceSet(
      group: 'Head turns (eyes closed) — horizontal',
      suffix: 'ht_h_closed',
      detail: '30s × 3 reps • steady head turns • rest + symptom re-check',
      defaultIcon: Icons.swap_horiz_rounded,
    );

    // Walking normal, semi-tandem, tandem
    const walk = [
      ('walk_norm', 'Walking (normal)', Icons.directions_walk_rounded),
      ('walk_st', 'Walking (semi-tandem)', Icons.directions_walk_rounded),
      ('walk_tan', 'Walking (tandem)', Icons.directions_walk_rounded),
    ];
    for (final (k, name, icon) in walk) {
      final id = 'ex_bal_$k';
      final thisLevel = level;
      list.add(
        _Progression(
          group: 'Walking',
          level: level++,
          title: name,
          detail: '30s × 3 reps • move slowly • rest + symptom re-check',
          icon: icon,
          exerciseId: id,
          onStart: (ctx) => ctx.push(AppRoutes.exercise, extra: ExerciseNavArgs(exerciseId: id, level: thisLevel)),
        ),
      );
    }

    // Walking + head turns (eyes open then closed)
    const walkTurns = [
      ('walk_ht_v_open', 'Walking + head turns vertical (eyes open)', Icons.swap_vert_rounded),
      ('walk_ht_h_open', 'Walking + head turns horizontal (eyes open)', Icons.swap_horiz_rounded),
      ('walk_ht_v_closed', 'Walking + head turns vertical (eyes closed)', Icons.swap_vert_rounded),
      ('walk_ht_h_closed', 'Walking + head turns horizontal (eyes closed)', Icons.swap_horiz_rounded),
    ];
    for (final (k, name, icon) in walkTurns) {
      final id = 'ex_bal_$k';
      final thisLevel = level;
      list.add(
        _Progression(
          group: k.contains('closed') ? 'Walking + head turns (eyes closed)' : 'Walking + head turns (eyes open)',
          level: level++,
          title: name,
          detail: '30s × 3 reps • keep steps slow • rest + symptom re-check',
          icon: icon,
          exerciseId: id,
          onStart: (ctx) => ctx.push(AppRoutes.exercise, extra: ExerciseNavArgs(exerciseId: id, level: thisLevel)),
        ),
      );
    }

    // Busy background variants (same set; appended).
    final base = List<_Progression>.from(list);
    for (var i = 0; i < base.length; i++) {
      final p = base[i];
      final busyStyle = _busyStyleForIndex(i, base.length);
      final id = '${p.exerciseId}${busyStyle.suffix}';
      final thisLevel = level;
      list.add(
        _Progression(
          group: 'Busy background (advanced)',
          level: level++,
          title: '${p.title} — busy background',
          detail: 'Busy background: ${busyStyle.label}. Same movement, busier visual environment.',
          icon: Icons.texture_rounded,
          exerciseId: id,
          onStart: (ctx) => ctx.push(AppRoutes.exercise, extra: ExerciseNavArgs(exerciseId: id, level: thisLevel)),
        ),
      );
    }

    return list;
  }
}

class _AerobicProgressionFactory {
  static List<_Progression> build(AppState appState) {
    final entries = <({int level, String title, String detail, IconData icon})>[
      (level: 1, title: 'Stationary Bike — 10 min (inside)', detail: 'Starting dose (if available). Symptom check start/half/end.', icon: Icons.pedal_bike_rounded),
      (level: 2, title: 'Stationary Bike — 15 min (inside)', detail: 'Progress gradually when stable.', icon: Icons.pedal_bike_rounded),
      (level: 3, title: 'Stationary Bike — 20 min (inside)', detail: 'Progress gradually when stable.', icon: Icons.pedal_bike_rounded),
      (level: 4, title: 'Walk — 10 min (treadmill)', detail: 'Symptom check start/half/end.', icon: Icons.directions_walk_rounded),
      (level: 5, title: 'Walk — 15 min (treadmill)', detail: 'Progress gradually when stable.', icon: Icons.directions_walk_rounded),
      (level: 6, title: 'Walk — 20 min (treadmill)', detail: 'Progress gradually when stable.', icon: Icons.directions_walk_rounded),
      (level: 7, title: 'Walk outside — 10 min', detail: 'Outdoor walking; keep it easy.', icon: Icons.park_rounded),
      (level: 8, title: 'Walk outside — 15 min', detail: 'Progress gradually when stable.', icon: Icons.park_rounded),
      (level: 9, title: 'Walk outside — 20 min', detail: 'Progress gradually when stable.', icon: Icons.park_rounded),
      (level: 10, title: 'Walk/Jog — 10 min (2:1)', detail: '2 min walk / 1 min jog', icon: Icons.directions_run_rounded),
      (level: 11, title: 'Walk/Jog — 10 min (3:2)', detail: '3 min walk / 2 min jog', icon: Icons.directions_run_rounded),
      (level: 12, title: 'Walk/Jog — 10 min (1:1)', detail: '1 min walk / 1 min jog', icon: Icons.directions_run_rounded),
      (level: 13, title: 'Walk/Jog — 10 min (1:2)', detail: '1 min walk / 2 min jog', icon: Icons.directions_run_rounded),
      (level: 14, title: 'Jog — 10 min', detail: 'Jog continuously if stable.', icon: Icons.directions_run_rounded),
      (level: 15, title: 'Jog — 15 min', detail: 'Progress gradually when stable.', icon: Icons.directions_run_rounded),
      (level: 16, title: 'Jog — 20 min', detail: 'Progress gradually when stable.', icon: Icons.directions_run_rounded),
    ];

    final equipment = appState.userProfile.aerobicEquipment;
    bool has(String key) => equipment.contains(key);

    bool visibleForEquipment(int level) {
      // Levels 1-3: stationary bike.
      if (level <= 3) return has(AerobicEquipmentKeys.stationaryBike);
      // Levels 4-6: treadmill walking.
      if (level >= 4 && level <= 6) return has(AerobicEquipmentKeys.treadmill);
      // Levels 7-9: walk outside (no special equipment).
      if (level >= 7 && level <= 9) return true;
      // Outside bike not yet in ladder; keep for future.
      // Levels 10-16: walk/jog/jog (no equipment required).
      return true;
    }

    return [
      for (final e in entries)
        if (visibleForEquipment(e.level))
          _Progression(
            group: 'Aerobic',
            level: e.level,
            title: e.title,
            detail: e.detail,
            icon: e.icon,
            exerciseId: 'ex_aero_${e.level}',
            onStart: (ctx) => ctx.push(AppRoutes.aerobic, extra: 'ex_aero_${e.level}'),
          ),
    ];
  }
}

class _Progression {
  const _Progression({required this.group, required this.level, required this.title, required this.detail, required this.icon, required this.onStart, required this.exerciseId});

  final String group;
  final int level;
  final String title;
  final String detail;
  final IconData icon;
  final String exerciseId;
  final void Function(BuildContext context) onStart;
}

class _VestibularProgressionFactory {
  static List<_Progression> build() {
    // Progress by complexity (requested): VOR x1 → Active eye-head → VOR x2.
    // We still rotate types every ~3 levels so users don't get stuck on one type.
    const kinds = [
      ('vorx1', 'VOR x1', Icons.sync_alt_rounded),
      ('active_eye_head', 'Active Eye-Head', Icons.visibility_rounded),
      ('vorx2', 'VOR x2', Icons.swap_horiz_rounded),
    ];

    // Interleave kinds in 3-level blocks so users don't do *all* Convergence then *all* Gaze, etc.
    // (Requested: after ~3 levels of one type, switch to another, while still ramping difficulty.)
    final variants = _VariantFactory.vestibularVariants();
    final normal = variants.where((v) => !v.id.contains('_busy')).toList(growable: false);
    final busy = variants.where((v) => v.id.contains('_busy')).toList(growable: false);

    final list = <_Progression>[];
    var globalLevel = 1;

    void addEntry({required String kindKey, required String kindLabel, required IconData icon, required _Variant v, required int lvl, required String group}) {
      final id = 'ex_vest_${kindKey}_${v.id}';
      list.add(
        _Progression(
          group: group,
          level: lvl,
          title: '${kindLabel} ${v.title}',
          detail: '30s × 3 reps • starts at 60 bpm • builds when symptoms don’t rise',
          icon: icon,
          exerciseId: id,
          onStart: (ctx) => ctx.push(AppRoutes.exercise, extra: ExerciseNavArgs(exerciseId: id, level: lvl)),
        ),
      );
    }

    for (var chunkStart = 0; chunkStart < normal.length; chunkStart += 3) {
      for (final (kindKey, kindLabel, icon) in kinds) {
        for (var j = 0; j < 3 && (chunkStart + j) < normal.length; j++) {
          addEntry(kindKey: kindKey, kindLabel: kindLabel, icon: icon, v: normal[chunkStart + j], lvl: globalLevel, group: 'Vestibular Program');
          globalLevel += 1;
        }
      }
    }

    // Busy background advanced block, still interleaved, with progressive busy styles.
    for (var chunkStart = 0; chunkStart < busy.length; chunkStart += 3) {
      for (final (kindKey, kindLabel, _) in kinds) {
        for (var j = 0; j < 3 && (chunkStart + j) < busy.length; j++) {
          final v = busy[chunkStart + j];
          final busyStyle = _busyStyleForIndex(chunkStart + j, busy.length);
          final base = 'ex_vest_${kindKey}_${v.id}';
          final id = '$base${busyStyle.suffix}';
          list.add(
            _Progression(
              group: 'Vestibular Program — Busy background (advanced)',
              level: globalLevel,
              title: '${kindLabel} ${v.title.replaceAll(' (busy background)', '')} — busy background',
              detail: 'Busy background: ${busyStyle.label}. Same movement, busier visual environment.',
              icon: Icons.texture_rounded,
              exerciseId: id,
              onStart: (ctx) => ctx.push(AppRoutes.exercise, extra: ExerciseNavArgs(exerciseId: id, level: globalLevel)),
            ),
          );
          globalLevel += 1;
        }
      }
    }

    return list;
  }
}

class _VisualProgressionFactory {
  static List<_Progression> build() {
    final variants = _VariantFactory.vestibularVariants();
    final normal = variants.where((v) => !v.id.contains('_busy')).toList(growable: false);
    final busy = variants.where((v) => v.id.contains('_busy')).toList(growable: false);

    final list = <_Progression>[];
    var globalLevel = 1;

    // Tracking gets sprinkled in early as symptom-friendly variety.
    const trackingPatterns = [
      ('square', 'Large square'),
      ('circle', 'Circle'),
      ('figure8', 'Figure 8'),
      ('sporadic', 'Sporadic'),
    ];

    const programKinds = [
      ('convergence', 'Convergence', Icons.visibility_rounded),
      ('gaze_stabilization', 'Gaze Stabilization', Icons.center_focus_strong_rounded),
      ('saccades', 'Saccades', Icons.compare_arrows_rounded),
      // 4 Card VOR is a visual attention + saccade drill; keep it in Visual (not Vestibular).
      ('four_card_vor', '4 Card VOR', Icons.dashboard_customize_rounded),
    ];

    for (var chunkStart = 0; chunkStart < normal.length; chunkStart += 3) {
      for (final (kindKey, kindLabel, icon) in programKinds) {
        for (var j = 0; j < 3 && (chunkStart + j) < normal.length; j++) {
          final v = normal[chunkStart + j];
          final id = 'ex_vis_${kindKey}_${v.id}';
          list.add(
            _Progression(
              group: 'Visual Program',
              level: globalLevel,
              title: '${kindLabel} ${v.title}',
              detail: '30s × 3 reps • metronome pacing • builds when symptoms don’t rise',
              icon: icon,
              exerciseId: id,
              onStart: (ctx) => ctx.push(AppRoutes.exercise, extra: ExerciseNavArgs(exerciseId: id, level: globalLevel)),
            ),
          );
          globalLevel += 1;
        }

        // Sprinkle a tracking option after each 3-level block of each kind.
        final pat = trackingPatterns[((globalLevel - 1) ~/ 3) % trackingPatterns.length];
        final trackId = 'ex_vis_tracking_${pat.$1}';
        list.add(
          _Progression(
            group: 'Visual Program',
            level: globalLevel,
            title: 'Tracking Moving Object — ${pat.$2}',
            detail: 'Track the moving letter with your eyes (calm pace).',
            icon: Icons.motion_photos_on_rounded,
            exerciseId: trackId,
            onStart: (ctx) => ctx.push(AppRoutes.exercise, extra: ExerciseNavArgs(exerciseId: trackId, level: globalLevel)),
          ),
        );
        globalLevel += 1;
      }
    }

    for (var chunkStart = 0; chunkStart < busy.length; chunkStart += 3) {
      for (final (kindKey, kindLabel, _) in programKinds) {
        for (var j = 0; j < 3 && (chunkStart + j) < busy.length; j++) {
          final v = busy[chunkStart + j];
          final busyStyle = _busyStyleForIndex(chunkStart + j, busy.length);
          final id = 'ex_vis_${kindKey}_${v.id}${busyStyle.suffix}';
          list.add(
            _Progression(
              group: 'Visual Program — Busy background (advanced)',
              level: globalLevel,
              title: '${kindLabel} ${v.title.replaceAll(' (busy background)', '')} — busy background',
              detail: 'Busy background: ${busyStyle.label}. Same mechanics, busier visual environment.',
              icon: Icons.texture_rounded,
              exerciseId: id,
              onStart: (ctx) => ctx.push(AppRoutes.exercise, extra: ExerciseNavArgs(exerciseId: id, level: globalLevel)),
            ),
          );
          globalLevel += 1;
        }
      }
    }

    return list;
  }
}

enum _BusyBgStage { lines, zigzags, dots, shapes }

extension on _BusyBgStage {
  String get label {
    switch (this) {
      case _BusyBgStage.lines:
        return 'straight lines';
      case _BusyBgStage.zigzags:
        return 'zig-zags';
      case _BusyBgStage.dots:
        return 'dots';
      case _BusyBgStage.shapes:
        return 'colored shapes';
    }
  }

  String get suffix {
    switch (this) {
      case _BusyBgStage.lines:
        return '_busy_lines';
      case _BusyBgStage.zigzags:
        return '_busy_zigzags';
      case _BusyBgStage.dots:
        return '_busy_dots';
      case _BusyBgStage.shapes:
        return '_busy_shapes';
    }
  }
}

_BusyBgStage _busyStyleForIndex(int index, int total) {
  if (total <= 0) return _BusyBgStage.lines;
  final t = index / total;
  if (t < 0.25) return _BusyBgStage.lines;
  if (t < 0.50) return _BusyBgStage.zigzags;
  if (t < 0.75) return _BusyBgStage.dots;
  return _BusyBgStage.shapes;
}

class _Variant {
  const _Variant({required this.id, required this.title});
  final String id;
  final String title;
}

class _VariantFactory {
  static List<_Variant> vestibularVariants() {
    // Ordered exactly as requested.
    return const [
      _Variant(id: 'seated_near_horizontal', title: '— seated (near) horizontal'),
      _Variant(id: 'seated_near_vertical', title: '— seated (near) vertical'),
      _Variant(id: 'seated_near_diagonal', title: '— seated (near) diagonal'),
      _Variant(id: 'seated_far_horizontal', title: '— seated (far) horizontal'),
      _Variant(id: 'seated_far_vertical', title: '— seated (far) vertical'),
      _Variant(id: 'seated_far_diagonal', title: '— seated (far) diagonal'),
      _Variant(id: 'standing_feet_together_vertical', title: '— standing (feet together) vertical'),
      _Variant(id: 'standing_feet_together_horizontal', title: '— standing (feet together) horizontal'),
      _Variant(id: 'standing_feet_together_diagonal', title: '— standing (feet together) diagonal'),
      _Variant(id: 'standing_feet_together_vertical_busy', title: '— standing (feet together) vertical (busy background)'),
      _Variant(id: 'standing_feet_together_horizontal_busy', title: '— standing (feet together) horizontal (busy background)'),
      _Variant(id: 'standing_feet_together_diagonal_busy', title: '— standing (feet together) diagonal (busy background)'),
      _Variant(id: 'semi_tandem_vertical', title: '— semi-tandem vertical'),
      _Variant(id: 'semi_tandem_horizontal', title: '— semi-tandem horizontal'),
      _Variant(id: 'semi_tandem_diagonal', title: '— semi-tandem diagonal'),
      _Variant(id: 'semi_tandem_vertical_busy', title: '— semi-tandem vertical (busy background)'),
      _Variant(id: 'semi_tandem_horizontal_busy', title: '— semi-tandem horizontal (busy background)'),
      _Variant(id: 'semi_tandem_diagonal_busy', title: '— semi-tandem diagonal (busy background)'),
      _Variant(id: 'tandem_vertical', title: '— tandem vertical'),
      _Variant(id: 'tandem_horizontal', title: '— tandem horizontal'),
      _Variant(id: 'tandem_diagonal', title: '— tandem diagonal'),
      _Variant(id: 'tandem_vertical_busy', title: '— tandem vertical (busy background)'),
      _Variant(id: 'tandem_horizontal_busy', title: '— tandem horizontal (busy background)'),
      _Variant(id: 'tandem_diagonal_busy', title: '— tandem diagonal (busy background)'),
      _Variant(id: 'single_leg_vertical', title: '— single-leg vertical'),
      _Variant(id: 'single_leg_horizontal', title: '— single-leg horizontal'),
      _Variant(id: 'single_leg_diagonal', title: '— single-leg diagonal'),
      _Variant(id: 'single_leg_vertical_busy', title: '— single-leg vertical (busy background)'),
      _Variant(id: 'single_leg_horizontal_busy', title: '— single-leg horizontal (busy background)'),
      _Variant(id: 'single_leg_diagonal_busy', title: '— single-leg diagonal (busy background)'),
      _Variant(id: 'walking_vertical', title: '— walking vertical'),
      _Variant(id: 'walking_horizontal', title: '— walking horizontal'),
      _Variant(id: 'walking_diagonal', title: '— walking diagonal'),
      _Variant(id: 'walking_vertical_busy', title: '— walking vertical (busy background)'),
      _Variant(id: 'walking_horizontal_busy', title: '— walking horizontal (busy background)'),
      _Variant(id: 'walking_diagonal_busy', title: '— walking diagonal (busy background)'),
    ];
  }
}
