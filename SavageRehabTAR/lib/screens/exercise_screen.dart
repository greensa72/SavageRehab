import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:web/web.dart' as web;
import '../app_state.dart';
import '../nav.dart';
import '../theme.dart';
import 'package:savage_rehab_for_concussion/widgets/level_badge.dart';

class _MetronomeSound {
  _MetronomeSound._();

  static final _MetronomeSound instance = _MetronomeSound._();
  final AudioPlayer _player = AudioPlayer()..setReleaseMode(ReleaseMode.stop);
  Uint8List? _clickWav;

  Future<void> playClick({double volume = 0.9}) async {
    try {
      _clickWav ??= _generateWavClick();
      await _player.play(BytesSource(_clickWav!), volume: volume);
    } catch (e) {
      debugPrint('Metronome click failed: $e');
      try {
        SystemSound.play(SystemSoundType.click);
      } catch (_) {}
    }
  }

  Uint8List _generateWavClick() {
    const sampleRate = 44100;
    const ms = 28;
    // Lower pitch to reduce noxiousness.
    const freq = 440.0;
    final sampleCount = (sampleRate * ms / 1000).round();
    final pcm = Int16List(sampleCount);
    for (var i = 0; i < sampleCount; i++) {
      final t = i / sampleRate;
      final env = (1.0 - (i / sampleCount)).clamp(0.0, 1.0);
      final v = math.sin(2 * math.pi * freq * t) * env;
      pcm[i] = (v * 16000).round();
    }

    final byteData = ByteData(44 + pcm.lengthInBytes);
    void writeStr(int offset, String s) {
      for (var i = 0; i < s.length; i++) {
        byteData.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    writeStr(0, 'RIFF');
    byteData.setUint32(4, 36 + pcm.lengthInBytes, Endian.little);
    writeStr(8, 'WAVE');
    writeStr(12, 'fmt ');
    byteData.setUint32(16, 16, Endian.little);
    byteData.setUint16(20, 1, Endian.little);
    byteData.setUint16(22, 1, Endian.little);
    byteData.setUint32(24, sampleRate, Endian.little);
    byteData.setUint32(28, sampleRate * 2, Endian.little);
    byteData.setUint16(32, 2, Endian.little);
    byteData.setUint16(34, 16, Endian.little);
    writeStr(36, 'data');
    byteData.setUint32(40, pcm.lengthInBytes, Endian.little);
    final pcmBytes = pcm.buffer.asUint8List();
    for (var i = 0; i < pcmBytes.length; i++) {
      byteData.setUint8(44 + i, pcmBytes[i]);
    }
    return byteData.buffer.asUint8List();
  }
}

class ExerciseScreen extends StatefulWidget {
  final String exerciseId;
  final int? level;

  const ExerciseScreen({super.key, required this.exerciseId, this.level});

  @override
  State<ExerciseScreen> createState() => _ExerciseScreenState();
}

class _ExerciseScreenState extends State<ExerciseScreen> {
  Timer? _timer;
  int _remainingSeconds = 0;
  bool _isRunning = false;
  Exercise? _exercise;

  bool get _audioEnabled => context.read<AppState>().userProfile.audioCuesEnabled;

  @override
  void initState() {
    super.initState();
    // Fetch exercise from AppState
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final appState = context.read<AppState>();
      final exercise = appState.getExerciseById(widget.exerciseId);
      if (exercise != null) {
        setState(() {
          _exercise = exercise;
          _remainingSeconds = exercise.durationSeconds;
        });
      } else {
        debugPrint('Exercise not found: ${widget.exerciseId}');
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _toggleTimer() {
    if (_isRunning) {
      _timer?.cancel();
      setState(() => _isRunning = false);
    } else {
      setState(() => _isRunning = true);
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (_remainingSeconds > 0) {
          setState(() => _remainingSeconds--);
        } else {
          _timer?.cancel();
          setState(() => _isRunning = false);
          if (_audioEnabled) {
            SystemSound.play(SystemSoundType.alert);
          }
        }
      });
    }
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

  String _displayHeaderTitle() {
    // IMPORTANT: The level shown on the list page must match the level shown here.
    // So we only use the explicit `widget.level` passed via routing.
    final level = widget.level;
    if (level != null) return 'Level $level';
    return _exercise?.title ?? '';
  }

  @override
  Widget build(BuildContext context) {
    if (_exercise == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    // Specialized, fully in-app exercise experiences.
    final id = _exercise!.id;
    if (id.startsWith('ex_vest_')) {
      if (id.contains('_vorx2_')) return _VorX2FlowScreen(exerciseId: widget.exerciseId, title: _displayHeaderTitle(), level: widget.level);
      if (id.contains('_active_eye_head_')) return _ActiveEyeHeadFlowScreen(exerciseId: widget.exerciseId, title: _displayHeaderTitle(), level: widget.level);
      return _VorX1FlowScreen(exerciseId: widget.exerciseId, title: _displayHeaderTitle(), level: widget.level);
    }
    if (id.startsWith('ex_vis_')) {
      if (id.contains('gaze')) return _GazeStabilizationFlowScreen(exerciseId: widget.exerciseId, title: _displayHeaderTitle(), level: widget.level);
      if (id.contains('saccade')) return _SaccadesFlowScreen(exerciseId: widget.exerciseId, title: _displayHeaderTitle(), level: widget.level);
      if (id.contains('track')) return _TrackingFlowScreen(exerciseId: widget.exerciseId, title: _displayHeaderTitle(), level: widget.level);
      if (id.contains('_four_card_vor_')) return _FourCardVorFlowScreen(exerciseId: widget.exerciseId, title: _displayHeaderTitle(), level: widget.level);
      return _ConvergenceFlowScreen(exerciseId: widget.exerciseId, title: _displayHeaderTitle(), level: widget.level);
    }
    if (id.startsWith('ex_bal_')) return _BalanceFlowScreen(exerciseId: widget.exerciseId, title: _displayHeaderTitle());

    final theme = Theme.of(context);
    final isCompleted = context.watch<AppState>().isExerciseCompleted(widget.exerciseId);

    return Scaffold(
      appBar: AppBar(
        title: Text(_displayHeaderTitle()),
      ),
      body: SafeArea(
        child: Padding(
          padding: AppSpacing.paddingXl,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Instructions',
                style: context.textStyles.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              
              Expanded(
                child: Container(
                  padding: AppSpacing.paddingLg,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.2)),
                  ),
                  child: ListView.builder(
                    itemCount: _exercise!.instructions.length,
                    itemBuilder: (context, index) {
                      return Padding(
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
                                _exercise!.instructions[index],
                                style: context.textStyles.bodyLarge,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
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
                      onPressed: _remainingSeconds == 0 ? null : _toggleTimer,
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

// ---------------------------- Balance variations -----------------------------

enum _BalanceStance { feetTogether, semiTandem, tandem, singleLeg, walking }
enum _BalanceEyes { open, closed }
enum _BalanceHeadTurns { none, vertical, horizontal }

class _BalanceVariant {
  const _BalanceVariant({required this.stance, required this.eyes, required this.headTurns, required this.busyBackground});
  final _BalanceStance stance;
  final _BalanceEyes eyes;
  final _BalanceHeadTurns headTurns;
  final bool busyBackground;

  static _BalanceVariant fromExerciseId(String id) {
    final base = id.replaceFirst('ex_bal_', '');
    final busy = base.contains('_busy');
    // Support both old `_busy` ids and new `_busy_<pattern>` suffixes.
    final cleaned = base.replaceAll(RegExp(r'_busy(_(lines|zigzags|dots|shapes))?'), '');
    final parts = cleaned.split('_');
    // Expected patterns produced by ExerciseCategoryScreen factories:
    // ex_bal_ft_open, ex_bal_tan_closed, ex_bal_st_ht_v_open, ex_bal_walk_normal_open, ...
    _BalanceStance stance = _BalanceStance.feetTogether;
    if (parts.isNotEmpty) {
      stance = switch (parts.first) {
        'ft' => _BalanceStance.feetTogether,
        'st' => _BalanceStance.semiTandem,
        'tan' => _BalanceStance.tandem,
        'sl' => _BalanceStance.singleLeg,
        'walk' => _BalanceStance.walking,
        _ => _BalanceStance.feetTogether,
      };
    }

    _BalanceEyes eyes = _BalanceEyes.open;
    if (parts.contains('closed')) eyes = _BalanceEyes.closed;

    _BalanceHeadTurns ht = _BalanceHeadTurns.none;
    if (parts.contains('ht') && parts.contains('v')) ht = _BalanceHeadTurns.vertical;
    if (parts.contains('ht') && parts.contains('h')) ht = _BalanceHeadTurns.horizontal;

    return _BalanceVariant(stance: stance, eyes: eyes, headTurns: ht, busyBackground: busy);
  }

  List<String> instructionBullets() {
    final stanceLine = switch (stance) {
      _BalanceStance.feetTogether => 'Feet together (touching).',
      _BalanceStance.semiTandem => 'Heel of one foot next to the toes of the other (semi-tandem).',
      _BalanceStance.tandem => 'One foot in front of the other (tandem).',
      _BalanceStance.singleLeg => 'Single-leg stance (hold onto safety surface if needed).',
      _BalanceStance.walking => 'Walk steadily and smoothly.',
    };
    final eyesLine = eyes == _BalanceEyes.open ? 'Eyes open.' : 'Eyes closed.';
    final headLine = switch (headTurns) {
      _BalanceHeadTurns.none => 'Hold still.',
      _BalanceHeadTurns.vertical => 'Add gentle head turns up/down (vertical).',
      _BalanceHeadTurns.horizontal => 'Add gentle head turns side-to-side (horizontal).',
    };
    final busyLine = busyBackground
        ? 'Busy background: stand in front of a window, TV, picture, or other visually “busy” scene.'
        : null;

    return [
      'Set up safely: stand in a corner or near a wall. Chair in front if needed.',
      stanceLine,
      eyesLine,
      'Arms crossed over your chest.',
      headLine,
      if (busyLine != null) busyLine,
    ];
  }

  _FootprintMode footprintMode() {
    return switch (stance) {
      _BalanceStance.feetTogether => _FootprintMode.feetTogether,
      _BalanceStance.semiTandem => _FootprintMode.semiTandem,
      _BalanceStance.tandem => _FootprintMode.tandem,
      _BalanceStance.singleLeg => _FootprintMode.singleLeg,
      _BalanceStance.walking => _FootprintMode.walking,
    };
  }
}

class _BalanceFlowScreen extends StatefulWidget {
  const _BalanceFlowScreen({required this.exerciseId, required this.title});
  final String exerciseId;
  final String title;

  @override
  State<_BalanceFlowScreen> createState() => _BalanceFlowScreenState();
}

class _BalanceFlowScreenState extends State<_BalanceFlowScreen> {
  bool _started = false;

  static const _demoImage = 'assets/images/balance_exercise_tandem_stance_illustration_blue_1774819367684.jpg';

  @override
  Widget build(BuildContext context) {
    final seconds = context.read<AppState>().userProfile.balanceHoldSeconds;
    final variant = _BalanceVariant.fromExerciseId(widget.exerciseId);
    final theme = Theme.of(context);
    final footprintMode = variant.footprintMode();

    if (!_started) {
      return _InstructionScaffold(
        title: widget.title,
        header: _BalanceSetupPanel(mode: footprintMode),
        bullets: variant.instructionBullets(),
        primaryLabel: 'Start Balance',
        onPrimary: () => setState(() => _started = true),
      );
    }

    return _MinimalRepRestTrainer(
      title: widget.title,
      exerciseId: widget.exerciseId,
      totalReps: 3,
      repSeconds: seconds,
      restSeconds: 60,
      metronomeBpm: 0,
      forceMetronomeAudio: false,
      showMovingDot: false,
      centerLetter: null,
      centerLetterFontSize: 18,
      showWorkTimer: true,
      restTipText: "Rest 1 minute. Sit down, take deep breaths, and stare at something that isn't moving.",
      progressionTrackKey: AppProgressionTracks.balance,
      progressionMaxLevel: 24,
      busyBackground: variant.busyBackground,
      workOverlay: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.xl),
            child: Image.asset(
              _demoImage,
              height: 220,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(height: 14),
          AspectRatio(
            aspectRatio: 2.2,
            child: CustomPaint(painter: _FootprintPainter(color: theme.colorScheme.primary.withValues(alpha: 0.24), mode: footprintMode)),
          ),
        ],
      ),
    );
  }
}

class _BalanceSetupPanel extends StatelessWidget {
  const _BalanceSetupPanel({required this.mode});
  final _FootprintMode mode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: AspectRatio(aspectRatio: 1.6, child: CustomPaint(painter: _FootprintPainter(color: theme.colorScheme.primary.withValues(alpha: 0.22), mode: mode)))),
              const SizedBox(width: 12),
              Expanded(child: AspectRatio(aspectRatio: 1.6, child: CustomPaint(painter: _CornerSafetyPainter(accent: theme.colorScheme.primary.withValues(alpha: 0.35))))),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Set up safely: corner + chair. Arms crossed.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// Specialized trainers
// =============================================================================

// ignore: unused_element
class _ConvergenceTrainerScreen extends StatelessWidget {
  final String exerciseId;
  final String title;

  const _ConvergenceTrainerScreen({required this.exerciseId, required this.title});

  @override
  Widget build(BuildContext context) {
    return _RepTimerScaffold(
      title: title,
      exerciseId: exerciseId,
      repSeconds: 30,
      totalReps: 3,
      header: const _TargetPanel(letter: '●', fontSize: 26),
      instructionTitle: 'How to do it',
      instructions: const [
        'Sit comfortably. Hold a thumb or pencil at arm’s length.',
        'Stare at the target. Slowly bring it toward your nose.',
        'If it doubles, move it slightly away until it becomes single again.',
        'Go slow. If symptoms rise by >4 points, stop and rest.',
      ],
      showMetronome: false,
      metronomeBpm: 60,
    );
  }
}

class _ConvergenceFlowScreen extends StatefulWidget {
  const _ConvergenceFlowScreen({required this.exerciseId, required this.title, this.level});
  final String exerciseId;
  final String title;
  final int? level;

  @override
  State<_ConvergenceFlowScreen> createState() => _ConvergenceFlowScreenState();
}

class _ConvergenceFlowScreenState extends State<_ConvergenceFlowScreen> {
  bool _started = false;

  @override
  Widget build(BuildContext context) {
    if (!_started) {
      return _InstructionScaffold(
        title: widget.title,
        header: const _TargetPanel(letter: 'A', fontSize: 18),
        bullets: const [
          'Sit comfortably. Hold your thumb at arm’s length, in front of your nose.',
          'Look at the letter on the screen and your thumb together (keep both in view).',
          'Slowly bring your thumb toward your nose while keeping the target single.',
          'If it doubles, move slightly away until it becomes single again, then continue.',
          'If symptoms rise by >4 points, stop and rest.',
        ],
        primaryLabel: 'Start Convergence',
        onPrimary: () => setState(() => _started = true),
      );
    }

    return _MinimalRepRestTrainer(
      title: widget.title,
      exerciseId: widget.exerciseId,
      level: widget.level,
      totalReps: 3,
      repSeconds: 30,
      restSeconds: 60,
      metronomeBpm: 0,
      forceMetronomeAudio: false,
      showMovingDot: false,
      centerLetter: 'A',
      centerLetterFontSize: 18,
      showWorkTimer: true,
      restTipText: "Rest 1 minute. Sit down, stare at something that isn't moving, and take a deep breath.",
      progressionTrackKey: AppProgressionTracks.visual,
      progressionMaxLevel: 3,
    );
  }
}

class _GazeStabilizationFlowScreen extends StatefulWidget {
  const _GazeStabilizationFlowScreen({required this.exerciseId, required this.title, this.level});
  final String exerciseId;
  final String title;
  final int? level;

  @override
  State<_GazeStabilizationFlowScreen> createState() => _GazeStabilizationFlowScreenState();
}

class _GazeStabilizationFlowScreenState extends State<_GazeStabilizationFlowScreen> {
  bool _started = false;

  bool _isDiagonal(String id) => id.contains('diagonal') || id.contains('diag');
  bool _isVertical(String id) => id.contains('vertical') || id.contains('up_down') || id.contains('up-down');

  String _movementCue() {
    final id = widget.exerciseId;
    if (_isDiagonal(id)) return 'Move your phone diagonally corner-to-corner (upper-left → lower-right, then upper-right → lower-left) to the beat.';
    if (_isVertical(id)) return 'Move your phone up-and-down to the beat (like “yes”).';
    return 'Move your phone side-to-side to the beat (like “no”).';
  }

  @override
  Widget build(BuildContext context) {
    if (!_started) {
      return _InstructionScaffold(
        title: widget.title,
        header: const _TargetPanel(letter: 'A', fontSize: 54),
        bullets: [
          'Turn on your metronome if it helps you stay on track.',
          'Keep your eyes locked on the letter.',
          _movementCue(),
          'If symptoms rise by >4 points or feel unsafe, stop and rest.',
        ],
        primaryLabel: 'Start Gaze Stabilization',
        onPrimary: () => setState(() => _started = true),
      );
    }

    return _MinimalRepRestTrainer(
      title: widget.title,
      exerciseId: widget.exerciseId,
      level: widget.level,
      totalReps: 3,
      repSeconds: 30,
      restSeconds: 60,
      metronomeBpm: 60,
      forceMetronomeAudio: true,
      showMovingDot: true,
      ghostGuideType: _GhostGuideType.hand,
      centerLetter: 'A',
      centerLetterFontSize: 54,
      showWorkTimer: false,
      restTipText: "Rest 1 minute. Sit down, take deep breaths, and stare at something that isn't moving.",
      progressionTrackKey: AppProgressionTracks.visual,
      progressionMaxLevel: 4,
      busyBackground: widget.exerciseId.contains('_busy'),
    );
  }
}

class _SaccadesFlowScreen extends StatefulWidget {
  const _SaccadesFlowScreen({required this.exerciseId, required this.title, this.level});
  final String exerciseId;
  final String title;
  final int? level;

  @override
  State<_SaccadesFlowScreen> createState() => _SaccadesFlowScreenState();
}

class _SaccadesFlowScreenState extends State<_SaccadesFlowScreen> {
  bool _started = false;

  // Anchor keys used to derive the ghost-eye path from the *actual rendered* A/B positions.
  // This prevents desktop/laptop layouts from drifting away from the targets.
  final GlobalKey _aKey = GlobalKey(debugLabel: 'saccades_A');
  final GlobalKey _bKey = GlobalKey(debugLabel: 'saccades_B');
  late final ValueNotifier<_ABAnchors?> _abAnchors = ValueNotifier<_ABAnchors?>(null);

  @override
  void dispose() {
    _abAnchors.dispose();
    super.dispose();
  }

  void _updateAnchors() {
    final aCtx = _aKey.currentContext;
    final bCtx = _bKey.currentContext;
    if (aCtx == null || bCtx == null) return;
    final aObj = aCtx.findRenderObject();
    final bObj = bCtx.findRenderObject();
    if (aObj is! RenderBox || bObj is! RenderBox) return;
    final aCenter = aObj.localToGlobal(aObj.size.center(Offset.zero));
    final bCenter = bObj.localToGlobal(bObj.size.center(Offset.zero));
    _abAnchors.value = _ABAnchors(aGlobal: aCenter, bGlobal: bCenter);
  }

  @override
  Widget build(BuildContext context) {
    // Keep anchors fresh after each layout; this is cheap and only runs while this screen is active.
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateAnchors());
    if (!_started) {
      return _InstructionScaffold(
        title: widget.title,
        header: _SaccadesDemoPanel(exerciseId: widget.exerciseId),
        bullets: const [
          'Turn your phone sideways (landscape).',
          'Look back-and-forth between the big A (left) and big B (right).',
          'Keep your head still. Only your eyes move.',
          'Use the metronome to keep a steady rhythm.',
        ],
        primaryLabel: 'Start Saccades',
        onPrimary: () => setState(() => _started = true),
      );
    }

    return _MinimalRepRestTrainer(
      title: widget.title,
      exerciseId: widget.exerciseId,
      level: widget.level,
      totalReps: 3,
      repSeconds: 30,
      restSeconds: 60,
      metronomeBpm: 60,
      forceMetronomeAudio: true,
      showMovingDot: true,
      ghostGuideType: _GhostGuideType.eye,
      centerLetter: null,
      centerLetterFontSize: 0,
      workOverlay: _SaccadesWorkPanel(exerciseId: widget.exerciseId, aKey: _aKey, bKey: _bKey),
      abAnchors: _abAnchors,
      showWorkTimer: false,
      restTipText: "Rest 1 minute. Sit down, take deep breaths, and stare at something that isn't moving.",
      progressionTrackKey: AppProgressionTracks.visual,
      progressionMaxLevel: 4,
      busyBackground: widget.exerciseId.contains('_busy'),
    );
  }
}

@immutable
class _ABAnchors {
  const _ABAnchors({required this.aGlobal, required this.bGlobal});
  final Offset aGlobal;
  final Offset bGlobal;
}

class _TrackingFlowScreen extends StatefulWidget {
  const _TrackingFlowScreen({required this.exerciseId, required this.title, this.level});
  final String exerciseId;
  final String title;
  final int? level;

  @override
  State<_TrackingFlowScreen> createState() => _TrackingFlowScreenState();
}

class _TrackingFlowScreenState extends State<_TrackingFlowScreen> {
  bool _started = false;

  @override
  Widget build(BuildContext context) {
    if (!_started) {
      return _InstructionScaffold(
        title: widget.title,
        header: const _TargetPanel(letter: 'A', fontSize: 40),
        bullets: const [
          'Keep your head still and track the moving letter with your eyes.',
          'Go at a steady pace. Blink normally.',
          'If symptoms rise by >4 points, stop and rest.',
        ],
        primaryLabel: 'Start Tracking',
        onPrimary: () => setState(() => _started = true),
      );
    }

    return _MinimalRepRestTrainer(
      title: widget.title,
      exerciseId: widget.exerciseId,
      totalReps: 3,
      // Start shorter; tracking can be more symptom-provoking early on.
      repSeconds: 15,
      restSeconds: 60,
      metronomeBpm: 0,
      forceMetronomeAudio: false,
      showMovingDot: false,
      centerLetter: null,
      centerLetterFontSize: 0,
      workOverlay: _MovingLetterPanel(patternKey: widget.exerciseId),
      showWorkTimer: true,
      restTipText: "Rest 1 minute. Sit down, take deep breaths, and stare at something that isn't moving.",
      progressionTrackKey: AppProgressionTracks.visual,
      progressionMaxLevel: 4,
      busyBackground: widget.exerciseId.contains('_busy'),
    );
  }
}

class _FourCardVisualFlowScreen extends StatefulWidget {
  const _FourCardVisualFlowScreen({required this.exerciseId, required this.title});
  final String exerciseId;
  final String title;

  @override
  State<_FourCardVisualFlowScreen> createState() => _FourCardVisualFlowScreenState();
}

class _FourCardVisualFlowScreenState extends State<_FourCardVisualFlowScreen> {
  bool _started = false;

  @override
  Widget build(BuildContext context) {
    if (!_started) {
      return _InstructionScaffold(
        title: widget.title,
        header: const _FourCardDemoPanel(),
        bullets: const [
          'Use four “targets” (top-left, top-right, bottom-left, bottom-right).',
          'Shift your eyes between targets to the beat. Keep your head steady.',
          'If symptoms rise by >4 points, stop and rest.',
        ],
        primaryLabel: 'Start 4-Card',
        onPrimary: () => setState(() => _started = true),
      );
    }

    return _MinimalRepRestTrainer(
      title: widget.title,
      exerciseId: widget.exerciseId,
      totalReps: 3,
      repSeconds: 30,
      restSeconds: 60,
      metronomeBpm: 60,
      forceMetronomeAudio: true,
      showMovingDot: false,
      centerLetter: null,
      centerLetterFontSize: 0,
      workOverlay: const _FourCardWorkPanel(showEyeGuide: false),
      showWorkTimer: false,
      restTipText: "Rest 1 minute. Sit down, take deep breaths, and stare at something that isn't moving.",
      progressionTrackKey: AppProgressionTracks.visual,
      progressionMaxLevel: 4,
      busyBackground: widget.exerciseId.contains('_busy'),
    );
  }
}

class _SaccadesDemoPanel extends StatelessWidget {
  const _SaccadesDemoPanel({required this.exerciseId});

  final String exerciseId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: 180,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.2)),
      ),
      child: _SaccadesWorkPanel(exerciseId: exerciseId),
    );
  }
}

class _SaccadesWorkPanel extends StatelessWidget {
  const _SaccadesWorkPanel({required this.exerciseId, this.aKey, this.bKey});

  final String exerciseId;
  final Key? aKey;
  final Key? bKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final isDiagonal = exerciseId.contains('diagonal');
    final isHorizontal = exerciseId.contains('horizontal');
    final isVertical = exerciseId.contains('vertical') || exerciseId.contains('up_down') || exerciseId.contains('up-down');

    Widget content = LayoutBuilder(
      builder: (context, c) {
        final aStyle = theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w900, fontSize: 54, fontFamily: 'Arial');
        final bStyle = theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w900, fontSize: 54, fontFamily: 'Arial');
        if (!isDiagonal) {
          if (isVertical) {
            // Vertical saccades: A top-center, B bottom-center. Letters stay upright.
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
              child: Column(
                children: [
                Align(alignment: Alignment.topCenter, child: Text('A', key: aKey, style: aStyle)),
                  const Spacer(),
                Align(alignment: Alignment.bottomCenter, child: Text('B', key: bKey, style: bStyle)),
                ],
              ),
            );
          }
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [Text('A', key: aKey, style: aStyle), Text('B', key: bKey, style: bStyle)],
            ),
          );
        }

        // Diagonal saccades: A bottom-left, B upper-right.
        return Stack(
          children: [
            Positioned(left: 18, bottom: 10, child: Text('A', key: aKey, style: aStyle)),
            Positioned(right: 18, top: 10, child: Text('B', key: bKey, style: bStyle)),
          ],
        );
      },
    );

    // Only horizontal saccades should “expect” landscape.
    // Vertical saccades must keep letters upright in portrait.
    return OrientationBuilder(
      builder: (context, orientation) {
        if (!isHorizontal) return content;
        if (orientation == Orientation.landscape) return content;
        return RotatedBox(quarterTurns: 1, child: content);
      },
    );
  }
}

class _MovingLetterPanel extends StatefulWidget {
  const _MovingLetterPanel({required this.patternKey});
  final String patternKey;

  @override
  State<_MovingLetterPanel> createState() => _MovingLetterPanelState();
}

class _MovingLetterPanelState extends State<_MovingLetterPanel> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  Path? _path;
  PathMetric? _metric;
  Size? _lastSize;

  @override
  void initState() {
    super.initState();
    // Smooth, constant-speed motion (path metric). Duration controls velocity.
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 5200))..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final h = c.maxHeight;

        // Rebuild path if size changes.
        void ensurePath() {
          final newSize = Size(w, h);
          if (_path != null && _lastSize == newSize) return;
          _lastSize = newSize;
          _path = null;
          _metric = null;

          final key = widget.patternKey;
          if (key.contains('circle')) {
            _path = Path()..addOval(Rect.fromCenter(center: Offset(w * 0.5, h * 0.5), width: w * 0.56, height: h * 0.44));
          } else if (key.contains('figure8')) {
            // Two-loop figure 8.
            final rX = w * 0.22;
            final rY = h * 0.18;
            final cx = w * 0.5;
            final cy = h * 0.5;
            _path = Path()
              ..moveTo(cx, cy)
              ..cubicTo(cx + rX, cy - rY, cx + rX, cy + rY, cx, cy)
              ..cubicTo(cx - rX, cy - rY, cx - rX, cy + rY, cx, cy);
          } else if (key.contains('sporadic')) {
            // Still deterministic but jerkier: use a polyline path.
            final rng = math.Random(777);
            final pts = List.generate(10, (_) => Offset(w * (0.12 + rng.nextDouble() * 0.76), h * (0.16 + rng.nextDouble() * 0.68)));
            _path = Path()..moveTo(pts.first.dx, pts.first.dy);
            for (final p in pts.skip(1)) {
              _path!.quadraticBezierTo(p.dx, p.dy, p.dx, p.dy);
            }
            _path!.close();
          } else {
            // Square.
            _path = Path()
              ..moveTo(w * 0.2, h * 0.2)
              ..lineTo(w * 0.8, h * 0.2)
              ..lineTo(w * 0.8, h * 0.8)
              ..lineTo(w * 0.2, h * 0.8)
              ..close();
          }

          final metrics = _path!.computeMetrics(forceClosed: true).toList(growable: false);
          _metric = metrics.isEmpty ? null : metrics.first;
        }

        ensurePath();
        return AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final m = _metric;
            final length = m?.length ?? 1.0;
            final offset = (_c.value * length) % length;
            final tangent = m?.getTangentForOffset(offset);
            final pos = tangent?.position ?? Offset(w * 0.5, h * 0.5);

            return Stack(
              children: [
                Positioned(
                  left: pos.dx - 18,
                  top: pos.dy - 18,
                  child: Text(
                    'A',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                      fontSize: 42,
                      fontFamily: 'Arial',
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _FourCardDemoPanel extends StatelessWidget {
  const _FourCardDemoPanel();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: 200,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.2)),
      ),
      child: const _FourCardWorkPanel(showEyeGuide: false),
    );
  }
}

class _FourCardWorkPanel extends StatelessWidget {
  const _FourCardWorkPanel({this.currentLetter, required this.showEyeGuide});

  final String? currentLetter;
  final bool showEyeGuide;

  Alignment _alignmentForLetter(String letter) {
    switch (letter) {
      case 'A':
        return Alignment.topLeft;
      case 'B':
        return Alignment.topRight;
      case 'C':
        // Requested: swap C and D locations.
        return Alignment.bottomRight;
      case 'D':
      default:
        return Alignment.bottomLeft;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900, fontSize: 34, fontFamily: 'Arial');
    // Push targets into the furthest corners (minimal padding) and fill the available panel.
    const pad = 2.0;
    final letters = Padding(
      padding: const EdgeInsets.all(pad),
      child: Stack(
        children: [
          Align(alignment: Alignment.topLeft, child: Text('A', style: style)),
          Align(alignment: Alignment.topRight, child: Text('B', style: style)),
          Align(alignment: Alignment.bottomLeft, child: Text('D', style: style)),
          Align(alignment: Alignment.bottomRight, child: Text('C', style: style)),
        ],
      ),
    );

    if (!showEyeGuide || currentLetter == null) return letters;

    return Stack(
      children: [
        Positioned.fill(child: letters),
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.all(pad),
            child: AnimatedAlign(
              alignment: _alignmentForLetter(currentLetter!),
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeInOut,
              child: _EyeGuide(color: Colors.lightBlueAccent.withValues(alpha: 0.92), size: 76),
            ),
          ),
        ),
      ],
    );
  }
}

class _FourCardLandscapePanel extends StatelessWidget {
  const _FourCardLandscapePanel({this.currentLetter, required this.showEyeGuide});

  final String? currentLetter;
  final bool showEyeGuide;

  @override
  Widget build(BuildContext context) {
    final isPortrait = MediaQuery.orientationOf(context) == Orientation.portrait;
    final panel = Container(
      // Allow full width so corners are truly far apart.
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.18)),
      ),
      child: AspectRatio(aspectRatio: 16 / 9, child: _FourCardWorkPanel(currentLetter: currentLetter, showEyeGuide: showEyeGuide)),
    );

    // If the user doesn't rotate their phone, the letters appear sideways (intentional cue).
    // Requested: rotate phone clockwise to landscape, so portrait should look "wrong" in the opposite direction.
    return isPortrait ? RotatedBox(quarterTurns: 3, child: panel) : panel;
  }
}

class _FourCardVorFlowScreen extends StatefulWidget {
  const _FourCardVorFlowScreen({required this.exerciseId, required this.title, this.level});
  final String exerciseId;
  final String title;
  final int? level;

  @override
  State<_FourCardVorFlowScreen> createState() => _FourCardVorFlowScreenState();
}

class _FourCardVorFlowScreenState extends State<_FourCardVorFlowScreen> {
  bool _started = false;
  late final FlutterTts _tts;
  final math.Random _rng = math.Random();
  String _lastLetter = '';
  String? _currentLetter;
  int _callCount = 0;

  int get _level => widget.level ?? parseExerciseLevel(widget.exerciseId);

  int get _promptBpm {
    // Voice prompt tempo (not a metronome). Starts slower, then builds.
    // Requested: start slower (~40-50) and increase in smaller steps (5-10 bpm).
    if (_level <= 1) return 45;
    if (_level == 2) return 50;
    if (_level == 3) return 55;
    if (_level == 4) return 60;
    return 65;
  }

  @override
  void initState() {
    super.initState();
    _tts = FlutterTts();
    unawaited(_configureTts());
  }

  Future<void> _configureTts() async {
    try {
      await _tts.awaitSpeakCompletion(true);
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.50);
      await _tts.setPitch(1.0);
      await _tts.setVolume(1.0);

      // Try to ensure audio is routed even if the iOS silent switch is on.
      // (Users are still instructed to turn silent off, but this improves reliability.)
      try {
        await _tts.setIosAudioCategory(
          IosTextToSpeechAudioCategory.playback,
          [IosTextToSpeechAudioCategoryOptions.mixWithOthers],
        );
      } catch (_) {}
    } catch (e) {
      debugPrint('TTS config failed: $e');
    }
  }

  @override
  void dispose() {
    try {
      unawaited(_tts.stop());
    } catch (_) {}
    super.dispose();
  }

  String _nextLetter() {
    // Requested: random callouts (not a repeating fixed pattern), with no immediate repeats.
    const letters = ['A', 'B', 'C', 'D'];
    String pick = letters[_rng.nextInt(letters.length)];
    while (pick == _lastLetter && letters.length > 1) {
      pick = letters[_rng.nextInt(letters.length)];
    }
    _lastLetter = pick;
    return pick;
  }

  Future<void> _speakLetter() async {
    final letter = _nextLetter();
    setState(() {
      _currentLetter = letter;
      _callCount++;
    });
    try {
      if (kIsWeb) {
        // Dreamflow preview runs on web; flutter_tts may be a no-op there.
        final u = web.SpeechSynthesisUtterance(letter)
          ..lang = 'en-US'
          ..rate = 0.95
          ..pitch = 1.0
          ..volume = 1.0;
        web.window.speechSynthesis.cancel();
        web.window.speechSynthesis.speak(u);
      } else {
        // On some platforms, awaiting completion can stall if the engine can't start.
        // We prefer "fire and forget" but still try to stop prior speech.
        await _tts.stop();
        final result = await _tts.speak(letter);
        debugPrint('TTS speak result: $result');
      }
    } catch (e) {
      debugPrint('TTS speak failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBusyBackground = widget.exerciseId.contains('_busy');
    if (!_started) {
      return _InstructionScaffold(
        title: widget.title,
        header: const _FourCardLandscapePanel(showEyeGuide: true),
        bullets: const [
          'Turn your phone sideways (landscape / “hot dog”) by rotating clockwise.',
          'Turn your phone off silent so you can hear the voice prompts.',
          'Keep your head moving to keep the letters clear while your eyes jump to the called-out letter.',
          'You will hear A / B / C / D. Snap your eyes to that corner, then return to the next cue.',
          'Start slow and precise; speed and randomness increase with level.',
          'If symptoms rise by >4 points, stop and rest.',
        ],
        primaryLabel: 'Start 4 Card VOR',
        onPrimary: () => setState(() => _started = true),
      );
    }

    return _MinimalRepRestTrainer(
      title: widget.title,
      exerciseId: widget.exerciseId,
      totalReps: 3,
      repSeconds: 30,
      restSeconds: 60,
      // Use the internal beat engine as a voice-prompt timer (no click).
      metronomeBpm: _promptBpm,
      forceMetronomeAudio: false,
      showMovingDot: false,
      centerLetter: null,
      centerLetterFontSize: 54,
      showWorkTimer: false,
      restTipText: "Rest 1 minute. Sit down, take deep breaths, and stare at something that isn't moving.",
      progressionTrackKey: AppProgressionTracks.visual,
      progressionMaxLevel: 4,
      busyBackground: isBusyBackground,
      workOverlay: _FourCardLandscapePanel(
        currentLetter: _currentLetter,
        showEyeGuide: _callCount <= 3,
      ),
      onBeat: (_) => _speakLetter(),
    );
  }
}

class _VorX1FlowScreen extends StatefulWidget {
  const _VorX1FlowScreen({required this.exerciseId, required this.title, this.level});
  final String exerciseId;
  final String title;
  final int? level;

  @override
  State<_VorX1FlowScreen> createState() => _VorX1FlowScreenState();
}

class _VorX1FlowScreenState extends State<_VorX1FlowScreen> {
  bool _started = false;

  int get _level => widget.level ?? parseExerciseLevel(widget.exerciseId);

  int get _bpm {
    // Initial progression: level 1 = 60 bpm, level 2 = 75 bpm.
    // Higher levels are placeholders for now but remain usable in-app.
    if (_level == 2) return 75;
    return 60;
  }

  String _headCue() {
    final id = widget.exerciseId;
    final isDiagonal = id.contains('diagonal') || id.contains('diag');
    final isVertical = id.contains('vertical') || id.contains('up_down') || id.contains('up-down');
    if (isDiagonal) return 'Turn your head diagonally to the beat (upper-left → lower-right, then upper-right → lower-left).';
    if (isVertical) return 'Turn your head up-and-down to the beat (like “yes”).';
    return 'Turn your head side-to-side to the beat (like “no”).';
  }

  @override
  Widget build(BuildContext context) {
    final isBusyBackground = widget.exerciseId.contains('_busy');
    if (!_started) {
      return _InstructionScaffold(
        title: widget.title,
        header: _VorX1DemoPanel(exerciseId: widget.exerciseId),
        bullets: [
          'Sit or stand tall. Hold your phone at arm’s length.',
          'Keep your eyes on the letter in the middle.',
          _headCue(),
          'If symptoms rise by >4 points, stop and rest.',
        ],
        primaryLabel: 'Start VOR x1',
        onPrimary: () => setState(() => _started = true),
      );
    }

    return _MinimalRepRestTrainer(
      title: widget.title,
      exerciseId: widget.exerciseId,
      totalReps: 3,
      repSeconds: 30,
      restSeconds: 60,
      metronomeBpm: _bpm,
      forceMetronomeAudio: true,
      showMovingDot: true,
      centerLetter: 'A',
      centerLetterFontSize: 54,
      showWorkTimer: false,
      restTipText: "Rest 1 minute. Sit down, take deep breaths, and stare at something that isn't moving.",
      progressionTrackKey: AppProgressionTracks.vestibular,
      progressionMaxLevel: 4,
      busyBackground: isBusyBackground,
    );
  }
}

class _VorX2FlowScreen extends StatefulWidget {
  const _VorX2FlowScreen({required this.exerciseId, required this.title, this.level});
  final String exerciseId;
  final String title;
  final int? level;

  @override
  State<_VorX2FlowScreen> createState() => _VorX2FlowScreenState();
}

class _VorX2FlowScreenState extends State<_VorX2FlowScreen> {
  bool _started = false;

  int get _level => widget.level ?? parseExerciseLevel(widget.exerciseId);

  int get _bpm {
    // This drill must start very slow to keep it precise.
    if (_level == 2) return 40;
    return 30;
  }

  String _headCue() {
    final id = widget.exerciseId;
    final isDiagonal = id.contains('diagonal') || id.contains('diag');
    final isVertical = id.contains('vertical') || id.contains('up_down') || id.contains('up-down');
    if (isDiagonal) return 'Move your head diagonally to the beat (upper-left → lower-right, then upper-right → lower-left).';
    if (isVertical) return 'Move your head up-and-down to the beat (like “yes”).';
    return 'Move your head side-to-side to the beat (like “no”).';
  }

  String _handCue() {
    final id = widget.exerciseId;
    final isDiagonal = id.contains('diagonal') || id.contains('diag');
    final isVertical = id.contains('vertical') || id.contains('up_down') || id.contains('up-down');
    if (isDiagonal) return 'At the same time, move your phone/hand diagonally in the opposite direction.';
    if (isVertical) return 'At the same time, move your phone/hand up-and-down in the opposite direction.';
    return 'At the same time, move your phone/hand side-to-side in the opposite direction.';
  }

  @override
  Widget build(BuildContext context) {
    final isBusyBackground = widget.exerciseId.contains('_busy');
    if (!_started) {
      return _InstructionScaffold(
        title: widget.title,
        header: _VorX1DemoPanel(exerciseId: widget.exerciseId),
        bullets: [
          'Sit or stand tall. Hold your phone at arm’s length.',
          'Keep your eyes on the center letter.',
          _headCue(),
          _handCue(),
          'If symptoms rise by >4 points, stop and rest.',
        ],
        primaryLabel: 'Start VOR x2',
        onPrimary: () => setState(() => _started = true),
      );
    }

    return _MinimalRepRestTrainer(
      title: widget.title,
      exerciseId: widget.exerciseId,
      totalReps: 3,
      repSeconds: 30,
      restSeconds: 60,
      metronomeBpm: _bpm,
      forceMetronomeAudio: true,
      showMovingDot: true,
      centerLetter: 'A',
      centerLetterFontSize: 54,
      showWorkTimer: false,
      restTipText: "Rest 1 minute. Sit down, take deep breaths, and stare at something that isn't moving.",
      progressionTrackKey: AppProgressionTracks.vestibular,
      progressionMaxLevel: 4,
      busyBackground: isBusyBackground,
      bottomGuideMode: _BottomGuideMode.vorX2Dual,
    );
  }
}

class _ActiveEyeHeadFlowScreen extends StatefulWidget {
  const _ActiveEyeHeadFlowScreen({required this.exerciseId, required this.title, this.level});
  final String exerciseId;
  final String title;
  final int? level;

  @override
  State<_ActiveEyeHeadFlowScreen> createState() => _ActiveEyeHeadFlowScreenState();
}

class _ActiveEyeHeadFlowScreenState extends State<_ActiveEyeHeadFlowScreen> {
  bool _started = false;
  bool _rotateTipShown = false;

  // Instrumentation-only: captures the last observed landscape gate result.
  bool? _lastLandscapeGateSucceeded;
  int? _lastLandscapeGateElapsedMs;

  Future<void> _waitForLandscapeLayout({Duration timeout = const Duration(seconds: 2)}) async {
    if (!mounted) return;
    final sw = Stopwatch()..start();
    while (mounted && sw.elapsed < timeout) {
      // Wait for a frame so MediaQuery/constraints can reflect any orientation change.
      await Future<void>.delayed(Duration.zero);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final size = MediaQuery.sizeOf(context);
      final isLandscape = size.width > size.height;
      if (isLandscape) {
        _lastLandscapeGateSucceeded = true;
        _lastLandscapeGateElapsedMs = sw.elapsedMilliseconds;
        return;
      }
    }
    _lastLandscapeGateSucceeded = false;
    _lastLandscapeGateElapsedMs = sw.elapsedMilliseconds;
    debugPrint('Landscape layout gate timed out; proceeding anyway.');
  }

  @override
  void dispose() {
    // Ensure we always restore default orientation behavior when leaving this exercise.
    _restoreDefaultOrientations();
    super.dispose();
  }

  Future<void> _restoreDefaultOrientations() async {
    try {
      await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    } catch (e) {
      debugPrint('Failed to restore orientations: $e');
    }
  }

  Future<void> _lockLandscapeOrientations() async {
    try {
      await SystemChrome.setPreferredOrientations(const [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    } catch (e) {
      debugPrint('Failed to lock landscape orientations: $e');
    }
  }

  Future<void> _showRotatePhonePopup() async {
    if (!mounted) return;
    try {
      // Reuse the app's existing lightweight popup style (same pattern as the rest tip).
      // IMPORTANT: Await the dialog route so it can't be bypassed by subsequent state changes.
      await showGeneralDialog<void>(
        context: context,
        barrierDismissible: false,
        barrierLabel: 'rotate_phone_tip',
        barrierColor: Colors.black.withValues(alpha: 0.25),
        transitionDuration: const Duration(milliseconds: 150),
        pageBuilder: (context, __, ___) {
          final theme = Theme.of(context);
          return Center(
            child: Material(
              color: Colors.transparent,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                  border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.15)),
                ),
                child: Text('Rotate your phone horizontally.', style: theme.textTheme.bodyMedium, textAlign: TextAlign.center),
              ),
            ),
          );
        },
        transitionBuilder: (context, anim, __, child) => FadeTransition(opacity: anim, child: child),
      );
    } catch (e) {
      debugPrint('Rotate phone popup failed: $e');
    }
  }

  Future<void> _startHorizontalWithTipAndLandscape() async {
    if (_started) return;
    if (_rotateTipShown) {
      // If we've already shown the tip, just ensure landscape is locked and start.
      await _lockLandscapeOrientations();
      await _waitForLandscapeLayout();
      final size = MediaQuery.sizeOf(context);
      final orientation = MediaQuery.orientationOf(context);
      debugPrint(
        'LANDSCAPE_START_GATE time=${DateTime.now().toIso8601String()} size=$size orientation=$orientation result=${_lastLandscapeGateSucceeded == true ? 'success' : 'timeout'} elapsedMs=${_lastLandscapeGateElapsedMs ?? -1}',
      );
      if (mounted) setState(() => _started = true);
      return;
    }

    _rotateTipShown = true;
    // Show the popup once at the start.
    unawaited(_autoDismissRotateTip());
    await _showRotatePhonePopup();

    // Enter landscape for the exercise.
    await _lockLandscapeOrientations();
    // Ensure the trainer/ghost guide are created only after true landscape constraints exist.
    await _waitForLandscapeLayout();
    if (!mounted) return;
    final size = MediaQuery.sizeOf(context);
    final orientation = MediaQuery.orientationOf(context);
    debugPrint(
      'LANDSCAPE_START_GATE time=${DateTime.now().toIso8601String()} size=$size orientation=$orientation result=${_lastLandscapeGateSucceeded == true ? 'success' : 'timeout'} elapsedMs=${_lastLandscapeGateElapsedMs ?? -1}',
    );
    setState(() => _started = true);
  }

  Future<void> _autoDismissRotateTip() async {
    // Show long enough for the user to actually rotate on physical devices.
    await Future<void>.delayed(const Duration(seconds: 5));
    if (!mounted) return;
    try {
      final nav = Navigator.of(context, rootNavigator: true);
      if (nav.canPop()) nav.pop();
    } catch (e) {
      debugPrint('Failed to dismiss rotate tip: $e');
    }
  }

  int get _level => parseExerciseLevel(widget.exerciseId);

  int get _bpm {
    if (_level == 2) return 75;
    return 60;
  }

  @override
  Widget build(BuildContext context) {
    final isBusyBackground = widget.exerciseId.contains('_busy');
    final isHorizontal = widget.exerciseId.contains('horizontal');
    if (!_started) {
      return _InstructionScaffold(
        title: widget.title,
        header: _ActiveEyeHeadDemoPanel(exerciseId: widget.exerciseId),
        bullets: [
          if (!isHorizontal) 'Turn your phone sideways (landscape / “hot dog”) by rotating clockwise.',
          'Turn your phone off silent so you can hear audio cues if enabled.',
          'Look with your eyes from A → B while keeping your head still.',
          'Then let your head follow to catch up (eyes stay on the target).',
          'Repeat to the beat. Keep it smooth, not fast.',
          'If symptoms rise by >4 points, stop and rest.',
        ],
        primaryLabel: 'Start Active Eye-Head',
        onPrimary: () {
          if (isHorizontal) {
            unawaited(_startHorizontalWithTipAndLandscape());
            return;
          }
          setState(() => _started = true);
        },
      );
    }

    return _MinimalRepRestTrainer(
      title: widget.title,
      exerciseId: widget.exerciseId,
      totalReps: 3,
      repSeconds: 30,
      restSeconds: 60,
      // Timing only (no metronome click): the guide itself paces the movement.
      metronomeBpm: _bpm,
      forceMetronomeAudio: false,
      showMovingDot: true,
      centerLetter: null,
      centerLetterFontSize: 54,
      showWorkTimer: false,
      restTipText: "Rest 1 minute. Sit down, take deep breaths, and stare at something that isn't moving.",
      progressionTrackKey: AppProgressionTracks.vestibular,
      progressionMaxLevel: 4,
      busyBackground: isBusyBackground,
      bottomGuideMode: _BottomGuideMode.activeEyeHead,
      // Horizontal Active Eye–Head renders A/B inside the ghost guide coordinate space
      // so the visible labels match the cached endpoints.
      workOverlay: isHorizontal ? null : const _ClockwiseLandscapePanel(child: _ABTargetsPanel()),
      ghostGuideType: _GhostGuideType.eye,
    );
  }
}

class _ClockwiseLandscapePanel extends StatelessWidget {
  const _ClockwiseLandscapePanel({required this.child});
  final Widget child;

  // TEMP instrumentation (NO behavior changes): detect whether we are visually rotating
  // a portrait layout instead of receiving true landscape constraints.
  static bool _didLog = false;

  @override
  Widget build(BuildContext context) {
    final mqSize = MediaQuery.sizeOf(context);
    final orientation = MediaQuery.orientationOf(context);
    final isPortrait = orientation == Orientation.portrait;
    // Clockwise rotation cue: portrait appears rotated "wrong".
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!_didLog) {
          _didLog = true;
          debugPrint(
            'LANDSCAPE_PANEL_BUILD widget=_ClockwiseLandscapePanel time=${DateTime.now().toIso8601String()} rotationApplied=${isPortrait ? 'RotatedBox(quarterTurns:3)' : 'none'} '
            'constraintsW=${constraints.maxWidth.toStringAsFixed(1)} constraintsH=${constraints.maxHeight.toStringAsFixed(1)} '
            'mqSize=$mqSize orientation=$orientation',
          );
        }
        return isPortrait ? RotatedBox(quarterTurns: 3, child: child) : child;
      },
    );
  }
}

class _ABTargetsPanel extends StatelessWidget {
  const _ABTargetsPanel();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w900, fontFamily: 'Arial');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('A', style: style),
          Text('B', style: style),
        ],
      ),
    );
  }
}

class _ActiveEyeHeadDemoPanel extends StatefulWidget {
  const _ActiveEyeHeadDemoPanel({required this.exerciseId});

  final String exerciseId;

  @override
  State<_ActiveEyeHeadDemoPanel> createState() => _ActiveEyeHeadDemoPanelState();
}

class _ActiveEyeHeadDemoPanelState extends State<_ActiveEyeHeadDemoPanel> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ghost = Colors.lightBlueAccent.withValues(alpha: 0.90);
    final isVertical = widget.exerciseId.contains('vertical');
    final isDiagonal = widget.exerciseId.contains('diagonal');

    // Default to horizontal if the id isn't explicit.
    final axis = isVertical
        ? _DemoAxis.vertical
        : (isDiagonal ? _DemoAxis.diagonal : _DemoAxis.horizontal);

    return Container(
      constraints: const BoxConstraints(minHeight: 190),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.2)),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Turn phone sideways (landscape)', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          _ActiveEyeHeadMiniPreview(axis: axis, ghostColor: ghost),
        ],
      ),
    );
  }
}

enum _DemoAxis { horizontal, vertical, diagonal }

class _ActiveEyeHeadMiniPreview extends StatelessWidget {
  const _ActiveEyeHeadMiniPreview({required this.axis, required this.ghostColor});

  final _DemoAxis axis;
  final Color ghostColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900, fontFamily: 'Arial');
    return SizedBox(
      height: 120,
      child: LayoutBuilder(
        builder: (context, c) {
          const inset = 12.0;
          final leftX = inset;
          final rightX = c.maxWidth - inset;
          final topY = inset;
          final bottomY = c.maxHeight - inset;

          Offset a;
          Offset b;

          switch (axis) {
            case _DemoAxis.vertical:
              a = Offset(c.maxWidth / 2, topY);
              b = Offset(c.maxWidth / 2, bottomY);
              break;
            case _DemoAxis.diagonal:
              a = Offset(leftX, topY);
              b = Offset(rightX, bottomY);
              break;
            case _DemoAxis.horizontal:
              a = Offset(leftX, bottomY);
              b = Offset(rightX, bottomY);
              break;
          }

          return Stack(
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.14)),
                  ),
                ),
              ),
              Positioned(
                left: a.dx - 8,
                top: a.dy - 18,
                child: Text('A', style: labelStyle),
              ),
              Positioned(
                left: b.dx - 8,
                top: b.dy - 18,
                child: Text('B', style: labelStyle),
              ),
              _MiniGhostEye(
                a: a,
                b: b,
                color: ghostColor,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MiniGhostEye extends StatefulWidget {
  const _MiniGhostEye({required this.a, required this.b, required this.color});

  final Offset a;
  final Offset b;
  final Color color;

  @override
  State<_MiniGhostEye> createState() => _MiniGhostEyeState();
}

class _MiniGhostEyeState extends State<_MiniGhostEye> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = Curves.easeInOutSine.transform(_c.value);
        final p = Offset.lerp(widget.a, widget.b, t)!;
        return Positioned(
          left: p.dx - 12,
          top: p.dy - 12,
          child: Icon(Icons.remove_red_eye_rounded, size: 24, color: widget.color.withValues(alpha: 0.85)),
        );
      },
    );
  }
}

class _TandemStanceFlowScreen extends StatefulWidget {
  const _TandemStanceFlowScreen({required this.exerciseId, required this.title});
  final String exerciseId;
  final String title;

  @override
  State<_TandemStanceFlowScreen> createState() => _TandemStanceFlowScreenState();
}

class _TandemStanceFlowScreenState extends State<_TandemStanceFlowScreen> {
  bool _started = false;

  static const _tandemImage = 'assets/images/balance_exercise_tandem_stance_illustration_blue_1774819367684.jpg';

  @override
  Widget build(BuildContext context) {
    final seconds = context.read<AppState>().userProfile.balanceHoldSeconds;

    if (!_started) {
      return _InstructionScaffold(
        title: widget.title,
        header: const _TandemSetupPanel(),
        bullets: const [
          'Stand in a corner or near a wall for safety.',
          'Bring your feet together (touching).',
          'Arms crossed over your chest. Chair in front if needed.',
          'Hold still and breathe slowly.',
        ],
        primaryLabel: 'Start Balance',
        onPrimary: () => setState(() => _started = true),
      );
    }

    return _MinimalRepRestTrainer(
      title: widget.title,
      exerciseId: widget.exerciseId,
      totalReps: 3,
      repSeconds: seconds,
      restSeconds: 60,
      metronomeBpm: 0,
      forceMetronomeAudio: false,
      showMovingDot: false,
      centerLetter: null,
      centerLetterFontSize: 18,
      showWorkTimer: true,
      restTipText: "Rest 1 minute. Sit down, take deep breaths, and stare at something that isn't moving.",
      progressionTrackKey: AppProgressionTracks.balance,
      progressionMaxLevel: 6,
      workOverlay: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.xl),
            child: Image.asset(_tandemImage, height: 220, width: double.infinity, fit: BoxFit.cover),
          ),
          const SizedBox(height: 14),
          AspectRatio(
            aspectRatio: 2.2,
            child: CustomPaint(painter: _FootprintPainter(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.24), mode: _FootprintMode.feetTogether)),
          ),
          const SizedBox(height: 8),
          Text('Hold still. Feet together. Arms crossed.', textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _InstructionScaffold extends StatelessWidget {
  const _InstructionScaffold({
    required this.title,
    required this.header,
    required this.bullets,
    required this.primaryLabel,
    required this.onPrimary,
  });

  final String title;
  final Widget header;
  final List<String> bullets;
  final String primaryLabel;
  final VoidCallback onPrimary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: ListView(
          padding: AppSpacing.paddingXl,
          children: [
            header,
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(AppRadius.xl),
                border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('How this works', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  for (final b in bullets)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('• ', style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.primary)),
                          Expanded(child: Text(b, style: theme.textTheme.bodyMedium)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 56,
              child: FilledButton(
                onPressed: onPrimary,
                style: FilledButton.styleFrom(
                  backgroundColor: theme.colorScheme.primary,
                  foregroundColor: theme.colorScheme.onPrimary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
                ),
                child: Text(primaryLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MinimalRepRestTrainer extends StatefulWidget {
  const _MinimalRepRestTrainer({
    required this.title,
    required this.exerciseId,
    this.level,
    required this.totalReps,
    required this.repSeconds,
    required this.restSeconds,
    required this.metronomeBpm,
    required this.forceMetronomeAudio,
    required this.showMovingDot,
    required this.centerLetter,
    required this.centerLetterFontSize,
    required this.showWorkTimer,
    required this.restTipText,
    this.workOverlay,
    this.abAnchors,
    this.progressionTrackKey,
    this.progressionMaxLevel,
    this.busyBackground = false,
    this.ghostGuideType = _GhostGuideType.head,
    this.bottomGuideMode,
    this.onBeat,
  });

  final String title;
  final String exerciseId;
  /// Display/progression level passed by routing. Do NOT infer from exerciseId.
  ///
  /// Many exerciseIds do not end with "_N", so `parseExerciseLevel(exerciseId)` would
  /// incorrectly return 1, breaking level-specific cue logic.
  final int? level;
  final int totalReps;
  final int repSeconds;
  final int restSeconds;
  final int metronomeBpm;
  final bool forceMetronomeAudio;
  final bool showMovingDot;
  final String? centerLetter;
  final double centerLetterFontSize;
  final bool showWorkTimer;
  final String restTipText;
  final Widget? workOverlay;
  /// Optional A/B anchor centers (global coordinates) used by Saccades ghost-eye overlay.
  final ValueListenable<_ABAnchors?>? abAnchors;
  /// Called at the start of each beat (same moment as the metronome click / direction change).
  final void Function(int beatCount)? onBeat;
  final bool busyBackground;
  final _GhostGuideType ghostGuideType;

  /// Optional override for specialized vestibular/visual cues.
  final _BottomGuideMode? bottomGuideMode;

  /// Optional progression tracking.
  final String? progressionTrackKey;
  final int? progressionMaxLevel;

  @override
  State<_MinimalRepRestTrainer> createState() => _MinimalRepRestTrainerState();
}

class _MinimalRepRestTrainerState extends State<_MinimalRepRestTrainer> with SingleTickerProviderStateMixin {
  Timer? _workTimer;
  Timer? _restTimer;
  Timer? _beatTimer;
  int _rep = 1;
  bool _isWorking = true;
  bool _running = true;
  int _remaining = 0;

  int _baselineScoreBeforeRep = 0;
  int _currentMetronomeBpm = 0;

  bool _hadSymptomSpike = false;
  int? _lastDelta;

  bool _metronomeMuted = false;


  late final AnimationController _beatController;
  bool _continuousBeatForGhostGuide = false;
  void Function(AnimationStatus status)? _beatStatusListener;
  bool _beatFlip = false;
  int _beatCount = 0;
  bool _dotVisible = true;

  // TEMP instrumentation (NO behavior changes): detect beat scheduling jitter.
  DateTime? _lastTickAt;

  // TEMP instrumentation (NO behavior changes). Remove after diagnosing rep skip.
  String _ts() => DateTime.now().toIso8601String();
  void _logRep(String message) => debugPrint('[REP_LOG] $message');

  void _setDotVisible(bool value, {required String reason, int? scheduledRep}) {
    final old = _dotVisible;
    if (old == value) return;
    _logRep('DOT_VISIBLE_CHANGE time=${_ts()} rep=$_rep scheduledRep=${scheduledRep ?? '-'} reason=$reason old=$old new=$value');
    setState(() => _dotVisible = value);
  }

  // For diagonal variants, we want equal variance between:
  // - low-left -> high-right
  // - high-left -> low-right
  // Keep it stable for the duration of a rep.
  bool _diagonalLowLeftHighRight = true;

  // For non-saccade diagonal drills (e.g., diagonal gaze stabilization), alternate diagonals each rep:
  // rep 1: UL->LR
  // rep 2: UR->LL
  // rep 3: UL->LR
  bool _diagonalSwapCorners = false;

  bool get _audioEnabled => context.read<AppState>().userProfile.audioCuesEnabled;

  // Metronome pacing should be audible whenever the exercise uses BPM pacing,
  // regardless of the general "audio cues" preference (users explicitly rely on it).
  bool get _metronomeAudioEnabled => widget.metronomeBpm > 0 && !_metronomeMuted;

  @override
  void initState() {
    super.initState();
    // 4-card VOR uses spoken prompts, not audible metronome clicks.
    if (widget.exerciseId.contains('four_card_vor')) {
      _metronomeMuted = true;
    }
    // Active Eye-Head is paced visually; no metronome click.
    if (widget.exerciseId.contains('active_eye_head')) {
      _metronomeMuted = true;
    }
    _remaining = widget.repSeconds;
    // Keep BPM pacing predictable and symptom-friendly.
    // We intentionally do NOT persist or auto-escalate BPM based on past performance.
    // Within a single session, we only increase by +5 bpm per rep.
    _currentMetronomeBpm = widget.metronomeBpm;
    _beatController = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));
    _syncBeatToBpm();

    // Targeted stability fix:
    // Gaze Stabilization L5 (horizontal) should show a smooth, continuous ghost-hand cue.
    // Using `forward(from: 0)` every beat can create visible jumps on some platforms when
    // ticks arrive early/late. For this one level, run a continuous ping-pong controller.
    final id = widget.exerciseId;
    final isGazeStabilization = id.startsWith('ex_vis_gaze_stabilization_');
    final level = widget.level ?? parseExerciseLevel(id);
    final isHorizontal = id.contains('horizontal');
    _continuousBeatForGhostGuide = isGazeStabilization && level == 5 && isHorizontal;
    WidgetsBinding.instance.addPostFrameCallback((_) => _startWork());
  }

  @override
  void dispose() {
    _workTimer?.cancel();
    _restTimer?.cancel();
    _beatTimer?.cancel();
    if (_beatStatusListener != null) _beatController.removeStatusListener(_beatStatusListener!);
    _beatController.dispose();
    super.dispose();
  }

  void _syncBeatToBpm() {
    final bpm = _currentMetronomeBpm;
    final intervalMs = bpm > 0 ? (60000 / bpm).round().clamp(250, 2000) : 1000;
    _beatController.duration = Duration(milliseconds: intervalMs);
  }

  void _playDing() {
    if (_audioEnabled) SystemSound.play(SystemSoundType.alert);
  }

  void _startBeat() {
    // Single source of truth for timing:
    // - visual guide animation
    // - metronome click (if enabled)
    _logRep(
      'START_BEAT_ENTER time=${_ts()} rep=$_rep beatTimerExisted=${_beatTimer != null} '
      'beatFlip=$_beatFlip beatCount=$_beatCount dotVisible=$_dotVisible '
      'bpm=$_currentMetronomeBpm controllerDurationMs=${_beatController.duration?.inMilliseconds ?? -1}',
    );
    _beatTimer?.cancel();
    _syncBeatToBpm();
    final bpm = _currentMetronomeBpm;
    if (bpm <= 0) {
      // No bpm pacing: keep the controller idle.
      _beatController.stop();
      _beatController.value = 0;
      return;
    }

    final intervalMs = (60000 / bpm).round().clamp(250, 2000);
    final syncedDurationMs = _beatController.duration?.inMilliseconds ?? -1;
    _logRep('START_BEAT_CONFIG time=${_ts()} rep=$_rep bpm=$bpm intervalMs=$intervalMs controllerDurationMs=$syncedDurationMs');

    // Special-case: continuous controller for smooth ghost-hand cue (Gaze Stabilization L5 horizontal).
    if (_continuousBeatForGhostGuide) {
      _beatTimer?.cancel();
      _beatTimer = null;
      _beatController.stop();
      _beatController.duration = Duration(milliseconds: intervalMs);

      // Drive metronome click from controller endpoints so it stays perfectly in sync.
      // IMPORTANT: avoid setState at endpoints for the continuous ghost-hand cue.
      // Rebuilding exactly at the completion boundary can produce a visible early “redirect”
      // on some platforms (second/third swipe) if geometry is recomputed mid-frame.
      _beatStatusListener ??= (status) {
        if (!_isWorking || !_running) return;
        if (status != AnimationStatus.completed && status != AnimationStatus.dismissed) return;
        if (!mounted) return;
        _beatFlip = !_beatFlip;
        _beatCount += 1;
        if (_metronomeAudioEnabled) {
          unawaited(_MetronomeSound.instance.playClick(volume: 1.0));
        }
        try {
          widget.onBeat?.call(_beatCount);
        } catch (e) {
          debugPrint('onBeat callback failed: $e');
        }
      };
      _beatController.removeStatusListener(_beatStatusListener!);
      _beatController.addStatusListener(_beatStatusListener!);

      // Start at the edge deterministically before the first visible frame.
      if (_metronomeAudioEnabled) {
        unawaited(_MetronomeSound.instance.playClick(volume: 1.0));
      }
      _beatController.value = 0.0;
      _beatController.repeat(reverse: true);
      return;
    }

    void tick({required String source}) {
      if (!_isWorking || !_running) return;
      final now = DateTime.now();
      final msSinceLastTick = _lastTickAt == null ? -1 : now.difference(_lastTickAt!).inMilliseconds;
      _lastTickAt = now;

      final beforeFlip = _beatFlip;
      final beforeCount = _beatCount;
      final controllerValueBefore = _beatController.value;
      final controllerWasAnimating = _beatController.isAnimating;
      final controllerDurationMs = _beatController.duration?.inMilliseconds ?? -1;

      // IMPORTANT: `beatFlip` and `beatCount` are fed into the ghost guide overlay via widget
      // props. Without a rebuild, the overlay would keep stale beat state across ticks (and at
      // rep boundaries), which is exactly the kind of one-frame “wrong side” flash we’re
      // chasing. Rebuild once per beat (not per frame) to keep UI state synchronized.
      if (mounted) {
        setState(() {
          _beatFlip = !_beatFlip;
          _beatCount += 1;
        });
      } else {
        _beatFlip = !_beatFlip;
        _beatCount += 1;
      }

      _logRep(
        'TICK time=${_ts()} rep=$_rep source=$source '
        'intervalMs=$intervalMs msSinceLastTick=$msSinceLastTick '
        'beatFlipBefore=$beforeFlip beatFlipAfter=$_beatFlip '
        'beatCountBefore=$beforeCount beatCountAfter=$_beatCount '
        'beatControllerDurationMs=$controllerDurationMs '
        'controllerWasAnimating=$controllerWasAnimating controllerValueBefore=${controllerValueBefore.toStringAsFixed(4)} '
        'dotVisible=$_dotVisible',
      );

      // Custom per-beat hook (e.g., spoken cues).
      try {
        widget.onBeat?.call(_beatCount);
      } catch (e) {
        debugPrint('onBeat callback failed: $e');
      }

      // Fire click exactly at the beat (direction change), then animate.
      if (_metronomeAudioEnabled) {
        unawaited(_MetronomeSound.instance.playClick(volume: 1.0));
      }
      _beatController.forward(from: 0);
      _logRep(
        'TICK_AFTER_FORWARD time=${_ts()} rep=$_rep source=$source '
        'controllerIsAnimating=${_beatController.isAnimating} controllerValueAfter=${_beatController.value.toStringAsFixed(4)}',
      );
    }

    // Start on the next microtask instead of synchronously.
    //
    // Why: `_startWork()` resets beat state (beatCount/beatFlip/controller.value)
    // inside `setState()`, but a synchronous first tick would increment
    // `beatCount` to 1 before the first rep-start frame has a chance to render.
    // Deferring by a microtask preserves timing to the user (still effectively
    // immediate) while ensuring the first frame of each rep can paint with
    // `beatCount==0` (i.e., unambiguously at A/left) and avoids any rep-boundary
    // one-frame visual carryover.
    Future.microtask(() => tick(source: 'immediate_start'));
    _beatTimer = Timer.periodic(Duration(milliseconds: intervalMs), (_) => tick(source: 'periodic_timer'));
  }

  void _stopBeat() {
    _logRep('STOP_BEAT time=${_ts()} rep=$_rep beatTimerExisted=${_beatTimer != null} beatFlip=$_beatFlip beatCount=$_beatCount dotVisible=$_dotVisible');
    _beatTimer?.cancel();
    _beatTimer = null;
    _beatController.stop();
  }

  void _startWork() {
    _logRep('START_WORK time=${_ts()} rep=$_rep exerciseId=${widget.exerciseId} beatFlip=$_beatFlip beatCount=$_beatCount dotVisible=$_dotVisible '
        'beatTimerExists=${_beatTimer != null} workTimerExists=${_workTimer != null}');
    _workTimer?.cancel();
    _restTimer?.cancel();
    _stopBeat();
    setState(() {
      _isWorking = true;
      _running = true;
      _remaining = widget.repSeconds;
      _dotVisible = true;
    });
    // Log the visibility change explicitly (even though the assignment above already happened).
    _logRep('DOT_VISIBLE_SET time=${_ts()} rep=$_rep reason=start_work value=$_dotVisible');

    // Safe within-session progression: +5 bpm per rep.
    if (widget.metronomeBpm > 0) {
      _currentMetronomeBpm = (widget.metronomeBpm + ((_rep - 1) * 5)).clamp(20, 140);
    } else {
      _currentMetronomeBpm = 0;
    }

    // Re-roll diagonal orientation each rep.
    if (widget.exerciseId.contains('diagonal')) {
      // Saccades should vary diagonals with equal variance.
      // Most other diagonal drills should be deterministic so "Level X" always matches its prescribed diagonal.
      if (widget.exerciseId.contains('saccade')) {
        _diagonalLowLeftHighRight = math.Random().nextBool();
        _diagonalSwapCorners = false;
      } else {
        // Alternate each rep:
        // odd reps: UL -> LR
        // even reps: UR -> LL
        _diagonalLowLeftHighRight = false;
        _diagonalSwapCorners = (_rep % 2 == 0);
      }
    }

    // Active Eye–Head: make beat/choreography state repetition-scoped so every rep starts identically.
    // (No movement-engine / geometry / timing changes—just lifecycle state reset before starting beats.)
    if (widget.exerciseId.contains('active_eye_head')) {
      _logRep(
        'ACTIVE_EYE_HEAD_RESET_BEFORE time=${_ts()} rep=$_rep beatFlip=$_beatFlip beatCount=$_beatCount '
        'beatControllerValue=${_beatController.value.toStringAsFixed(4)} beatControllerIsAnimating=${_beatController.isAnimating}',
      );
      // Reset in `setState` so the very first painted frame of the rep receives the
      // repetition-scoped initialization (and cannot render with stale beat state).
      setState(() {
        _beatFlip = false;
        _beatCount = 0;
      });
      _beatController.stop();
      _beatController.reset();
      _logRep(
        'ACTIVE_EYE_HEAD_RESET_AFTER time=${_ts()} rep=$_rep beatFlip=$_beatFlip beatCount=$_beatCount '
        'beatControllerValue=${_beatController.value.toStringAsFixed(4)} beatControllerIsAnimating=${_beatController.isAnimating}',
      );
    }

    _baselineScoreBeforeRep = context.read<AppState>().getSymptomForToday()?.score ?? 0;

    _startBeat();

    if (widget.showMovingDot) {
      final isGazeStabilization = widget.exerciseId.startsWith('ex_vis_gaze_stabilization_');
      // Gaze Stabilization: keep the “metronome” visual cue (ghost hand) visible for the entire
      // rep sequence. Fading after the first few seconds makes it look like the metronome stops.
      if (isGazeStabilization) {
        _setDotVisible(true, reason: 'gaze_stabilization_keep_visible');
      } else {
      final isHorizontalActiveEyeHead = widget.exerciseId.contains('active_eye_head') && widget.exerciseId.contains('horizontal');
      final fadeAfter = isHorizontalActiveEyeHead ? const Duration(seconds: 5) : const Duration(seconds: 8);
      final scheduledRep = _rep;
      _logRep('FADE_SCHEDULED time=${_ts()} scheduledRep=$scheduledRep currentRep=$_rep afterMs=${fadeAfter.inMilliseconds} dotVisible=$_dotVisible');
      Future<void>.delayed(fadeAfter, () {
        if (!mounted) return;
        _logRep('FADE_FIRED time=${_ts()} scheduledRep=$scheduledRep currentRep=$_rep dotVisibleBefore=$_dotVisible');
        _setDotVisible(false, reason: 'fade_timer', scheduledRep: scheduledRep);
      });
      }
    }

    _workTimer = Timer.periodic(const Duration(seconds: 1), (t) async {
      if (!mounted) return;
      if (!_running) return;

      if (_remaining > 1) {
        setState(() => _remaining -= 1);
        return;
      }

      t.cancel();
      _stopBeat();
      _playDing();
      final afterScore = await _promptSymptoms();
      if (!mounted) return;

      if (afterScore != null) {
        final delta = afterScore - _baselineScoreBeforeRep;
        _lastDelta = delta;
        final shouldScaleDown = afterScore > 7 || delta > 4;
        if (shouldScaleDown) _hadSymptomSpike = true;

        // Do NOT auto-escalate BPM based on streak/symptoms. Keep the +5/rep rule.
        if (delta < 2) {
          try {
            final nextBpm = widget.metronomeBpm > 0 ? (widget.metronomeBpm + (_rep * 5)).clamp(20, 140) : 0;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(nextBpm > 0 ? 'Nice. Next rep pace: $nextBpm bpm.' : 'Nice - if that felt steady, consider trying the next level. (Max +3 levels/day)'),
                duration: const Duration(seconds: 2),
              ),
            );
          } catch (_) {}
        }
      }

      if (_rep >= widget.totalReps) {
        final trackKey = widget.progressionTrackKey;
        final maxLevel = widget.progressionMaxLevel;
        if (trackKey != null && maxLevel != null) {
          unawaited(
            context.read<AppState>().recordProgressionOutcome(
              trackKey: trackKey,
              safe: !_hadSymptomSpike,
              maxLevel: maxLevel,
            ),
          );
        }
        final isAllDone = context.read<AppState>().markExerciseCompleted(widget.exerciseId);
        if (!mounted) return;
        if (isAllDone) {
          context.go(AppRoutes.dailyComplete);
        } else {
          context.pop();
        }
        return;
      }

      _startRest();
    });
  }

  void _startRest() {
    _workTimer?.cancel();
    _stopBeat();
    setState(() {
      _isWorking = false;
      _running = true;
      _remaining = widget.restSeconds;
    });

    // Keep rest guidance on-screen (not just a popup) to reduce confusion.

    _restTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (!_running) return;

      if (_remaining > 1) {
        setState(() => _remaining -= 1);
        return;
      }

      t.cancel();
      setState(() => _rep += 1);
      _startWork();
    });
  }


  Future<int?> _promptSymptoms() async {
    try {
      final result = await GoRouter.of(context).push(
        '${AppRoutes.symptomCheck}?prompt=${Uri.encodeComponent('How have your symptoms changed after doing that?')}',
      );
      if (result is SymptomLog) return result.score;
      return null;
    } catch (e) {
      debugPrint('Failed to open symptom check: $e');
      return null;
    }
  }

  void _endRestEarly() {
    if (!_isWorking) {
      _restTimer?.cancel();
      // Track usage (helpful later for progression logic).
      unawaited(context.read<AppState>().recordRestEndedEarly(widget.exerciseId));
      setState(() {
        _rep += 1;
      });
      _startWork();
    }
  }

  Future<void> _onPausePressed() async {
    setState(() => _running = false);
    _stopBeat();
    await _promptSymptoms();
    if (!mounted) return;

    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (context) {
        final theme = Theme.of(context);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Paused', style: theme.textTheme.titleLarge),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop('resume'),
                  style: FilledButton.styleFrom(
                    backgroundColor: theme.colorScheme.primary,
                    foregroundColor: theme.colorScheme.onPrimary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text('Resume'),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).pop('stop'),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: theme.colorScheme.error),
                    foregroundColor: theme.colorScheme.error,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text('Stop'),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted) return;
    if (action == 'stop') {
      context.pop();
      return;
    }

    setState(() => _running = true);
    if (_isWorking) _startBeat();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bg = theme.colorScheme.surface;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          if (widget.metronomeBpm > 0 && widget.forceMetronomeAudio)
            IconButton(
              tooltip: _metronomeMuted ? 'Metronome off' : 'Metronome on',
              onPressed: () {
                setState(() => _metronomeMuted = !_metronomeMuted);
                // Visual guide stays paced; this only toggles the click sound.
              },
              icon: Icon(
                _metronomeMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          IconButton(
            onPressed: _onPausePressed,
            icon: Icon(Icons.pause_circle_filled_rounded, color: theme.colorScheme.primary),
          ),
        ],
      ),
      body: SafeArea(
        child: Stack(
          children: [
            if (widget.busyBackground)
              Positioned.fill(
                child: CustomPaint(
                  painter: _BusyBackgroundPainter(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.12),
                    style: _BusyBackgroundStyle.fromExerciseId(widget.exerciseId),
                    level: parseExerciseLevel(widget.exerciseId),
                  ),
                ),
              ),
            if (_isWorking && widget.centerLetter != null)
              Center(
                child: Text(
                  widget.centerLetter!,
                  style: TextStyle(fontSize: widget.centerLetterFontSize, fontWeight: FontWeight.w800, fontFamily: 'Arial'),
                ),
              ),
            if (_isWorking && widget.centerLetter == null && widget.workOverlay != null)
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: widget.workOverlay!,
                ),
              ),
            if (!_isWorking)
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Rest', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    Text(_format(_remaining), style: theme.textTheme.displayMedium?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 10),
                    Text('Next rep: $_rep / ${widget.totalReps}', style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: Text(
                        widget.restTipText,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant, height: 1.35),
                      ),
                    ),
                    if (_currentMetronomeBpm > 0 && (_lastDelta ?? 999) < 2) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
          'Next rep pace: ${(widget.metronomeBpm + (_rep * 5)).clamp(20, 140)} bpm',
                          style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onPrimaryContainer, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: _endRestEarly,
                      style: FilledButton.styleFrom(
                        backgroundColor: theme.colorScheme.primary,
                        foregroundColor: theme.colorScheme.onPrimary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
                      ),
                      child: const Text('Start next rep'),
                    ),
                  ],
                ),
              ),
            Positioned(
              top: 12,
              left: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text('Rep $_rep / ${widget.totalReps}', style: theme.textTheme.labelMedium),
              ),
            ),
            if (_isWorking && widget.showMovingDot)
              Builder(
                builder: (context) {
                  final isHorizontalActiveEyeHead = widget.bottomGuideMode == _BottomGuideMode.activeEyeHead && widget.exerciseId.contains('horizontal');
                  final overlay = _GhostGuideOverlay(
                    exerciseId: widget.exerciseId,
                    level: widget.level,
                    ghostGuideType: widget.ghostGuideType,
                    bottomGuideMode: widget.bottomGuideMode,
                    repIndex: _rep,
                    diagonalLowLeftHighRight: _diagonalLowLeftHighRight,
                    diagonalSwapCorners: _diagonalSwapCorners,
                    beatController: _beatController,
                    beatFlip: _beatFlip,
                    beatCount: _beatCount,
                    visible: _dotVisible,
                    abAnchors: widget.abAnchors,
                  );
                  if (!isHorizontalActiveEyeHead) return overlay;

                  // Safety net: force a fresh _GhostGuideAreaState (and geometry cache) whenever
                  // (a) the actual laid-out size changes (e.g., portrait->landscape transition timing), OR
                  // (b) a new rep starts.
                  //
                  // This prevents a single stale-frame paint at rep boundaries (rep 2+)
                  // where the AnimatedBuilder may briefly rebuild with prior rep state.
                  final size = MediaQuery.sizeOf(context);
                  return KeyedSubtree(
                    key: ValueKey('${size.width.toStringAsFixed(1)}x${size.height.toStringAsFixed(1)}-rep$_rep'),
                    child: overlay,
                  );
                },
              ),
            if (_isWorking && widget.showWorkTimer)
              Positioned(
                left: 0,
                right: 0,
                bottom: 14,
                child: IgnorePointer(
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.30),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(_format(_remaining), style: theme.textTheme.labelMedium),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _format(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
}

class _BusyBackgroundPainter extends CustomPainter {
  const _BusyBackgroundPainter({required this.color, required this.style, required this.level});
  final Color color;
  final _BusyBackgroundStyle style;
  final int level;

  @override
  void paint(Canvas canvas, Size size) {
    switch (style) {
      case _BusyBackgroundStyle.lines:
        _paintLines(canvas, size);
        break;
      case _BusyBackgroundStyle.zigzags:
        _paintZigZags(canvas, size);
        break;
      case _BusyBackgroundStyle.dots:
        _paintDots(canvas, size);
        break;
      case _BusyBackgroundStyle.shapes:
        _paintShapes(canvas, size);
        break;
    }
  }

  void _paintLines(Canvas canvas, Size size) {
    final baseOpacity = color.a / 255.0;
    final p = Paint()
      ..color = color.withValues(alpha: (baseOpacity * 1.35).clamp(0.0, 1.0))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    // Only horizontal OR vertical lines (no grid), with more spacing.
    final rng = math.Random(1337);
    final horizontal = rng.nextBool();
    const step = 44.0;
    if (horizontal) {
      for (double y = -24; y < size.height + 24; y += step) {
        final wobble = (rng.nextDouble() - 0.5) * 12;
        canvas.drawLine(Offset(0, y + wobble), Offset(size.width, y + wobble), p);
      }
    } else {
      for (double x = -24; x < size.width + 24; x += step) {
        final wobble = (rng.nextDouble() - 0.5) * 12;
        canvas.drawLine(Offset(x + wobble, 0), Offset(x + wobble, size.height), p);
      }
    }
  }

  void _paintZigZags(Canvas canvas, Size size) {
    final baseOpacity = color.a / 255.0;
    final p = Paint()
      ..color = color.withValues(alpha: (baseOpacity * 1.25).clamp(0.0, 1.0))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    const rowStep = 36.0;
    const amp = 10.0;
    const seg = 22.0;
    for (double y = 0; y < size.height + rowStep; y += rowStep) {
      final path = Path()..moveTo(0, y);
      bool up = true;
      for (double x = 0; x < size.width + seg; x += seg) {
        path.lineTo(x, y + (up ? -amp : amp));
        up = !up;
      }
      canvas.drawPath(path, p);
    }
  }

  void _paintDots(Canvas canvas, Size size) {
    final rng = math.Random(4242);
    final fill = Paint()..style = PaintingStyle.fill;

    // Random, non-uniform dots (variable radius + opacity) to be distracting.
    final count = ((size.width * size.height) / 5200).round().clamp(40, 220);
    for (var i = 0; i < count; i++) {
      final x = rng.nextDouble() * size.width;
      final y = rng.nextDouble() * size.height;
      final r = lerpDouble(1.6, 5.6, rng.nextDouble())!;
      final a = lerpDouble(0.20, 0.95, rng.nextDouble())!;
      fill.color = color.withValues(alpha: (a * 1.10).clamp(0.0, 1.0));
      canvas.drawCircle(Offset(x, y), r, fill);
    }
  }

  void _paintShapes(Canvas canvas, Size size) {
    final rng = math.Random(9901);
    final stroke = Paint()..style = PaintingStyle.stroke;
    final fill = Paint()..style = PaintingStyle.fill;

    final palette = <Color>[
      Colors.teal,
      Colors.orange,
      Colors.purple,
      Colors.blue,
      Colors.pink,
      Colors.green,
      Colors.red,
      Colors.amber,
    ];

    // Random colorful shapes (variable size, opacity, overlap) to be distracting.
    // As difficulty progresses, make shapes brighter/more salient.
    final brightness = ((level - 1) / 7).clamp(0.0, 1.0);
    final fillBoost = lerpDouble(1.0, 2.15, brightness)!;
    final strokeBoost = lerpDouble(1.0, 1.55, brightness)!;
    final count = ((size.width * size.height) / 7800).round().clamp(30, 140);
    for (var i = 0; i < count; i++) {
      final base = palette[rng.nextInt(palette.length)];
      fill.color = base.withValues(alpha: (lerpDouble(0.12, 0.44, rng.nextDouble())! * fillBoost).clamp(0.0, 0.80));
      stroke
        ..color = color.withValues(alpha: (lerpDouble(0.22, 0.66, rng.nextDouble())! * strokeBoost).clamp(0.0, 1.0))
        ..strokeWidth = lerpDouble(1.0, 3.2, rng.nextDouble())!;

      final x = rng.nextDouble() * size.width;
      final y = rng.nextDouble() * size.height;
      final w = lerpDouble(14, 74, rng.nextDouble())!;
      final h = lerpDouble(14, 74, rng.nextDouble())!;
      final type = rng.nextInt(4);

      canvas.save();
      if (rng.nextBool()) {
        canvas.translate(x, y);
        canvas.rotate(lerpDouble(-0.7, 0.7, rng.nextDouble())!);
        canvas.translate(-x, -y);
      }

      if (type == 0) {
        final rect = Rect.fromCenter(center: Offset(x, y), width: w, height: h);
        final radius = Radius.circular(lerpDouble(3, 20, rng.nextDouble())!);
        canvas.drawRRect(RRect.fromRectAndRadius(rect, radius), fill);
        if (rng.nextBool()) canvas.drawRRect(RRect.fromRectAndRadius(rect, radius), stroke);
      } else if (type == 1) {
        final r = lerpDouble(8, 40, rng.nextDouble())!;
        canvas.drawCircle(Offset(x, y), r, fill);
        if (rng.nextBool()) canvas.drawCircle(Offset(x, y), r, stroke);
      } else if (type == 2) {
        final rect = Rect.fromCenter(center: Offset(x, y), width: w, height: h);
        final path = Path()
          ..moveTo(rect.left, rect.bottom)
          ..lineTo(rect.center.dx, rect.top)
          ..lineTo(rect.right, rect.bottom)
          ..close();
        canvas.drawPath(path, fill);
        if (rng.nextBool()) canvas.drawPath(path, stroke);
      } else {
        final rect = Rect.fromCenter(center: Offset(x, y), width: w, height: h);
        final path = Path()..addOval(rect);
        canvas.drawPath(path, fill);
        if (rng.nextBool()) canvas.drawPath(path, stroke);
      }

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _BusyBackgroundPainter oldDelegate) => oldDelegate.color != color || oldDelegate.style != style;
}

class _GhostGuideOverlay extends StatelessWidget {
  const _GhostGuideOverlay({
    required this.exerciseId,
    required this.level,
    required this.ghostGuideType,
    required this.bottomGuideMode,
    required this.repIndex,
    required this.diagonalLowLeftHighRight,
    required this.diagonalSwapCorners,
    required this.beatController,
    required this.beatFlip,
    required this.beatCount,
    required this.visible,
    this.abAnchors,
  });

  final String exerciseId;
  final int? level;
  final _GhostGuideType ghostGuideType;
  final _BottomGuideMode? bottomGuideMode;
  final int repIndex;
  final bool diagonalLowLeftHighRight;
  final bool diagonalSwapCorners;
  final AnimationController beatController;
  final bool beatFlip;
  final int beatCount;
  final bool visible;
  final ValueListenable<_ABAnchors?>? abAnchors;

  @override
  Widget build(BuildContext context) {
    final isDiagonal = exerciseId.contains('diagonal');
    final isActiveEyeHead = bottomGuideMode == _BottomGuideMode.activeEyeHead;
    final isHorizontal = exerciseId.contains('horizontal');
    final isVertical = exerciseId.contains('vertical') || exerciseId.contains('up_down') || exerciseId.contains('up-down');
    final isSaccades = exerciseId.contains('saccades') && ghostGuideType == _GhostGuideType.eye;
    final showInlineABTargets = isActiveEyeHead && isHorizontal;

    final effectiveLevel = level ?? parseExerciseLevel(exerciseId);
    final isGazeStabilization = exerciseId.startsWith('ex_vis_gaze_stabilization_');
    final isVerticalSaccades = isVertical && isSaccades;
    // Saccades overlays must align with the actual A/B targets, which are rendered in the work panel.
    // That panel is vertically centered, so keep the ghost overlay full-height (not bottom-anchored)
    // for *all* saccades directions (horizontal + vertical).
    final needsFullVerticalRange = (isSaccades || (isVertical && (isVerticalSaccades || (isGazeStabilization && effectiveLevel == 6) || (bottomGuideMode == _BottomGuideMode.vorX2Dual))));

    // For diagonal drills, users expect true corner-to-corner motion across the visible screen.
    // Don't artificially clamp to the middle third.
    final topPad = isDiagonal ? 0.0 : 0.0;
    final bottomPad = isDiagonal ? 0.0 : 0.0;

    final overlay = IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final mqSize = MediaQuery.sizeOf(context);
          final mqOrientation = MediaQuery.orientationOf(context);

          final width = constraints.maxWidth.isFinite ? constraints.maxWidth : MediaQuery.sizeOf(context).width;
          final height = constraints.maxHeight.isFinite ? constraints.maxHeight : MediaQuery.sizeOf(context).height;

          if (isActiveEyeHead && isHorizontal) {
            debugPrint(
              'GHOST_OVERLAY_LAYOUT time=${DateTime.now().toIso8601String()} exerciseId=$exerciseId constraintsW=${constraints.maxWidth} constraintsH=${constraints.maxHeight} resolvedW=$width resolvedH=$height mqSize=$mqSize orientation=$mqOrientation',
            );
          }

          // Non-diagonal: keep the guide close to bottom like before.
          final mediaPad = MediaQuery.paddingOf(context);
          final safeTop = math.max(12.0, mediaPad.top + 12.0);
          final safeBottom = math.max(12.0, mediaPad.bottom + 12.0);

          final guideHeight = isDiagonal
              ? (height - topPad - bottomPad).clamp(260.0, height)
              : (needsFullVerticalRange ? (height - safeTop - safeBottom).clamp(260.0, height) : 110.0);

          // For special vertical cues, we want full top-to-bottom travel, so anchor at the top safe inset.
          // Otherwise, keep the guide close to the bottom like before.
          final yBase = isDiagonal ? topPad : (needsFullVerticalRange ? safeTop : (height - 96 - guideHeight));
          final xInset = isDiagonal ? 30.0 : 52.0;

          return Stack(
            children: [
              // Persistent visual references (do NOT fade with the ghost guide).
              if (showInlineABTargets)
                Positioned(
                  left: 0,
                  right: 0,
                  top: yBase,
                  height: guideHeight,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: xInset),
                    child: const _InlineABTargets(),
                  ),
                ),

              // Ghost guide (eye/head/hand) – fades out after ~8s via `visible`.
              Positioned(
                left: 0,
                right: 0,
                top: yBase,
                height: guideHeight,
                child: AnimatedOpacity(
                  opacity: visible ? 1 : 0,
                  duration: const Duration(milliseconds: 900),
                  child: _GhostGuideArea(
                    exerciseId: exerciseId,
                      level: effectiveLevel,
                    ghostGuideType: ghostGuideType,
                    bottomGuideMode: bottomGuideMode,
                    overlayTop: yBase,
                    repIndex: repIndex,
                    boxSize: Size(width, guideHeight),
                    diagonalLowLeftHighRight: diagonalLowLeftHighRight,
                    diagonalSwapCorners: diagonalSwapCorners,
                    beatController: beatController,
                    beatFlip: beatFlip,
                    beatCount: beatCount,
                    abAnchors: abAnchors,
                    showActiveEyeHeadStack: isActiveEyeHead,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );

    return Positioned.fill(child: overlay);
  }
}

class _InlineABTargets extends StatelessWidget {
  const _InlineABTargets();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w900, fontFamily: 'Arial');
    return Stack(
      children: [
        Align(alignment: Alignment.bottomLeft, child: Text('A', style: style)),
        Align(alignment: Alignment.bottomRight, child: Text('B', style: style)),
      ],
    );
  }
}

class _GhostGuideArea extends StatefulWidget {
  const _GhostGuideArea({
    required this.exerciseId,
    required this.level,
    required this.ghostGuideType,
    required this.bottomGuideMode,
    required this.overlayTop,
    required this.repIndex,
    required this.boxSize,
    required this.diagonalLowLeftHighRight,
    required this.diagonalSwapCorners,
    required this.beatController,
    required this.beatFlip,
    required this.beatCount,
    this.abAnchors,
    required this.showActiveEyeHeadStack,
  });

  final String exerciseId;
  final int level;
  final _GhostGuideType ghostGuideType;
  final _BottomGuideMode? bottomGuideMode;
  final double overlayTop;
  final int repIndex;
  final Size boxSize;
  final bool diagonalLowLeftHighRight;
  final bool diagonalSwapCorners;
  final AnimationController beatController;
  final bool beatFlip;
  final int beatCount;
  final ValueListenable<_ABAnchors?>? abAnchors;
  final bool showActiveEyeHeadStack;

  @override
  State<_GhostGuideArea> createState() => _GhostGuideAreaState();
}

class _GhostGuideAreaState extends State<_GhostGuideArea> {
  Size? _cachedSize;
  int? _cachedRepIndex;
  Offset? _cachedAnchorA;
  Offset? _cachedAnchorB;

  // Instrumentation-only: track the last geometry to detect mid-rep changes.
  double _boxWidth = 0;
  double _boxHeight = 0;
  double _leftX = 0;
  double _rightX = 0;
  double _highY = 0;
  double _lowY = 0;
  double _yMid = 0;
  Offset _a = Offset.zero;
  Offset _b = Offset.zero;

  // Cached points (single source of truth for coordinates).
  Offset _centerTop = Offset.zero;
  Offset _centerLow = Offset.zero;
  Offset _centerBottom = Offset.zero;
  Offset _leftBottom = Offset.zero;
  Offset _rightBottom = Offset.zero;
  Offset _headAnchor = Offset.zero;

  // Special-case: VOR x2 Level 8 vertical should demonstrate a large hand travel
  // while keeping clear separation from the head.
  double _vorX2HeadY = 0;

  // TEMP instrumentation (NO behavior changes): sample Active Eye–Head horizontal eye position
  // once at the start of each beat to avoid per-frame log spam.
  int? _lastEyeSampleBeatCount;
  int? _lastEyeSampleBeatCountEnd;

  // TEMP instrumentation (NO behavior changes): capture the first rendered frame of every rep
  // for Active Eye–Head horizontal to verify there is no one-frame carry-over from prior rep.
  int? _lastLoggedFirstFrameRep;

  // TEMP forensic instrumentation (debug only): prove rendered guide is rebuilding and moving.
  int _debugBuildCount = 0;

  _MovementAxis _axisFromExerciseId(String exerciseId) {
    if (exerciseId.contains('diagonal')) return _MovementAxis.diagonal;
    // Some vertical variants use "up_down" naming; treat them as vertical for all guide geometry.
    if (exerciseId.contains('vertical') || exerciseId.contains('up_down') || exerciseId.contains('up-down')) return _MovementAxis.vertical;
    return _MovementAxis.horizontal;
  }

  void _recomputeGeometryIfNeeded() {
    // For saccades, the true A/B positions can shift with responsive layout.
    // So we must also re-cache geometry when the anchor centers change.
    final anchorValue = widget.abAnchors?.value;
    if (_cachedRepIndex == widget.repIndex && _cachedSize == widget.boxSize) {
      if (anchorValue == null) return;
      if (_cachedAnchorA == anchorValue.aGlobal && _cachedAnchorB == anchorValue.bGlobal) return;
    }

    final prevSize = _cachedSize;
    final prevLeftBottom = _leftBottom;
    final prevRightBottom = _rightBottom;

    _cachedRepIndex = widget.repIndex;
    _cachedSize = widget.boxSize;
    _cachedAnchorA = anchorValue?.aGlobal;
    _cachedAnchorB = anchorValue?.bGlobal;

    const dotSize = 104.0;
    _boxWidth = widget.boxSize.width;
    _boxHeight = widget.boxSize.height;

    final axis = _axisFromExerciseId(widget.exerciseId);
    final isVertical = axis == _MovementAxis.vertical;
    final isDiagonal = axis == _MovementAxis.diagonal;
    final isSaccadesEye = widget.exerciseId.contains('saccades') && widget.ghostGuideType == _GhostGuideType.eye;

    // If we have true anchor centers, derive the motion path directly from them.
    // This is the acceptance-criteria fix for laptop/desktop alignment.
    if (isSaccadesEye && anchorValue != null) {
      final ro = context.findRenderObject();
      if (ro is RenderBox) {
        final aLocal = ro.globalToLocal(anchorValue.aGlobal);
        final bLocal = ro.globalToLocal(anchorValue.bGlobal);
        // Prevent the ghost eye from ever occluding the A/B letters.
        // Inset both endpoints along the A->B segment by half the eye size + a small safety gap.
        const eyeSize = dotSize;
        const safetyGap = 10.0;
        final inset = (eyeSize / 2) + safetyGap;
        final d = bLocal - aLocal;
        final len = d.distance;
        if (len > inset * 2) {
          final u = d / len;
          _a = aLocal + (u * inset);
          _b = bLocal - (u * inset);
        } else {
          // Fallback: extremely small layouts; keep centers to avoid NaNs.
          _a = aLocal;
          _b = bLocal;
        }
        return;
      }
    }

    final level = widget.level;
    final isVorX2Dual = widget.bottomGuideMode == _BottomGuideMode.vorX2Dual;
    final isVorX2Level8Vertical = isVorX2Dual && isVertical && level == 8;
    final isGazeStab = widget.exerciseId.startsWith('ex_vis_gaze_stabilization_');
    final isGazeStabLevel6Vertical = isGazeStab && isVertical && level == 6;

    _yMid = _boxHeight / 2;
    // Insets are primarily to prevent the guide from clipping at the edges.
    // For the hand guide, the *center point* must remain at least dotSize/2 from each edge.
    // Align these insets with the later clamp logic to avoid first-frame “jumps”.
    final baseInset = (dotSize / 2) + 6.0;
    final yInset = (dotSize / 2) + (isDiagonal ? 8 : (isGazeStabLevel6Vertical ? 2 : 6));
    // Use a true inset based on dot size so it can reach edges without clipping.
    // For horizontal saccades, match the work panel’s explicit padding (22px).
    final xInset = isSaccadesEye && !isDiagonal && !isVertical ? (22.0 + (dotSize / 2)) : (isDiagonal ? (dotSize / 2) + 10.0 : baseInset);
    _leftX = xInset;
    _rightX = _boxWidth - xInset;
    _lowY = _boxHeight - yInset;
    _highY = yInset;

    // VOR x2 L8 vertical: maximize vertical hand travel, but stop before overlapping the head.
    // Keep the head near the bottom (as it was in the small overlay), by preserving the
    // original distance-from-bottom (~55px in overlay coordinates).
    if (isVorX2Level8Vertical) {
      _vorX2HeadY = _boxHeight - 55.0;
      final maxHandY = (_vorX2HeadY - dotSize - 8.0).clamp(_highY, _lowY);
      _lowY = maxHandY;
    } else {
      _vorX2HeadY = _yMid;
    }

    // Core cached points (used by both shared movement engine and choreography overlays).
    _centerTop = Offset(_boxWidth / 2, _highY);
    _centerLow = Offset(_boxWidth / 2, _lowY);

    // Active Eye–Head bottom-track points and head anchor.
    // Keep the exact spacing behavior:
    // - bottomTrackY was previously: _boxHeight - ((dotSize / 2) + 6)
    // - headTrackY was previously: (bottomTrackY - dotSize - 18).clamp(_highY + 10, bottomTrackY - dotSize - 18)
    //   (i.e., prefer the desired value, but never above the bottom track, and never too high).
    final bottomTrackY = _boxHeight - ((dotSize / 2) + 6.0);
    _centerBottom = Offset(_boxWidth / 2, bottomTrackY);
    _leftBottom = Offset(_leftX, bottomTrackY);
    _rightBottom = Offset(_rightX, bottomTrackY);

    final desiredHeadY = bottomTrackY - dotSize - 18.0;
    final minHeadY = _highY + 10.0;
    // Preserve behavior on normal layouts (desiredHeadY >= minHeadY). On undersized transient
    // layouts, fall back deterministically to minHeadY rather than throwing from clamp().
    final headY = desiredHeadY >= minHeadY ? desiredHeadY : minHeadY;
    _headAnchor = Offset(_boxWidth / 2, headY);

    // Instrumentation logs for Active Eye–Head horizontal (landscape) coordinate stability.
    final isActiveEyeHead = widget.bottomGuideMode == _BottomGuideMode.activeEyeHead;
    final isHorizontal = widget.exerciseId.contains('horizontal');
    if (isActiveEyeHead && isHorizontal) {
      final changed = prevSize != null && prevSize != widget.boxSize;
      debugPrint(
        'GEOMETRY_RECOMPUTE time=${DateTime.now().toIso8601String()} rep=${widget.repIndex} beatCount=${widget.beatCount} boxSize=${widget.boxSize} leftBottom=$_leftBottom rightBottom=$_rightBottom changedFromPrevious=$changed prevSize=$prevSize',
      );

      final beatsHaveStarted = widget.beatCount > 0;
      if (beatsHaveStarted && changed) {
        debugPrint(
          'GEOMETRY_CHANGED_DURING_ACTIVE_REP time=${DateTime.now().toIso8601String()} rep=${widget.repIndex} beatCount=${widget.beatCount} oldSize=$prevSize newSize=${widget.boxSize} oldLeftBottom=$prevLeftBottom newLeftBottom=$_leftBottom oldRightBottom=$prevRightBottom newRightBottom=$_rightBottom',
        );
      }

    }

    if (isVertical) {
      // Vertical ghost motion should demonstrate a clear 12 o’clock → 6 o’clock path.
      // Use top as the first endpoint so the default first beat starts at the top.
      _a = Offset(_boxWidth / 2, _highY);
      _b = Offset(_boxWidth / 2, _lowY);
    } else if (isDiagonal) {
      // For gaze stabilization/VOR diagonal drills, default UL->LR.
      // For saccades diagonal drills, the caller toggles diagonalLowLeftHighRight.
      final lowLeftHighRight = widget.diagonalLowLeftHighRight;

      // Two diagonal families:
      // 1) LL->UR (lowLeftHighRight=true)
      // 2) UL->LR (lowLeftHighRight=false)
      // Additionally, for non-saccade diagonal drills we alternate UL->LR and UR->LL.
      if (lowLeftHighRight) {
        _a = Offset(_leftX, _lowY);
        _b = Offset(_rightX, _highY);
      } else {
        // UL->LR by default.
        _a = widget.diagonalSwapCorners ? Offset(_rightX, _highY) : Offset(_leftX, _highY);
        _b = widget.diagonalSwapCorners ? Offset(_leftX, _lowY) : Offset(_rightX, _lowY);
      }
    } else {
      // Horizontal.
      // For saccades, keep the guide on the same horizontal line as the A/B targets.
      _a = Offset(_leftX, _yMid);
      _b = Offset(_rightX, _yMid);
    }
  }

  @override
  Widget build(BuildContext context) {
    _recomputeGeometryIfNeeded();
    return AnimatedBuilder(
      animation: widget.beatController,
      builder: (context, _) {
        _debugBuildCount += 1;
        final ghostBlue = Colors.lightBlueAccent.withValues(alpha: 0.95);
        // IMPORTANT: always use the controller value as the single source of truth.
        // Gating on `isAnimating` can make the guide appear stationary for large portions
        // of the beat cycle (or snap back to the start between ticks), which is
        // indistinguishable from “not moving” on vertical cues.
        final rawT = widget.beatController.value;
        final t = Curves.easeInOutSine.transform(rawT);
        const dotSize = 104.0;

        // Default movement engine: ping-pong direction is controlled by `beatFlip`.
        // NOTE: For horizontal Active Eye–Head we intentionally do NOT rely on beatFlip
        // because `beatFlip` can briefly be out-of-sync with the very first frame of a
        // new rep (especially on web / 2nd rep), producing a visible one-frame jump.
        // Using `beatCount` parity makes the A<->B alternation deterministic.
        // Default movement engine: ping-pong direction is controlled by `beatFlip`.
        // Targeted fix for Gaze Stabilization L5 horizontal: when the beat controller
        // runs continuously with repeat(reverse:true), using beatFlip + resetting can
        // cause a visible skip. In that one case, the controller value already encodes
        // direction smoothly, so use it directly.
        final isGazeStab = widget.exerciseId.startsWith('ex_vis_gaze_stabilization_');
        final level = parseExerciseLevel(widget.exerciseId);
        final isHorizontal = widget.exerciseId.contains('horizontal');
        final useControllerDirect = isGazeStab && level == 5 && isHorizontal;
        final norm = useControllerDirect ? t : (widget.beatFlip ? t : (1 - t));
        final isHorizontalActiveEyeHead = widget.bottomGuideMode == _BottomGuideMode.activeEyeHead && widget.exerciseId.contains('horizontal');
        // IMPORTANT: At the very start of a new rep, there is one build that can occur
        // before the first immediate beat tick increments `beatCount` and starts animating
        // the controller.
        // In that pre-tick build: beatCount == 0 and rawT == 0, so a naive parity rule
        // would produce (1 - t) == 1.0, briefly placing the eye at B and then jumping to A
        // on the first tick. Force the pre-tick frame to start at A.
        final activeEyeHeadHorizontalNorm = widget.beatCount == 0 ? 0.0 : (widget.beatCount.isOdd ? t : (1 - t));
        Offset pos = Offset.lerp(_a, _b, norm)!;

        // Clamp to prevent corner jitter if layout reports slightly different sizes frame-to-frame.
        // During transient early-layout frames on web, the reported size can be smaller than the
        // inset (e.g., < 58px). In that case `clamp(min, max)` would throw because max < min.
        // Preserve the frame by simply skipping the clamp for that build.
        final clampAxis = _axisFromExerciseId(widget.exerciseId);
        final isClampVertical = clampAxis == _MovementAxis.vertical;
        final needsMaxVertical = isClampVertical && ((isGazeStab && level == 6) || widget.bottomGuideMode == _BottomGuideMode.vorX2Dual);
        // For Gaze Stabilization L6, maximize usable range: allow the hand center to approach
        // dotSize/2 + 2px from the edges.
        final clampInset = (dotSize / 2) + (needsMaxVertical ? 2.0 : 6.0);
        final maxX = _boxWidth - clampInset;
        final maxY = _boxHeight - clampInset;
        if (maxX >= clampInset && maxY >= clampInset) {
          pos = Offset(
            pos.dx.clamp(clampInset, maxX),
            pos.dy.clamp(clampInset, maxY),
          );
        }

        // TEMP forensic overlay: prove the *rendered* ghost position is changing.
        // This is scoped to the problematic vertical cues only.
        final axis = _axisFromExerciseId(widget.exerciseId);
        final debugShow = kDebugMode && axis == _MovementAxis.vertical && ((isGazeStab && level == 6) || widget.exerciseId.contains('saccades'));

        Widget headAtVector(double n) {
          final axis = _axisFromExerciseId(widget.exerciseId);
          return _DrBrainGuide(
            size: dotSize,
            axis: axis,
            progress: n,
            diagonalLowLeftHighRight: widget.diagonalLowLeftHighRight,
            diagonalSwapCorners: widget.diagonalSwapCorners,
            exerciseId: widget.exerciseId,
            beatCount: widget.beatCount,
            // For head cues we want the arrow to represent the *beat direction*, not the
            // mid-beat blend phase.
            beatTowardB: widget.beatFlip,
            // VOR x2 vertical: when beatFlip is true, the hand is moving top→bottom.
            // That corresponds to the “vertical up beat” visual request.
            vorX2VerticalUpBeat: widget.bottomGuideMode == _BottomGuideMode.vorX2Dual && axis == _MovementAxis.vertical && widget.beatFlip,
          );
        }

        // VOR x1 head cue must never sit on top of the center letter.
        // For normal head-guided drills (no special bottom mode), rotate in place near the bottom.
        if (widget.ghostGuideType == _GhostGuideType.head && widget.bottomGuideMode == null) {
          final fixed = Offset(_boxWidth / 2, _boxHeight - ((dotSize / 2) + 8));
          final n = widget.beatFlip ? t : (1 - t);
          final head = headAtVector(n);
          return Stack(
            children: [
              Positioned(left: fixed.dx - (dotSize / 2), top: fixed.dy - (dotSize / 2), child: head),
            ],
          );
        }

        if (widget.bottomGuideMode == _BottomGuideMode.vorX2Dual) {
          // VOR x2 dual: keep the hand on the original continuously interpolated path.
          // (No endpoint teleportation / no snap-to-endpoints.)
          // For vertical VOR x2 we want: DOWN beat approaches/reaches TOP, UP beat approaches/reaches BOTTOM,
          // while still sliding continuously.
          final handPos = axis == _MovementAxis.vertical
              ? (widget.beatFlip
                    ? Offset.lerp(_a, _b, t)!
                    : Offset.lerp(_b, _a, t)!)
              : pos;

          final vorX2HandT = axis == _MovementAxis.vertical && (_b.dy - _a.dy).abs() > 0.001
              ? ((handPos.dy - _a.dy) / (_b.dy - _a.dy)).clamp(0.0, 1.0)
              : axis == _MovementAxis.horizontal && (_b.dx - _a.dx).abs() > 0.001
                  ? ((handPos.dx - _a.dx) / (_b.dx - _a.dx)).clamp(0.0, 1.0)
                  : null;

          // Firm layout rule: Dr. Brain is always fixed bottom-center for VOR x2.
          final centerPos = Offset(_boxWidth / 2, _boxHeight - ((dotSize / 2) + 8));
          return Stack(
            children: [
              // Background -> hand -> Dr. Brain foreground.
              Positioned(left: handPos.dx - (dotSize / 2), top: handPos.dy - (dotSize / 2), child: IgnorePointer(child: _HandGuide(color: ghostBlue, size: dotSize))),
              Positioned(
                left: centerPos.dx - (dotSize / 2),
                top: centerPos.dy - (dotSize / 2),
                child: _DrBrainGuide(
                  size: dotSize,
                  axis: axis,
                  progress: norm,
                  diagonalLowLeftHighRight: widget.diagonalLowLeftHighRight,
                  diagonalSwapCorners: widget.diagonalSwapCorners,
                  exerciseId: widget.exerciseId,
                  beatCount: widget.beatCount,
                  // Arrow should reflect beat direction.
                  beatTowardB: widget.beatFlip,
                  // VOR x2 vertical: on the UP beat, show Up Straight Ahead (non-tilted).
                  vorX2VerticalUpBeat: axis == _MovementAxis.vertical && widget.beatFlip,
                  // Drive VOR x2 vertical head state from actual hand position.
                  vorX2HandT: vorX2HandT,
                ),
              ),
            ],
          );
        }

        if (widget.bottomGuideMode == _BottomGuideMode.activeEyeHead || widget.showActiveEyeHeadStack) {
          // Always show the eye on the bottom track AND the head above it.
          // 4-beat loop:
          // 0) eyes center->A (left)
          // 1) head rotates to A (eye stays left)
          // 2) eyes A->B (right)
          // 3) head rotates to B (eye stays right)
          final step = widget.beatCount % 4;
          final axis = _axisFromExerciseId(widget.exerciseId);
          final top = _centerTop;
          final bottom = _centerLow;

          // Single eye slides along the bottom track; head rotates above it (below the letters).
          Offset eyePos;

          final centerBottom = _centerBottom;
          final leftBottom = _leftBottom;
          final rightBottom = _rightBottom;

          if (axis == _MovementAxis.horizontal) {
            // Horizontal refinement:
            // - No ghost head.
            // - No ghost hand.
            // - The ghost eye is the only cue, starting at A and ping-ponging A<->B to the beat.
            // This stays on the shared cached bottom track points.
            eyePos = Offset.lerp(leftBottom, rightBottom, isHorizontalActiveEyeHead ? activeEyeHeadHorizontalNorm : norm)!;

            // Instrumentation: log the first frame that this overlay paints for each rep.
            //
            // Note: because `_startBeat()` used to synchronously tick immediately, it was
            // possible for the first painted frame of a rep to already have beatCount==1.
            // We still want to log that first paint so we can prove whether any rep ever
            // paints from B/right on its first frame.
            if (widget.bottomGuideMode == _BottomGuideMode.activeEyeHead && _lastLoggedFirstFrameRep != widget.repIndex) {
              _lastLoggedFirstFrameRep = widget.repIndex;
              debugPrint(
                'EYE_FIRST_FRAME time=${DateTime.now().toIso8601String()} rep=${widget.repIndex} '
                'beatCount=${widget.beatCount} beatFlip=${widget.beatFlip} '
                'controllerIsAnimating=${widget.beatController.isAnimating} controllerValue=${widget.beatController.value.toStringAsFixed(4)} '
                'rawT=${rawT.toStringAsFixed(4)} t=${t.toStringAsFixed(4)} '
                'normDefault=${norm.toStringAsFixed(4)} normHorizontal=${activeEyeHeadHorizontalNorm.toStringAsFixed(4)} '
                'leftBottom=$leftBottom rightBottom=$rightBottom renderedEyePos=$eyePos boxSize=${widget.boxSize}',
              );
            }

            // Instrumentation: at the start of each beat (rawT near 0), sample the computed eye
            // position and the underlying cached geometry.
            if (widget.bottomGuideMode == _BottomGuideMode.activeEyeHead) {
              final isBeatStart = rawT <= 0.02;
              final beatKey = widget.beatCount;
              if (isBeatStart && _lastEyeSampleBeatCount != beatKey) {
                _lastEyeSampleBeatCount = beatKey;
                debugPrint(
                  'EYE_SAMPLE time=${DateTime.now().toIso8601String()} rep=${widget.repIndex} beatCount=${widget.beatCount} '
                  'beatFlip=${widget.beatFlip} controllerIsAnimating=${widget.beatController.isAnimating} controllerValue=${widget.beatController.value.toStringAsFixed(4)} '
                  'rawT=${rawT.toStringAsFixed(4)} t=${t.toStringAsFixed(4)} '
                  'normHorizontal=${activeEyeHeadHorizontalNorm.toStringAsFixed(4)} '
                  'eyeX=${eyePos.dx.toStringAsFixed(1)} leftX=${leftBottom.dx.toStringAsFixed(1)} rightX=${rightBottom.dx.toStringAsFixed(1)} '
                  'boxSize=${widget.boxSize}',
                );
              }
            }

            if (widget.bottomGuideMode == _BottomGuideMode.activeEyeHead) {
              final isBeatEnd = rawT >= 0.98;
              final beatKey = widget.beatCount;
              if (isBeatEnd && _lastEyeSampleBeatCountEnd != beatKey) {
                _lastEyeSampleBeatCountEnd = beatKey;
                debugPrint(
                  'EYE_SAMPLE_END time=${DateTime.now().toIso8601String()} rep=${widget.repIndex} beatCount=${widget.beatCount} '
                  'beatFlip=${widget.beatFlip} controllerIsAnimating=${widget.beatController.isAnimating} controllerValue=${widget.beatController.value.toStringAsFixed(4)} '
                  'rawT=${rawT.toStringAsFixed(4)} t=${t.toStringAsFixed(4)} '
                  'normHorizontal=${activeEyeHeadHorizontalNorm.toStringAsFixed(4)} '
                  'eyeX=${eyePos.dx.toStringAsFixed(1)} leftX=${leftBottom.dx.toStringAsFixed(1)} rightX=${rightBottom.dx.toStringAsFixed(1)} '
                  'boxSize=${widget.boxSize}',
                );
              }
            }
          } else if (axis == _MovementAxis.vertical) {
            // Vertical: A top, B bottom.
            if (step == 0) {
              eyePos = Offset.lerp(centerBottom, top, t)!;
            } else if (step == 1) {
              eyePos = top;
            } else if (step == 2) {
              eyePos = Offset.lerp(top, bottom, t)!;
            } else {
              eyePos = bottom;
            }
          } else {
            // Diagonal: A and B are opposing corners. Keep the same 4-beat eye-first, head-follows choreography.
            // We model A as leftward yaw, B as rightward yaw, and add pitch based on the diagonal family.
            if (step == 0) {
              eyePos = Offset.lerp(centerBottom, leftBottom, t)!;
            } else if (step == 1) {
              eyePos = leftBottom;
            } else if (step == 2) {
              eyePos = Offset.lerp(leftBottom, rightBottom, t)!;
            } else {
              eyePos = rightBottom;
            }
          }

          final head = _DrBrainGuide(
            size: dotSize,
            axis: axis,
            // For the 4-beat choreography we treat the “head step” beats as the
            // moment where direction matters most.
            progress: (step == 1 || step == 3) ? t : (step == 2 ? 1.0 : 0.0),
            diagonalLowLeftHighRight: widget.diagonalLowLeftHighRight,
          );

          return Stack(
            children: [
               Positioned(
                 left: eyePos.dx - (dotSize / 2),
                 top: eyePos.dy - (dotSize / 2),
                 // Saccades: restore the previously working cartoon ghost-eye appearance.
                 // Keep motion mechanics unchanged.
                 child: _EyeGuide(
                   color: ghostBlue,
                   size: dotSize,
                   useCartoonAsset: true,
                   assetPath: widget.exerciseId.contains('saccades') ? 'assets/images/Cartoon_Eye2.png' : 'assets/images/Cartoon_Eye1.png',
                 ),
               ),
              if (axis != _MovementAxis.horizontal) Positioned(left: _headAnchor.dx - (dotSize / 2), top: _headAnchor.dy - (dotSize / 2), child: head),
            ],
          );
        }

        switch (widget.ghostGuideType) {
          case _GhostGuideType.hand:
            return Stack(
              children: [
                Positioned(left: pos.dx - (dotSize / 2), top: pos.dy - (dotSize / 2), child: _HandGuide(color: ghostBlue, size: dotSize)),
                if (debugShow)
                  Positioned(
                    left: 8,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'DEBUG vertical\n'
                        'id=${widget.exerciseId}\n'
                        'lvl=${widget.level} rep=${widget.repIndex} build=$_debugBuildCount\n'
                        'ctrl#=${widget.beatController.hashCode} anim=${widget.beatController.isAnimating} status=${widget.beatController.status}\n'
                        'rawT=${rawT.toStringAsFixed(3)} t=${t.toStringAsFixed(3)} norm=${norm.toStringAsFixed(3)}\n'
                        'aY=${_a.dy.toStringAsFixed(1)} bY=${_b.dy.toStringAsFixed(1)} boxH=${_boxHeight.toStringAsFixed(1)}\n'
                        'posY=${pos.dy.toStringAsFixed(1)} renderedTop=${(pos.dy - (dotSize / 2)).toStringAsFixed(1)}',
                        style: const TextStyle(color: Colors.white, fontSize: 11, height: 1.2),
                      ),
                    ),
                  ),
              ],
            );
          case _GhostGuideType.eye:
            return Stack(
              children: [
                Positioned(
                  left: pos.dx - (dotSize / 2),
                  top: pos.dy - (dotSize / 2),
                  child: _EyeGuide(
                    color: ghostBlue,
                    size: dotSize,
                    // Saccades: restore the original DreamFlow-style ghost eye visual.
                    useCartoonAsset: !widget.exerciseId.contains('saccades'),
                    assetPath: 'assets/images/Cartoon_Eye1.png',
                  ),
                ),
              ],
            );
          case _GhostGuideType.head:
            return Stack(children: [Positioned(left: (_boxWidth - dotSize) / 2, top: (_boxHeight - dotSize) / 2, child: headAtVector(norm))]);
        }
      },
    );
  }
}

enum _BusyBackgroundStyle {
  lines,
  zigzags,
  dots,
  shapes;

  static _BusyBackgroundStyle fromExerciseId(String exerciseId) {
    if (exerciseId.contains('_busy_zigzags')) return _BusyBackgroundStyle.zigzags;
    if (exerciseId.contains('_busy_dots')) return _BusyBackgroundStyle.dots;
    if (exerciseId.contains('_busy_shapes')) return _BusyBackgroundStyle.shapes;
    // Back-compat: any older *_busy (no suffix) defaults to simplest.
    if (exerciseId.contains('_busy')) return _BusyBackgroundStyle.lines;
    return _BusyBackgroundStyle.lines;
  }
}

enum _MovementAxis { horizontal, vertical, diagonal }

enum _GhostGuideType { head, hand, eye }

class _DrBrainGuide extends StatelessWidget {
  const _DrBrainGuide({
    required this.size,
    required this.axis,
    required this.progress,
    required this.diagonalLowLeftHighRight,
    this.diagonalSwapCorners = false,
    this.exerciseId,
    this.vorX2VerticalUpBeat = false,
    this.beatTowardB,
    this.beatCount,
    this.vorX2HandT,
  });

  final double size;
  final _MovementAxis axis;
  final double progress;
  final bool diagonalLowLeftHighRight;
  final bool diagonalSwapCorners;
  final String? exerciseId;
  final bool vorX2VerticalUpBeat;
  /// If provided, arrows should reflect the *beat direction* rather than mid-beat blend phase.
  final bool? beatTowardB;
  /// Beat counter (used for discrete per-beat head frames in VOR x1 vertical).
  final int? beatCount;

  /// 0 = hand at top-center, 1 = hand at bottom-center (VOR x2 vertical only).
  /// When provided, VOR x2 vertical head state is derived from the *visible hand position*.
  final double? vorX2HandT;

  /// OLD behavior reference (pre-Dr. Brain): the head guide was animated off the same
  /// beat-driven `progress` value (0→1 each beat, with direction controlled by beatFlip).
  /// We keep that exact timing contract and only change the visual representation.

  Widget _frame(String asset, {required double opacity, required BorderRadius borderRadius}) {
    if (opacity <= 0) return const SizedBox.shrink();
    return Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: Image.asset(
          asset,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
        ),
      ),
    );
  }

  /// Three-way blend between two directional portraits and a neutral “happy” identity.
  ///
  /// `n` is the normalized progress along the axis:
  /// - horizontal: left (0) → right (1)
  /// - vertical: up (0) → down (1)
  /// - diagonal: corner A (0) → corner B (1)
  ({double a, double neutral, double b}) _triBlend(double n) {
    final x = n.clamp(0.0, 1.0);
    if (x < 0.5) {
      final t = x / 0.5;
      return (a: 1 - t, neutral: t, b: 0);
    }
    final t = (x - 0.5) / 0.5;
    return (a: 0, neutral: 1 - t, b: t);
  }

  // New head-only directional assets (added by user) – these are used for all vestibular head
  // demonstrations. We intentionally do NOT rotate/tilt PNGs mechanically when we have a
  // supplied directional state.
  static const _headFront = 'assets/images/Dr._Brain_Head_Front.png';
  static const _headLeft = 'assets/images/Dr._Brain_Head_Left.png';
  static const _headRight = 'assets/images/Dr._Brain_Head_Right.png';
  static const _headUp = 'assets/images/Dr._Brain_Head_Up.png';
  static const _headDown = 'assets/images/Dr._Brain_Head_Down.png';
  static const _headUpLeft = 'assets/images/Dr._Brain_Head_Up_Left.png';
  static const _headUpRight = 'assets/images/Dr._Brain_Head_Up_Right.png';
  static const _headDownLeft = 'assets/images/Dr._Brain_Head_Down_Left.png';
  static const _headDownRight = 'assets/images/Dr._Brain_Head_Down_Right.png';
  static const _headUpStraightAhead = 'assets/images/Dr._Brain_Head_Up_Straight_Ahead.png';

  IconData _arrowFor(double n) {
    final towardB = beatTowardB ?? (n >= 0.5);
    switch (axis) {
      case _MovementAxis.horizontal:
        return towardB ? Icons.arrow_forward_ios_rounded : Icons.arrow_back_ios_new_rounded;
      case _MovementAxis.vertical:
        return towardB ? Icons.keyboard_arrow_down_rounded : Icons.keyboard_arrow_up_rounded;
      case _MovementAxis.diagonal:
        // Arrow must match the *actual* A→B diagonal family, including the swapped-corners case.
        //
        // A/B endpoints (from _GhostGuideArea geometry):
        // - diagonalLowLeftHighRight=true  => A=LL, B=UR (↗)
        // - diagonalLowLeftHighRight=false & diagonalSwapCorners=false => A=UL, B=LR (↘)
        // - diagonalLowLeftHighRight=false & diagonalSwapCorners=true  => A=UR, B=LL (↙)
        if (diagonalLowLeftHighRight) {
          return towardB ? Icons.north_east_rounded : Icons.south_west_rounded;
        }
        if (diagonalSwapCorners) {
          return towardB ? Icons.south_west_rounded : Icons.north_east_rounded;
        }
        // UL -> LR family.
        // Acceptance criteria is *visual pairing* (frame -> arrow), not variable semantics.
        // When the displayed head is Down-Right, arrow must be ↙.
        // When the displayed head is Up-Left, arrow must be ↗.
        // Drive this from the displayed frame (n) rather than beat direction.
        final showingDownRight = n >= 0.5;
        // Targeted correction per latest instruction: reverse the previous mapping.
        // Down-Right head -> ↗, Up-Left head -> ↙.
        return showingDownRight ? Icons.north_east_rounded : Icons.south_west_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Head-only asset strategy (new, higher-fidelity):
    // - Use the supplied head-only directional states as discrete animation frames.
    // - Preserve the existing timing contract: `progress` is the beat-driven 0→1 each beat.
    // - Communicate continuous movement via a small translate + crossfade between frames.
    // - Do NOT rotate the PNG to fake up/down/diagonal when a directional head exists.

    // Keep a consistent box and clip radius so the head doesn’t “jump” when swapping frames.
    // (This does not fix inconsistent transparent padding inside PNGs, but avoids distortion.)
    final borderRadius = BorderRadius.circular(size * 0.18);
    final n = progress.clamp(0.0, 1.0);

    // Directional blend + motion offsets.
    ({double a, double neutral, double b}) blend;
    double dy = 0;
    double dx = 0;
    String aAsset = _headLeft;
    String neutralAsset = _headFront;
    String bAsset = _headRight;

    // For diagonal, we intentionally derive the head motion from the *actually rendered arrow*
    // (user-perspective), instead of relying on diagonal flag naming.

    switch (axis) {
      case _MovementAxis.horizontal:
        // VOR x2 horizontal: head direction must be derived from the *actual hand X position*.
        // Requirement: hand RIGHT -> head looks LEFT, hand LEFT -> head looks RIGHT.
        final isVorX2 = (exerciseId ?? '').contains('ex_vest_vorx2_');
        if (isVorX2 && vorX2HandT != null) {
          final t = vorX2HandT!.clamp(0.0, 1.0);
          final atLeft = t <= 0.18;
          final atRight = t >= 0.82;
          final asset = atLeft ? _headRight : atRight ? _headLeft : _headFront;
          blend = (a: 1.0, neutral: 0.0, b: 0.0);
          aAsset = asset;
          neutralAsset = asset;
          bAsset = asset;
          dx = 0;
        } else {
          blend = _triBlend(n);
          aAsset = _headLeft;
          neutralAsset = _headFront;
          bAsset = _headRight;
          // Subtle translate reinforces the direction without relying on rotation.
          dx = lerpDouble(-size * 0.06, size * 0.06, n) ?? 0;
        }
      case _MovementAxis.vertical:
        // IMPORTANT: preserve VOR x1 horizontal (handled above) and keep all timing.
        //
        // Targeted request:
        // - For *VOR x1 vertical* (all variants), use the specific uploaded
        //   "Head Up Straight Ahead" as the visual representation.
        // We still communicate motion via the existing beat-driven translation.
        final isVorX1 = (exerciseId ?? '').contains('ex_vest_vorx1_');
        if (isVorX1) {
          // Targeted correction:
          // The metronome beat must occur on DOWN and UP only, alternating continuously.
          // The Front/neutral head may appear only as a pre-beat transition (beatCount==0)
          // and must NOT consume a beat.
          final bc = beatCount ?? 0;
          final asset = bc == 0 ? _headFront : (bc.isOdd ? _headDown : _headUpStraightAhead);
          blend = (a: 1.0, neutral: 0.0, b: 0.0);
          aAsset = asset;
          neutralAsset = asset;
          bAsset = asset;
          dx = 0;
          dy = 0;
        } else if (vorX2VerticalUpBeat) {
          // VOR x2 vertical “up beat” should show Up Straight Ahead (non-tilted).
          blend = _triBlend(n);
          aAsset = _headUpStraightAhead;
          neutralAsset = _headUpStraightAhead;
          bAsset = _headUpStraightAhead;
        } else {
          // Default vertical (non-VORx1): use true up/down directional heads.
          // IMPORTANT: for VOR x2 vertical, never use the tilted Up head asset.
          final isVorX2 = (exerciseId ?? '').contains('ex_vest_vorx2_');
          if (isVorX2) {
            // VOR x2 vertical: add a brief Front transition at the beat boundary (visual-only).
            // This does NOT add an extra beat; it just makes the directional state begin
            // exactly on the DOWN/UP beat while briefly returning to Front between them.
            final towardB = beatTowardB ?? (progress >= 0.5);
            final beatPhase = (towardB ? n : (1 - n)).clamp(0.0, 1.0);
            final inFrontTransition = beatPhase < 0.12;

            final directional = towardB ? _headUpStraightAhead : _headDown;
            final asset = inFrontTransition ? _headFront : directional;
            blend = (a: 1.0, neutral: 0.0, b: 0.0);
            aAsset = asset;
            neutralAsset = asset;
            bAsset = asset;
          } else {
            blend = _triBlend(n);
            aAsset = _headUp;
            neutralAsset = _headFront;
            bAsset = _headDown;
          }
        }
        dy = lerpDouble(-size * 0.08, size * 0.08, n) ?? 0;
      case _MovementAxis.diagonal:
        // Stable diagonal head motion driven by the diagonal direction flags.
        // (VOR x1 diagonal will hide arrows entirely.)
        blend = _triBlend(n);
        neutralAsset = _headFront;
        final isVorX2 = (exerciseId ?? '').contains('ex_vest_vorx2_');
        final upLeft = isVorX2 ? _headUpStraightAhead : _headUpLeft;
        final upRight = isVorX2 ? _headUpStraightAhead : _headUpRight;
        if (diagonalLowLeftHighRight) {
          aAsset = _headDownLeft;
          bAsset = upRight;
          dx = lerpDouble(-size * 0.06, size * 0.06, n) ?? 0;
          dy = lerpDouble(size * 0.06, -size * 0.06, n) ?? 0;
        } else if (diagonalSwapCorners) {
          aAsset = upRight;
          bAsset = _headDownLeft;
          dx = lerpDouble(size * 0.06, -size * 0.06, n) ?? 0;
          dy = lerpDouble(-size * 0.06, size * 0.06, n) ?? 0;
        } else {
          aAsset = upLeft;
          bAsset = _headDownRight;
          dx = lerpDouble(-size * 0.06, size * 0.06, n) ?? 0;
          dy = lerpDouble(-size * 0.06, size * 0.06, n) ?? 0;
        }
        break;
    }

    final arrow = _arrowFor(progress);
    final hideArrow = (exerciseId ?? '').contains('ex_vest_vorx1_') && axis == _MovementAxis.diagonal;

    // VOR x2 vertical: derive head state from the *visible hand position*.
    if ((exerciseId ?? '').contains('ex_vest_vorx2_') && axis == _MovementAxis.vertical && vorX2HandT != null) {
      final t = vorX2HandT!.clamp(0.0, 1.0);
      if (t <= 0.14) {
        blend = (a: 1.0, neutral: 0.0, b: 0.0);
        aAsset = _headDown;
        neutralAsset = _headDown;
        bAsset = _headDown;
        dx = 0;
        dy = 0;
      } else if (t >= 0.86) {
        blend = (a: 1.0, neutral: 0.0, b: 0.0);
        aAsset = _headUpStraightAhead;
        neutralAsset = _headUpStraightAhead;
        bAsset = _headUpStraightAhead;
        dx = 0;
        dy = 0;
      } else {
        blend = (a: 1.0, neutral: 0.0, b: 0.0);
        aAsset = _headFront;
        neutralAsset = _headFront;
        bAsset = _headFront;
        dx = 0;
        dy = 0;
      }
    }

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // NOTE: We intentionally render raw assets here (rather than DrBrainMascot)
          // to avoid adding a heavy shadow during active exercise.
          Transform.translate(
            offset: Offset(dx, dy),
            child: Stack(
              alignment: Alignment.center,
              children: [
                _frame(aAsset, opacity: blend.a, borderRadius: borderRadius),
                _frame(neutralAsset, opacity: blend.neutral, borderRadius: borderRadius),
                _frame(bAsset, opacity: blend.b, borderRadius: borderRadius),
              ],
            ),
          ),
          if (!hideArrow)
            Positioned(
              right: size * 0.06,
              bottom: size * 0.06,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface.withValues(alpha: 0.78),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.18)),
                ),
                child: Icon(arrow, size: size * 0.22, color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
        ],
      ),
    );
  }
}

enum _BottomGuideMode { vorX2Dual, activeEyeHead }

class _HandGuide extends StatelessWidget {
  const _HandGuide({required this.color, required this.size});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    // Use the supplied cartoon hand asset for ghost-hand demonstrations.
    // We preserve the existing external color/alpha intent by applying opacity only.
    return Opacity(
      opacity: color.a.clamp(0.0, 1.0),
      child: SizedBox(
        width: size,
        height: size,
        child: Image.asset(
          'assets/images/Cartoon_Hand.png',
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
        ),
      ),
    );
  }
}

class _EyeGuide extends StatelessWidget {
  const _EyeGuide({required this.color, required this.size, this.useCartoonAsset = true, this.assetPath});
  final Color color;
  final double size;
  final bool useCartoonAsset;
  final String? assetPath;

  @override
  Widget build(BuildContext context) {
    final opacity = color.a.clamp(0.0, 1.0);
    if (useCartoonAsset) {
      // Default: use the supplied cartoon eye asset.
      return Opacity(
        opacity: opacity,
        child: SizedBox(
          width: size,
          height: size,
          child: Image.asset(
            assetPath ?? 'assets/images/Cartoon_Eye1.png',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
          ),
        ),
      );
    }

    // Saccades request: restore the original “ghost eye” style (simple drawn eye), while
    // keeping the corrected motion path.
    return Opacity(
      opacity: opacity,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _ClassicGhostEyePainter(color: color.withValues(alpha: 1.0)),
        ),
      ),
    );
  }
}

class _ClassicGhostEyePainter extends CustomPainter {
  const _ClassicGhostEyePainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outer = Paint()..color = Colors.white.withValues(alpha: 0.95);
    final outline = Paint()
      ..color = color.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.shortestSide * 0.05;
    final iris = Paint()..color = color.withValues(alpha: 0.85);
    final pupil = Paint()..color = Colors.black.withValues(alpha: 0.75);

    final eyeRect = Rect.fromCenter(center: center, width: size.width * 0.88, height: size.height * 0.62);
    final eyeRRect = RRect.fromRectAndRadius(eyeRect, Radius.circular(size.height));
    canvas.drawRRect(eyeRRect, outer);
    canvas.drawRRect(eyeRRect, outline);

    canvas.drawCircle(center, size.shortestSide * 0.16, iris);
    canvas.drawCircle(center, size.shortestSide * 0.08, pupil);
    canvas.drawCircle(center.translate(-size.shortestSide * 0.04, -size.shortestSide * 0.04), size.shortestSide * 0.03, Paint()..color = Colors.white.withValues(alpha: 0.85));
  }

  @override
  bool shouldRepaint(covariant _ClassicGhostEyePainter oldDelegate) => oldDelegate.color != color;
}

class _VorX1DemoPanel extends StatefulWidget {
  const _VorX1DemoPanel({required this.exerciseId});

  final String exerciseId;

  @override
  State<_VorX1DemoPanel> createState() => _VorX1DemoPanelState();
}

class _VorX1DemoPanelState extends State<_VorX1DemoPanel> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDiagonal = widget.exerciseId.contains('diagonal') || widget.exerciseId.contains('diag');
    final isVertical = widget.exerciseId.contains('vertical') || widget.exerciseId.contains('up_down') || widget.exerciseId.contains('up-down');
    final axis = isDiagonal ? _MovementAxis.diagonal : (isVertical ? _MovementAxis.vertical : _MovementAxis.horizontal);
    return Container(
      height: 220,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.2)),
      ),
      child: Stack(
        children: [
          const Center(child: Text('A', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, fontFamily: 'Arial'))),
          Positioned(
            left: 0,
            right: 0,
            bottom: 18,
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) {
                  // Match the original intent of the old `_HeadGuide`: this is a *movement demo*.
                  // Use the same ping-pong controller value to drive Dr. Brain’s head-turn illusion.
                final eased = Curves.easeInOutSine.transform(_c.value);
                // Targeted correction: keep the intro animation/timing, but ensure the UP phase uses
                // the non-tilted "Up Straight Ahead" head asset.
                // Down phase may remain the appropriate down visual.
                final head = axis == _MovementAxis.vertical
                    ? Transform.translate(
                        offset: Offset(0, lerpDouble(4, -4, eased) ?? 0),
                        child: Image.asset(
                          eased >= 0.5 ? 'assets/images/Dr._Brain_Head_Up_Straight_Ahead.png' : 'assets/images/Dr._Brain_Head_Down.png',
                          width: 70,
                          height: 70,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.high,
                        ),
                      )
                    : _DrBrainGuide(size: 70, axis: axis, progress: eased, diagonalLowLeftHighRight: false);

                final leftIcon = isVertical
                    ? Icons.keyboard_arrow_up_rounded
                    : (isDiagonal ? Icons.north_west_rounded : Icons.arrow_back_ios_new_rounded);
                final rightIcon = isVertical
                    ? Icons.keyboard_arrow_down_rounded
                    : (isDiagonal ? Icons.south_east_rounded : Icons.arrow_forward_ios_rounded);

                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(leftIcon, color: theme.colorScheme.onSurfaceVariant),
                    const SizedBox(width: 10),
                    head,
                    const SizedBox(width: 12),
                    Text('turn head', style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                    const SizedBox(width: 12),
                    Icon(rightIcon, color: theme.colorScheme.onSurfaceVariant),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TandemSetupPanel extends StatelessWidget {
  const _TandemSetupPanel();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: AspectRatio(
                  aspectRatio: 1.6,
                  child: CustomPaint(painter: _FootprintPainter(color: theme.colorScheme.primary.withValues(alpha: 0.22))),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AspectRatio(
                  aspectRatio: 1.6,
                  child: CustomPaint(painter: _CornerSafetyPainter(accent: theme.colorScheme.primary.withValues(alpha: 0.35))),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Set up safely: corner + chair in front.\nArms crossed, heel-to-toe.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

enum _FootprintMode { tandem, semiTandem, feetTogether, singleLeg, walking }

class _FootprintPainter extends CustomPainter {
  const _FootprintPainter({required this.color, this.mode = _FootprintMode.tandem});
  final Color color;
  final _FootprintMode mode;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color;
    // Simple “block footprints” that adapt to stance.
    void drawFoot({required double left, required double top, required double w, required double h}) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(left, top, w, h), const Radius.circular(24)), p);
    }

    final fw = size.width * 0.22;
    final fh = size.height * 0.72;
    final top = size.height * 0.12;

    switch (mode) {
      case _FootprintMode.feetTogether:
        drawFoot(left: size.width * 0.30, top: top, w: fw, h: fh);
        drawFoot(left: size.width * 0.54, top: top, w: fw, h: fh);
      case _FootprintMode.semiTandem:
        drawFoot(left: size.width * 0.32, top: top + size.height * 0.06, w: fw, h: fh);
        drawFoot(left: size.width * 0.52, top: top, w: fw, h: fh);
      case _FootprintMode.tandem:
        drawFoot(left: size.width * 0.40, top: top + size.height * 0.02, w: fw, h: fh);
        drawFoot(left: size.width * 0.40, top: top - size.height * 0.08, w: fw, h: fh);
      case _FootprintMode.singleLeg:
        drawFoot(left: size.width * 0.44, top: top, w: fw, h: fh);
      case _FootprintMode.walking:
        drawFoot(left: size.width * 0.30, top: top + size.height * 0.08, w: fw, h: fh);
        drawFoot(left: size.width * 0.54, top: top - size.height * 0.02, w: fw, h: fh);
    }
  }

  @override
  bool shouldRepaint(covariant _FootprintPainter oldDelegate) => oldDelegate.color != color || oldDelegate.mode != mode;
}

class _CornerSafetyPainter extends CustomPainter {
  const _CornerSafetyPainter({required this.accent});
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final wall = Paint()..color = accent;
    final person = Paint()..color = accent.withValues(alpha: 0.85);

    canvas.drawRect(Rect.fromLTWH(0, 0, size.width * 0.12, size.height), wall);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height * 0.12), wall);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.62, size.height * 0.58, size.width * 0.26, size.height * 0.18),
        const Radius.circular(12),
      ),
      wall,
    );

    final cx = size.width * 0.38;
    final cy = size.height * 0.54;
    canvas.drawCircle(Offset(cx, cy - 32), 14, person);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(cx - 12, cy - 14, 24, 52), const Radius.circular(12)),
      person,
    );
    final arm = Paint()
      ..color = accent.withValues(alpha: 0.75)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(cx - 18, cy + 2), Offset(cx + 18, cy - 10), arm);
    canvas.drawLine(Offset(cx - 18, cy - 10), Offset(cx + 18, cy + 2), arm);
  }

  @override
  bool shouldRepaint(covariant _CornerSafetyPainter oldDelegate) => oldDelegate.accent != accent;
}

class _RepTimerScaffold extends StatefulWidget {
  final String title;
  final String exerciseId;
  final int repSeconds;
  final int totalReps;
  final Widget header;
  final String instructionTitle;
  final List<String> instructions;
  final bool showMetronome;
  final int metronomeBpm;

  const _RepTimerScaffold({
    required this.title,
    required this.exerciseId,
    required this.repSeconds,
    required this.totalReps,
    required this.header,
    required this.instructionTitle,
    required this.instructions,
    required this.showMetronome,
    this.metronomeBpm = 60,
  });

  @override
  State<_RepTimerScaffold> createState() => _RepTimerScaffoldState();
}

class _RepTimerScaffoldState extends State<_RepTimerScaffold> {
  Timer? _repTimer;
  Timer? _metronome;
  int _rep = 1;
  int _remaining = 0;
  bool _running = false;

  bool get _audioEnabled => context.read<AppState>().userProfile.audioCuesEnabled;

  @override
  void initState() {
    super.initState();
    _remaining = widget.repSeconds;
  }

  @override
  void dispose() {
    _repTimer?.cancel();
    _metronome?.cancel();
    super.dispose();
  }

  void _start() {
    if (_running) return;
    setState(() => _running = true);
    if (widget.showMetronome) _startMetronome();

    _repTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_remaining > 0) {
        setState(() => _remaining--);
        return;
      }

      _repTimer?.cancel();
      _metronome?.cancel();
      if (_audioEnabled) SystemSound.play(SystemSoundType.alert);

      if (_rep >= widget.totalReps) {
        setState(() => _running = false);
        return;
      }

      setState(() {
        _rep += 1;
        _remaining = widget.repSeconds;
        _running = false;
      });
    });
  }

  void _pause() {
    _repTimer?.cancel();
    _metronome?.cancel();
    setState(() => _running = false);
  }

  void _startMetronome() {
    if (!_audioEnabled) return;
    final intervalMs = (60000 / widget.metronomeBpm).round().clamp(250, 2000);
    _metronome?.cancel();
    _MetronomeSound.instance.playClick();
    _metronome = Timer.periodic(Duration(milliseconds: intervalMs), (_) {
      _MetronomeSound.instance.playClick();
    });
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

  String _format(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isCompleted = context.watch<AppState>().isExerciseCompleted(widget.exerciseId);

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: Padding(
          padding: AppSpacing.paddingXl,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              widget.header,
              const SizedBox(height: AppSpacing.lg),
              Expanded(
                child: Container(
                  padding: AppSpacing.paddingLg,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.2)),
                  ),
                  child: ListView(
                    children: [
                      Row(
                        children: [
                          Text(
                            widget.instructionTitle,
                            style: context.textStyles.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Rep $_rep / ${widget.totalReps}',
                              style: context.textStyles.labelLarge?.copyWith(
                                color: theme.colorScheme.onPrimaryContainer,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      for (final line in widget.instructions)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '• ',
                                style: context.textStyles.titleMedium?.copyWith(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Expanded(child: Text(line, style: context.textStyles.bodyLarge)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Center(
                child: Text(
                  _format(_remaining),
                  style: context.textStyles.displayLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: _remaining == 0 ? Colors.green : theme.colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  SizedBox(
                    height: 64,
                    width: 140,
                    child: OutlinedButton(
                      onPressed: _remaining == 0 ? null : (_running ? _pause : _start),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: theme.colorScheme.primary, width: 2),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
                      ),
                      child: Text(
                        _running ? 'Pause' : 'Start',
                        style: context.textStyles.titleLarge?.copyWith(color: theme.colorScheme.primary),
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
                        foregroundColor: theme.colorScheme.onPrimary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
                      ),
                      child: Text(
                        isCompleted ? 'Done' : 'Mark Complete',
                        style: context.textStyles.titleMedium?.copyWith(color: theme.colorScheme.onPrimary, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
          ),
        ),
      ),
    );
  }
}

class _TargetPanel extends StatelessWidget {
  final String letter;
  final double fontSize;

  const _TargetPanel({required this.letter, required this.fontSize});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: 220,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.15)),
      ),
      child: Center(
        child: Text(
          letter,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w800,
            fontFamilyFallback: const ['Arial', 'Times New Roman'],
            color: theme.colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}

class _BalanceAnimationPanel extends StatefulWidget {
  const _BalanceAnimationPanel();

  @override
  State<_BalanceAnimationPanel> createState() => _BalanceAnimationPanelState();
}

class _BalanceAnimationPanelState extends State<_BalanceAnimationPanel> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: 220,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.15)),
      ),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = Curves.easeInOut.transform(_controller.value);
          final dx = lerpDouble(-18, 18, t)!;
          return Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                bottom: 54,
                child: Transform.translate(
                  offset: Offset(-30 + dx, 0),
                  child: Icon(Icons.directions_walk, size: 54, color: theme.colorScheme.primary),
                ),
              ),
              Positioned(
                bottom: 54,
                child: Transform.translate(
                  offset: Offset(30 - dx, 0),
                  child: Icon(Icons.directions_walk, size: 54, color: theme.colorScheme.primary.withValues(alpha: 0.5)),
                ),
              ),
              Positioned(
                top: 14,
                child: Text(
                  'Tandem stance (heel-to-toe)',
                  style: context.textStyles.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _VorX1VisualPanel extends StatefulWidget {
  const _VorX1VisualPanel();

  @override
  State<_VorX1VisualPanel> createState() => _VorX1VisualPanelState();
}

class _VorX1VisualPanelState extends State<_VorX1VisualPanel> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat(reverse: true);
  final List<_GhostPoint> _trail = [];

  @override
  void initState() {
    super.initState();
    _controller.addListener(_tick);
  }

  void _tick() {
    final now = DateTime.now();
    final t = Curves.easeInOut.transform(_controller.value);
    final x = lerpDouble(-70, 70, t)!;
    _trail.add(_GhostPoint(offset: Offset(x, 0), timestamp: now));
    final cutoff = now.subtract(const Duration(seconds: 10));
    _trail.removeWhere((p) => p.timestamp.isBefore(cutoff));
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_tick);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: 220,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.15)),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            painter: _GhostTrailPainter(points: List.unmodifiable(_trail), baseColor: Colors.lightBlue),
            child: const SizedBox.expand(),
          ),
          Positioned(
            top: 14,
            child: Text(
              'Keep eyes on the letter',
              style: context.textStyles.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
          Center(
            child: Text(
              'A',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                fontFamily: 'Arial',
                fontFamilyFallback: const ['Arial', 'Times New Roman'],
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
          AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = Curves.easeInOut.transform(_controller.value);
              final x = lerpDouble(-70, 70, t)!;
              return Transform.translate(
                offset: Offset(x, 70),
                child: Container(
                  height: 36,
                  width: 36,
                  decoration: BoxDecoration(
                    color: Colors.lightBlue.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.lightBlue.withValues(alpha: 0.45), width: 2),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _GhostPoint {
  final Offset offset;
  final DateTime timestamp;

  const _GhostPoint({required this.offset, required this.timestamp});
}

class _GhostTrailPainter extends CustomPainter {
  final List<_GhostPoint> points;
  final Color baseColor;

  const _GhostTrailPainter({required this.points, required this.baseColor});

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final now = DateTime.now();
    final center = Offset(size.width / 2, size.height / 2 + 70);
    for (final p in points) {
      final ageMs = now.difference(p.timestamp).inMilliseconds;
      final t = (ageMs / 10000).clamp(0.0, 1.0);
      final alpha = (1.0 - t) * 0.22;
      final paint = Paint()..color = baseColor.withValues(alpha: alpha);
      canvas.drawCircle(center + p.offset, 14, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _GhostTrailPainter oldDelegate) => true;
}
