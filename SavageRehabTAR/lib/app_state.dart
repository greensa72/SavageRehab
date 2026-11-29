import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:savage_rehab_for_concussion/storage/local_store.dart';

enum ExerciseType { aerobic, visual, vestibular, balance, cognitive }

class AppProgressionTracks {
  static const aerobic = 'aerobic';
  static const visual = 'visual';
  static const vestibular = 'vestibular';
  static const balance = 'balance';
}

enum SymptomType {
  headache,
  dizziness,
  nausea,
  brainFog,
  concentration,
  balance,
  vision,
}

extension SymptomTypeX on SymptomType {
  String get label {
    switch (this) {
      case SymptomType.headache:
        return 'Headache';
      case SymptomType.dizziness:
        return 'Dizziness';
      case SymptomType.nausea:
        return 'Nausea';
      case SymptomType.brainFog:
        return 'Brain fog';
      case SymptomType.concentration:
        return 'Concentration';
      case SymptomType.balance:
        return 'Balance';
      case SymptomType.vision:
        return 'Vision';
    }
  }

  String get storageKey => name;

  static SymptomType? tryParse(String value) {
    for (final s in SymptomType.values) {
      if (s.name == value) return s;
    }
    return null;
  }
}

class UserProfile {
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Starting point for aerobic work.
  final int aerobicMinutes;

  /// Default balance hold time.
  final int balanceHoldSeconds;

  /// Whether the user prefers sound cues.
  final bool audioCuesEnabled;

  /// Aerobic setup (equipment + preferences).
  final bool aerobicSetupComplete;
  /// Used to invalidate previous onboarding flows when copy/steps change.
  final int aerobicSetupVersion;
  final Set<String> aerobicEquipment;
  final Set<String> aerobicPreferredActivities; // walk | bike | run
  final String aerobicProgressMode; // hr | time

  const UserProfile({
    required this.createdAt,
    required this.updatedAt,
    required this.aerobicMinutes,
    required this.balanceHoldSeconds,
    required this.audioCuesEnabled,
    required this.aerobicSetupComplete,
    required this.aerobicSetupVersion,
    required this.aerobicEquipment,
    required this.aerobicPreferredActivities,
    required this.aerobicProgressMode,
  });

  factory UserProfile.defaults() {
    final now = DateTime.now();
    return UserProfile(
      createdAt: now,
      updatedAt: now,
      aerobicMinutes: 10,
      balanceHoldSeconds: 30,
      audioCuesEnabled: true,
      aerobicSetupComplete: false,
      aerobicSetupVersion: 0,
      aerobicEquipment: const {},
      aerobicPreferredActivities: const {'walk'},
      aerobicProgressMode: 'hr',
    );
  }

  UserProfile copyWith({
    DateTime? createdAt,
    DateTime? updatedAt,
    int? aerobicMinutes,
    int? balanceHoldSeconds,
    bool? audioCuesEnabled,
    bool? aerobicSetupComplete,
    int? aerobicSetupVersion,
    Set<String>? aerobicEquipment,
    Set<String>? aerobicPreferredActivities,
    String? aerobicProgressMode,
  }) {
    return UserProfile(
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      aerobicMinutes: aerobicMinutes ?? this.aerobicMinutes,
      balanceHoldSeconds: balanceHoldSeconds ?? this.balanceHoldSeconds,
      audioCuesEnabled: audioCuesEnabled ?? this.audioCuesEnabled,
      aerobicSetupComplete: aerobicSetupComplete ?? this.aerobicSetupComplete,
      aerobicSetupVersion: aerobicSetupVersion ?? this.aerobicSetupVersion,
      aerobicEquipment: aerobicEquipment ?? this.aerobicEquipment,
      aerobicPreferredActivities: aerobicPreferredActivities ?? this.aerobicPreferredActivities,
      aerobicProgressMode: aerobicProgressMode ?? this.aerobicProgressMode,
    );
  }

  Map<String, dynamic> toJson() => {
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'aerobicMinutes': aerobicMinutes,
    'balanceHoldSeconds': balanceHoldSeconds,
    'audioCuesEnabled': audioCuesEnabled,
    'aerobicSetupComplete': aerobicSetupComplete,
    'aerobicSetupVersion': aerobicSetupVersion,
    'aerobicEquipment': aerobicEquipment.toList(),
    'aerobicPreferredActivities': aerobicPreferredActivities.toList(),
    'aerobicProgressMode': aerobicProgressMode,
  };

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    DateTime parseDate(String key) {
      final raw = json[key];
      if (raw is String) return DateTime.tryParse(raw) ?? DateTime.now();
      return DateTime.now();
    }

    return UserProfile(
      createdAt: parseDate('createdAt'),
      updatedAt: parseDate('updatedAt'),
      aerobicMinutes: (json['aerobicMinutes'] as num?)?.toInt() ?? 10,
      balanceHoldSeconds: (json['balanceHoldSeconds'] as num?)?.toInt() ?? 30,
      audioCuesEnabled: json['audioCuesEnabled'] as bool? ?? true,
      aerobicSetupComplete: json['aerobicSetupComplete'] as bool? ?? false,
      aerobicSetupVersion: (json['aerobicSetupVersion'] as num?)?.toInt() ?? 0,
      aerobicEquipment: ((json['aerobicEquipment'] as List?)?.whereType<String>().toSet()) ?? <String>{},
      aerobicPreferredActivities: (() {
        final rawList = (json['aerobicPreferredActivities'] as List?)?.whereType<String>().toSet();
        if (rawList != null && rawList.isNotEmpty) return rawList;
        // Back-compat: older builds stored a single string.
        final rawSingle = json['aerobicPreferredActivity'] as String?;
        if (rawSingle != null && rawSingle.isNotEmpty) return {rawSingle};
        return <String>{'walk'};
      })(),
      aerobicProgressMode: json['aerobicProgressMode'] as String? ?? 'hr',
    );
  }
}

/// Bump this when the aerobic intro/setup deck changes.
const int kAerobicSetupVersion = 2;

class AerobicEquipmentKeys {
  static const hrMonitor = 'hr_monitor';
  static const treadmill = 'treadmill';
  static const stationaryBike = 'stationary_bike';
  static const outsideBike = 'outside_bike';
}


class Exercise {
  final String id;
  final String title;
  final String description;
  final ExerciseType type;
  final int durationSeconds;
  final List<String> instructions;

  Exercise({
    required this.id,
    required this.title,
    required this.description,
    required this.type,
    required this.durationSeconds,
    required this.instructions,
  });

  Exercise copyWith({
    String? id,
    String? title,
    String? description,
    ExerciseType? type,
    int? durationSeconds,
    List<String>? instructions,
  }) {
    return Exercise(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      type: type ?? this.type,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      instructions: instructions ?? this.instructions,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'type': type.name,
    'durationSeconds': durationSeconds,
    'instructions': instructions,
  };

  factory Exercise.fromJson(Map<String, dynamic> json) {
    final typeStr = json['type'] as String?;
    final type = ExerciseType.values.firstWhere(
      (t) => t.name == typeStr,
      orElse: () => ExerciseType.cognitive,
    );

    return Exercise(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      type: type,
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
      instructions: (json['instructions'] as List?)?.whereType<String>().toList() ?? const [],
    );
  }
}

class DailyPlan {
  final DateTime date;
  final List<Exercise> exercises;
  final Set<String> completedExerciseIds;

  DailyPlan({
    required this.date,
    required this.exercises,
    Set<String>? completedExerciseIds,
  }) : completedExerciseIds = completedExerciseIds ?? {};

  bool get isFullyCompleted => completedExerciseIds.length == exercises.length;
  double get progress => exercises.isEmpty ? 0 : completedExerciseIds.length / exercises.length;

  DailyPlan copyWith({
    DateTime? date,
    List<Exercise>? exercises,
    Set<String>? completedExerciseIds,
  }) {
    return DailyPlan(
      date: date ?? this.date,
      exercises: exercises ?? this.exercises,
      completedExerciseIds: completedExerciseIds ?? this.completedExerciseIds,
    );
  }

  Map<String, dynamic> toJson() => {
    'date': date.toIso8601String(),
    'exercises': exercises.map((e) => e.toJson()).toList(),
    'completedExerciseIds': completedExerciseIds.toList(),
  };

  factory DailyPlan.fromJson(Map<String, dynamic> json) {
    final rawExercises = (json['exercises'] as List?)?.whereType<Map>().toList() ?? const [];
    return DailyPlan(
      date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
      exercises: rawExercises.map((e) => Exercise.fromJson(Map<String, dynamic>.from(e))).toList(),
      completedExerciseIds: ((json['completedExerciseIds'] as List?)?.whereType<String>().toSet()) ?? <String>{},
    );
  }
}

class SymptomLog {
  final DateTime date;
  final int score;
  final Set<SymptomType> symptoms;
  final DateTime createdAt;
  final DateTime updatedAt;

  SymptomLog({
    required this.date,
    required this.score,
    required this.symptoms,
    required this.createdAt,
    required this.updatedAt,
  });

  SymptomLog copyWith({
    DateTime? date,
    int? score,
    Set<SymptomType>? symptoms,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return SymptomLog(
      date: date ?? this.date,
      score: score ?? this.score,
      symptoms: symptoms ?? this.symptoms,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'date': date.toIso8601String(),
    'score': score,
    'symptoms': symptoms.map((s) => s.storageKey).toList(),
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory SymptomLog.fromJson(Map<String, dynamic> json) {
    final symptomsRaw = (json['symptoms'] as List?)?.whereType<String>().toList() ?? const [];
    final symptoms = <SymptomType>{
      for (final s in symptomsRaw)
        if (SymptomTypeX.tryParse(s) != null) SymptomTypeX.tryParse(s)!,
    };

    final now = DateTime.now();
    final createdAt = DateTime.tryParse(json['createdAt'] as String? ?? '') ?? now;
    final updatedAt = DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? now;

    return SymptomLog(
      date: DateTime.tryParse(json['date'] as String? ?? '') ?? now,
      score: (json['score'] as num?)?.toInt() ?? 0,
      symptoms: symptoms,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}

class Article {
  final String id;
  final String title;
  final String content;

  Article({
    required this.id,
    required this.title,
    required this.content,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'content': content,
  };

  factory Article.fromJson(Map<String, dynamic> json) => Article(
    id: json['id'] as String? ?? '',
    title: json['title'] as String? ?? '',
    content: json['content'] as String? ?? '',
  );
}

class AppState extends ChangeNotifier {
  static const _prefsKeySymptomLogs = 'symptom_logs_v1';
  static const _prefsKeyTodayPlan = 'today_plan_v1';
  static const _prefsKeyOnboardingComplete = 'onboarding_complete_v1';
  static const _prefsKeyUserProfile = 'user_profile_v1';
  static const _prefsKeyRestEarlyCounts = 'rest_early_counts_v1';
  static const _prefsKeyProgressionState = 'progression_state_v1';
  static const _prefsKeyVestibularBpm = 'vestibular_bpm_v1';

  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  bool _onboardingComplete = false;
  bool get onboardingComplete => _onboardingComplete;

  UserProfile _userProfile = UserProfile.defaults();
  UserProfile get userProfile => _userProfile;

  bool get isAerobicSetupComplete => _userProfile.aerobicSetupComplete && _userProfile.aerobicSetupVersion == kAerobicSetupVersion;

  Future<void> resetAerobicSetupForTesting() async {
    _userProfile = _userProfile.copyWith(aerobicSetupComplete: false, aerobicSetupVersion: 0, aerobicEquipment: <String>{}, aerobicPreferredActivities: <String>{'walk'}, aerobicProgressMode: 'hr', updatedAt: DateTime.now());
    await _saveProfileAndOnboarding();
    notifyListeners();
  }

  // Symptom logs
  final List<SymptomLog> _symptomLogs = [];
  List<SymptomLog> get symptomLogs => List.unmodifiable(_symptomLogs);

  // Daily plan
  DailyPlan? _todayPlan;
  DailyPlan? get todayPlan => _todayPlan;

  late Map<String, Exercise> _exerciseCatalog;

  final Map<String, int> _restEarlyCounts = {};
  Map<String, int> get restEarlyCounts => Map.unmodifiable(_restEarlyCounts);

  final Map<String, int> _vestibularBpmByExerciseId = {};
  int getVestibularBpm(String exerciseId, {int defaultBpm = 60}) => _vestibularBpmByExerciseId[exerciseId] ?? defaultBpm;

  // Visual exercises use the same 60→80→100→120 bpm pacing rules.
  int getVisualBpm(String exerciseId, {int defaultBpm = 60}) => _vestibularBpmByExerciseId[exerciseId] ?? defaultBpm;

  int getExerciseBpm(String exerciseId, {int defaultBpm = 60}) => _vestibularBpmByExerciseId[exerciseId] ?? defaultBpm;

  final Map<String, int> _bpmSuccessStreakByExerciseId = {};

  Future<void> setVestibularBpm(String exerciseId, int bpm) async {
    _vestibularBpmByExerciseId[exerciseId] = bpm.clamp(60, 120);
    try {
      await _store.setString(_prefsKeyVestibularBpm, jsonEncode(_vestibularBpmByExerciseId));
    } catch (e) {
      debugPrint('Failed to save vestibular bpm: $e');
    }
  }

  Future<void> setExerciseBpm(String exerciseId, int bpm) => setVestibularBpm(exerciseId, bpm);

  /// Applies the 60→80→100→120 rule.
  /// - If symptoms spike (after>7 OR delta>4): reduce by 20 bpm and reset success streak.
  /// - If symptoms are stable (delta < 2 and after<=7): increase by 20 bpm (max 120).
  int updateExerciseBpmAfterRep({required String exerciseId, required int beforeScore, required int afterScore}) {
    final delta = afterScore - beforeScore;
    final current = getExerciseBpm(exerciseId, defaultBpm: 60);

    final spiked = afterScore > 7 || delta > 4;
    if (spiked) {
      _bpmSuccessStreakByExerciseId[exerciseId] = 0;
      final next = (current - 20).clamp(60, 120);
      _vestibularBpmByExerciseId[exerciseId] = next;
      return next;
    }

    if (delta < 2 && afterScore <= 7) {
      final next = (current + 20).clamp(60, 120);
      _vestibularBpmByExerciseId[exerciseId] = next;
      _bpmSuccessStreakByExerciseId[exerciseId] = 0;
      return next;
    }

    _vestibularBpmByExerciseId[exerciseId] = current;
    _bpmSuccessStreakByExerciseId[exerciseId] = 0;
    return current;
  }

  final Map<String, int> _recommendedLevelByTrack = {
    AppProgressionTracks.aerobic: 1,
    AppProgressionTracks.visual: 1,
    AppProgressionTracks.vestibular: 1,
    AppProgressionTracks.balance: 1,
  };

  final Map<String, int> _stableSafeCompletionsByTrack = {
    AppProgressionTracks.aerobic: 0,
    AppProgressionTracks.visual: 0,
    AppProgressionTracks.vestibular: 0,
    AppProgressionTracks.balance: 0,
  };

  // Cap: do not advance more than +3 levels in a single day (per track).
  final Map<String, int> _advancedCountTodayByTrack = {
    AppProgressionTracks.aerobic: 0,
    AppProgressionTracks.visual: 0,
    AppProgressionTracks.vestibular: 0,
    AppProgressionTracks.balance: 0,
  };
  int _advancedDayKey = 0;

  int getRecommendedLevel(String trackKey) => _recommendedLevelByTrack[trackKey] ?? 1;

  // Education
  final List<Article> _articles = _defaultArticles;
  List<Article> get articles => List.unmodifiable(_articles);

  /// Returns 1-3 daily education picks (deterministic by date, rotates topics).
  List<Article> getDailyEducationPicks({int maxCount = 3}) {
    final list = articles;
    if (list.isEmpty) return const [];
    final now = DateTime.now();
    final dayIndex = DateTime(now.year, now.month, now.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
    final count = maxCount.clamp(1, 3);

    // Rotate starting point by day to avoid “always the same first topic”.
    final start = dayIndex % list.length;
    final picks = <Article>[];
    for (var i = 0; i < count; i++) {
      picks.add(list[(start + i) % list.length]);
    }
    return picks;
  }

  AppState() {
    _initialize();
  }

  final LocalStore _store = createLocalStore();

  Future<void> _initialize() async {
    await _loadFromDisk();
    _exerciseCatalog = _buildExerciseCatalog(_userProfile);
    _initializeTodayPlan();
    _isInitialized = true;
    notifyListeners();
  }

  Exercise? getExerciseById(String exerciseId) {
    final fromPlan = _todayPlan?.exercises.where((e) => e.id == exerciseId).toList();
    if (fromPlan != null && fromPlan.isNotEmpty) return fromPlan.first;
    final fromCatalog = _exerciseCatalog[exerciseId];
    if (fromCatalog != null) return fromCatalog;
    return _buildDynamicExercise(exerciseId);
  }

  Exercise? _buildDynamicExercise(String id) {
    // Allows the library to show many progressions before we fully bake them into the daily plan.
    if (id.startsWith('ex_vest_')) {
      final pretty = id.replaceFirst('ex_vest_', '').replaceAll('_', ' ');
      return Exercise(
        id: id,
        title: pretty.toUpperCase().replaceFirst('VORX', 'VOR x'),
        description: 'Vestibular exercise',
        type: ExerciseType.vestibular,
        durationSeconds: 90,
        instructions: const [],
      );
    }
    if (id.startsWith('ex_vis_')) {
      final pretty = id.replaceFirst('ex_vis_', '').replaceAll('_', ' ');
      return Exercise(
        id: id,
        title: pretty.toUpperCase(),
        description: 'Visual exercise',
        type: ExerciseType.visual,
        durationSeconds: 90,
        instructions: const [],
      );
    }
    if (id.startsWith('ex_bal_')) {
      final label = id
          .replaceFirst('ex_bal_', '')
          .replaceAll('_busy', '')
          .replaceAll('_', ' ')
          .trim();
      final pretty = label.isEmpty ? 'Balance' : 'Balance — $label';
      return Exercise(
        id: id,
        title: pretty,
        description: 'Balance exercise',
        type: ExerciseType.balance,
        durationSeconds: userProfile.balanceHoldSeconds * 3,
        instructions: const [],
      );
    }
    if (id.startsWith('ex_aero_')) {
      return Exercise(
        id: id,
        title: 'Aerobic',
        description: 'Aerobic exercise',
        type: ExerciseType.aerobic,
        durationSeconds: userProfile.aerobicMinutes * 60,
        instructions: const [],
      );
    }
    return null;
  }

  Future<void> _loadFromDisk() async {
    try {
      await _store.init();

      _onboardingComplete = _store.getBool(_prefsKeyOnboardingComplete) ?? false;

      final profileStr = _store.getString(_prefsKeyUserProfile);
      if (profileStr != null) {
        final jsonMap = jsonDecode(profileStr);
        if (jsonMap is Map<String, dynamic>) {
          _userProfile = UserProfile.fromJson(jsonMap);
        }
      }

      final logsStr = _store.getString(_prefsKeySymptomLogs);
      if (logsStr != null) {
        final decoded = jsonDecode(logsStr);
        if (decoded is List) {
          _symptomLogs
            ..clear()
            ..addAll(
              decoded
                .whereType<Map>()
                .map((e) => SymptomLog.fromJson(Map<String, dynamic>.from(e)))
                .where((e) => e.date.year > 2000),
            );
        }
      }

      final planStr = _store.getString(_prefsKeyTodayPlan);
      if (planStr != null) {
        final decoded = jsonDecode(planStr);
        if (decoded is Map<String, dynamic>) {
          final storedPlan = DailyPlan.fromJson(decoded);
          // Only keep if it is for today; otherwise we regenerate.
          final now = DateTime.now();
          final today = DateTime(now.year, now.month, now.day);
          if (_sameDay(storedPlan.date, today)) {
            _todayPlan = storedPlan;
          }
        }
      }

      final restStr = _store.getString(_prefsKeyRestEarlyCounts);
      if (restStr != null) {
        final decoded = jsonDecode(restStr);
        if (decoded is Map) {
          _restEarlyCounts
            ..clear()
            ..addAll(decoded.map((k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0)));
        }
      }

      final progStr = _store.getString(_prefsKeyProgressionState);
      if (progStr != null) {
        final decoded = jsonDecode(progStr);
        if (decoded is Map) {
          final levels = decoded['levels'];
          if (levels is Map) {
            for (final entry in levels.entries) {
              final k = entry.key.toString();
              final v = (entry.value as num?)?.toInt();
              if (v != null && v >= 1) _recommendedLevelByTrack[k] = v;
            }
          }
          final stable = decoded['stable'];
          if (stable is Map) {
            for (final entry in stable.entries) {
              final k = entry.key.toString();
              final v = (entry.value as num?)?.toInt();
              if (v != null && v >= 0) _stableSafeCompletionsByTrack[k] = v;
            }
          }

          final dayKey = (decoded['dayKey'] as num?)?.toInt();
          if (dayKey != null) _advancedDayKey = dayKey;
          final adv = decoded['advancedToday'];
          if (adv is Map) {
            for (final entry in adv.entries) {
              final k = entry.key.toString();
              final v = (entry.value as num?)?.toInt();
              if (v != null && v >= 0) _advancedCountTodayByTrack[k] = v;
            }
          }
        }
      }

      final bpmStr = _store.getString(_prefsKeyVestibularBpm);
      if (bpmStr != null) {
        final decoded = jsonDecode(bpmStr);
        if (decoded is Map) {
          _vestibularBpmByExerciseId
            ..clear()
            ..addAll(decoded.map((k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 60)));
        }
      }
    } catch (e) {
      debugPrint('Failed to load local data: $e');
      // Keep defaults.
    }
  }

  Future<void> _saveProgressionState() async {
    try {
      final now = DateTime.now();
      final dayKey = DateTime(now.year, now.month, now.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
      final encoded = jsonEncode({
        'levels': _recommendedLevelByTrack,
        'stable': _stableSafeCompletionsByTrack,
        'dayKey': dayKey,
        'advancedToday': _advancedCountTodayByTrack,
      });
      await _store.setString(_prefsKeyProgressionState, encoded);
    } catch (e) {
      debugPrint('Failed to save progression state: $e');
    }
  }

  void _rollDayIfNeeded() {
    final now = DateTime.now();
    final dayKey = DateTime(now.year, now.month, now.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
    if (_advancedDayKey != dayKey) {
      _advancedDayKey = dayKey;
      for (final k in _advancedCountTodayByTrack.keys.toList()) {
        _advancedCountTodayByTrack[k] = 0;
      }
    }
  }

  Future<void> _saveRestEarlyCounts() async {
    try {
      await _store.setString(_prefsKeyRestEarlyCounts, jsonEncode(_restEarlyCounts));
    } catch (e) {
      debugPrint('Failed to save rest-early counts: $e');
    }
  }

  Future<void> _saveSymptomLogs() async {
    try {
      final encoded = jsonEncode(_symptomLogs.map((e) => e.toJson()).toList());
      await _store.setString(_prefsKeySymptomLogs, encoded);
    } catch (e) {
      debugPrint('Failed to save symptom logs: $e');
    }
  }

  Future<void> _saveTodayPlan() async {
    try {
      final plan = _todayPlan;
      if (plan == null) return;
      await _store.setString(_prefsKeyTodayPlan, jsonEncode(plan.toJson()));
    } catch (e) {
      debugPrint('Failed to save today plan: $e');
    }
  }

  Future<void> _saveProfileAndOnboarding() async {
    try {
      await _store.setBool(_prefsKeyOnboardingComplete, _onboardingComplete);
      await _store.setString(_prefsKeyUserProfile, jsonEncode(_userProfile.toJson()));
    } catch (e) {
      debugPrint('Failed to save profile/onboarding: $e');
    }
  }

  bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  void _initializeTodayPlan() {
    if (_todayPlan != null) {
      // Already loaded from disk.
      return;
    }
    final now = DateTime.now();
    final aerobicMinutes = _userProfile.aerobicMinutes;
    final balanceHoldSeconds = _userProfile.balanceHoldSeconds;
    _todayPlan = DailyPlan(
      date: DateTime(now.year, now.month, now.day),
      exercises: [
        _exerciseCatalog['ex_aero_1']!.copyWith(durationSeconds: aerobicMinutes * 60),
        _exerciseCatalog['ex_vis_1']!,
        _exerciseCatalog['ex_vest_1']!,
        _exerciseCatalog['ex_bal_1']!.copyWith(durationSeconds: balanceHoldSeconds),
      ],
    );
    // Best-effort save.
    unawaited(_saveTodayPlan());
  }

  Future<void> completeOnboarding(UserProfile profile) async {
    _userProfile = profile.copyWith(updatedAt: DateTime.now());
    _onboardingComplete = true;
    _exerciseCatalog = _buildExerciseCatalog(_userProfile);
    // Regenerate plan with personalization.
    _todayPlan = null;
    _initializeTodayPlan();
    await _saveProfileAndOnboarding();
    notifyListeners();
  }

  Future<void> setAudioCuesEnabled(bool enabled) async {
    _userProfile = _userProfile.copyWith(audioCuesEnabled: enabled, updatedAt: DateTime.now());
    await _saveProfileAndOnboarding();
    notifyListeners();
  }

  Future<SymptomLog> logSymptom({required int score, required Set<SymptomType> symptoms}) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    SymptomLog? latest;
    
    // Check if logged today, replace if so
    final existingIndex = _symptomLogs.indexWhere((log) => 
      log.date.year == today.year && log.date.month == today.month && log.date.day == today.day
    );

    if (existingIndex >= 0) {
      final existing = _symptomLogs[existingIndex];
      latest = existing.copyWith(
        score: score,
        symptoms: symptoms,
        updatedAt: DateTime.now(),
      );
      _symptomLogs[existingIndex] = latest;
    } else {
      final created = DateTime.now();
      latest = SymptomLog(
          date: today,
          score: score,
          symptoms: symptoms,
          createdAt: created,
          updatedAt: created,
        );
      _symptomLogs.add(latest);
    }

    // Sort logs by date
    _symptomLogs.sort((a, b) => a.date.compareTo(b.date));
    await _saveSymptomLogs();
    notifyListeners();
    return latest;
  }

  SymptomLog? getSymptomForToday() {
    final now = DateTime.now();
    try {
      return _symptomLogs.firstWhere((log) => 
        log.date.year == now.year && log.date.month == now.month && log.date.day == now.day
      );
    } catch (e) {
      return null;
    }
  }

  /// Marks an exercise complete and returns whether today's plan is now fully completed.
  bool markExerciseCompleted(String exerciseId) {
    final plan = _todayPlan;
    if (plan == null) return false;
    plan.completedExerciseIds.add(exerciseId);
    unawaited(_saveTodayPlan());
    notifyListeners();
    return plan.isFullyCompleted;
  }

  /// Call this after an exercise progression is completed.
  ///
  /// Rule-of-thumb engine (initial MVP):
  /// - If completion was safe (no >4 symptom spike and not >7/10), count it.
  /// - After 2 safe completions, advance recommended level by 1 (up to max).
  /// - If not safe, reset safe count (and optionally step level down).
  Future<void> recordProgressionOutcome({required String trackKey, required bool safe, required int maxLevel}) async {
    _rollDayIfNeeded();
    final currentLevel = getRecommendedLevel(trackKey);
    final stable = _stableSafeCompletionsByTrack[trackKey] ?? 0;
    final advancedToday = _advancedCountTodayByTrack[trackKey] ?? 0;

    if (safe) {
      final nextStable = stable + 1;
      _stableSafeCompletionsByTrack[trackKey] = nextStable;
      if (nextStable >= 2 && currentLevel < maxLevel && advancedToday < 3) {
        _recommendedLevelByTrack[trackKey] = currentLevel + 1;
        _stableSafeCompletionsByTrack[trackKey] = 0;
        _advancedCountTodayByTrack[trackKey] = advancedToday + 1;
      }
    } else {
      _stableSafeCompletionsByTrack[trackKey] = 0;
      // Gentle downshift if they are already beyond level 1.
      if (currentLevel > 1) _recommendedLevelByTrack[trackKey] = currentLevel - 1;
    }

    await _saveProgressionState();
    notifyListeners();
  }

  bool isExerciseCompleted(String exerciseId) {
    return _todayPlan?.completedExerciseIds.contains(exerciseId) ?? false;
  }

  Future<void> recordRestEndedEarly(String exerciseId) async {
    _restEarlyCounts[exerciseId] = (_restEarlyCounts[exerciseId] ?? 0) + 1;
    await _saveRestEarlyCounts();
  }
}

Map<String, Exercise> _buildExerciseCatalog(UserProfile profile) {
  final aerobicBase = profile.aerobicMinutes * 60;
  final balanceHold = profile.balanceHoldSeconds;
  final exercises = <Exercise>[
    Exercise(
      id: 'ex_aero_1',
      title: 'Walk (Aerobic) — Level 1',
      description: 'Walk at an easy pace with symptom check-ins.',
      type: ExerciseType.aerobic,
      durationSeconds: aerobicBase,
      instructions: ['Symptom check at start, halfway, and end.', 'Stop if symptoms rise by >4 points or feel unsafe.'],
    ),
    Exercise(
      id: 'ex_aero_2',
      title: 'Walk (Aerobic) — Level 2',
      description: 'Longer walk when stable over days.',
      type: ExerciseType.aerobic,
      durationSeconds: 15 * 60,
      instructions: ['Same symptom check-ins.', 'Stop if symptoms rise by >4 points.'],
    ),
    Exercise(
      id: 'ex_aero_3',
      title: 'Bike (Aerobic) — Level 3',
      description: 'Lower impact option with paced effort.',
      type: ExerciseType.aerobic,
      durationSeconds: 10 * 60,
      instructions: ['Keep it easy. Symptom check-ins at start/half/end.', 'Stop if symptoms rise by >4 points.'],
    ),
    Exercise(
      id: 'ex_aero_4',
      title: 'Walk/Run (Aerobic) — Level 4',
      description: '2:1 walk/run ratio. Keep it gentle.',
      type: ExerciseType.aerobic,
      durationSeconds: 10 * 60,
      instructions: ['Only if your baseline is stable.', 'Stop if symptoms rise by >4 points.'],
    ),
    Exercise(
      id: 'ex_vis_1',
      title: 'Convergence (Visual) — Level 1',
      description: 'Near focus tolerance.',
      type: ExerciseType.visual,
      durationSeconds: 3 * 30,
      instructions: ['Go slow. Keep the target single.', 'Stop if symptoms rise by >4 points.'],
    ),
    Exercise(
      id: 'ex_vis_2',
      title: 'Saccades (Visual) — Level 2',
      description: 'Preview: quick eye jumps between two points.',
      type: ExerciseType.visual,
      durationSeconds: 3 * 30,
      instructions: ['Keep head still. Move eyes only.', 'Stop if symptoms rise by >4 points.'],
    ),
    Exercise(
      id: 'ex_vis_3',
      title: 'Gaze Stabilization (Visual) — Level 3',
      description: 'Preview: steady gaze with simple pacing.',
      type: ExerciseType.visual,
      durationSeconds: 3 * 30,
      instructions: ['Keep the target clear.', 'Stop if symptoms rise by >4 points.'],
    ),
    Exercise(
      id: 'ex_vest_1',
      title: 'VOR x1 (Vestibular) — Level 1',
      description: 'Baseline: 60 bpm pacing.',
      type: ExerciseType.vestibular,
      durationSeconds: 3 * 30,
      instructions: ['Keep eyes on the letter.', 'Turn head side-to-side with the beat.'],
    ),
    Exercise(
      id: 'ex_vest_2',
      title: 'VOR x1 (Vestibular) — Level 2',
      description: 'Faster pace when stable.',
      type: ExerciseType.vestibular,
      durationSeconds: 3 * 30,
      instructions: ['Same mechanics, slightly faster.'],
    ),
    Exercise(
      id: 'ex_vest_3',
      title: 'VOR x2 (Vestibular) — Level 3',
      description: 'Preview: target and head move oppositely.',
      type: ExerciseType.vestibular,
      durationSeconds: 3 * 30,
      instructions: ['Preview progression.'],
    ),
    Exercise(
      id: 'ex_vest_4',
      title: '4-card VOR (Vestibular) — Level 4',
      description: 'Preview: multiple targets.',
      type: ExerciseType.vestibular,
      durationSeconds: 3 * 30,
      instructions: ['Preview progression.'],
    ),
    Exercise(
      id: 'ex_bal_1',
      title: 'Feet Together (Balance) — Level 1',
      description: 'Baseline stance in a safe corner.',
      type: ExerciseType.balance,
      durationSeconds: balanceHold,
      instructions: ['Feet together, arms crossed.'],
    ),
    Exercise(
      id: 'ex_bal_2',
      title: 'Semi-tandem (Balance) — Level 2',
      description: 'One foot slightly ahead.',
      type: ExerciseType.balance,
      durationSeconds: balanceHold,
      instructions: ['Safe corner + chair.'],
    ),
    Exercise(
      id: 'ex_bal_3',
      title: 'Tandem (Balance) — Level 3',
      description: 'Heel-to-toe stance.',
      type: ExerciseType.balance,
      durationSeconds: balanceHold,
      instructions: ['Safe corner + chair.'],
    ),
    Exercise(
      id: 'ex_bal_4',
      title: 'Eyes Closed (Balance) — Level 4',
      description: 'Remove visual input.',
      type: ExerciseType.balance,
      durationSeconds: balanceHold,
      instructions: ['Only if safe.'],
    ),
    Exercise(
      id: 'ex_bal_5',
      title: 'Head Turns (Eyes Open) — Level 5',
      description: 'Add vestibular challenge.',
      type: ExerciseType.balance,
      durationSeconds: balanceHold,
      instructions: ['Slow head turns.'],
    ),
    Exercise(
      id: 'ex_bal_6',
      title: 'Head Turns (Eyes Closed) — Level 6',
      description: 'Highest challenge.',
      type: ExerciseType.balance,
      durationSeconds: balanceHold,
      instructions: ['Only if safe.'],
    ),
  ];
  return {for (final e in exercises) e.id: e};
}

final List<Article> _defaultArticles = [
  Article(
    id: 'edu_concussion',
    title: 'What is a concussion?',
    content: 'A concussion is a temporary brain injury where brain cells get stretched and out of sync. Your brain isn’t broken—it’s temporarily dysregulated and can recover.',
  ),
  Article(
    id: 'edu_active_rehab',
    title: 'Why is active rehab so important?',
    content: 'Your brain recovers best through use, not avoidance. Targeted rehab restores regulation and reconnects systems.',
  ),
  Article(
    id: 'edu_recovery_time',
    title: 'How long should I expect to recover?',
    content: 'Most people recover in 2–4 weeks. Progress isn’t perfectly linear—small, steady improvements matter most.',
  ),
  Article(
    id: 'edu_return_to_play',
    title: 'When is it safe to return to play or work?',
    content: 'You’re ready when you can handle physical and mental activity without symptoms increasing. A step-by-step progression is safest.',
  ),
  Article(
    id: 'edu_sleep',
    title: 'Do I need to avoid sleeping long periods?',
    content: 'No—sleep helps your brain heal. More sleep early on is normal and supports recovery.',
  ),
  Article(
    id: 'edu_nutrition',
    title: 'Does nutrition matter?',
    content: 'Yes—your brain needs steady fuel, especially glucose, to heal. Regular meals and hydration help stabilize energy and symptoms.',
  ),
  Article(
    id: 'edu_second_impact',
    title: 'What happens if I have multiple concussions in a row?',
    content: 'Back-to-back concussions can slow recovery. Proper rehab reduces long-term risk. Full recovery before returning is key.',
  ),
  Article(
    id: 'edu_screen_time',
    title: 'How do screens affect my concentration?',
    content: 'Screens demand a lot from your brain and can worsen symptoms early on. Start small and gradually build tolerance.',
  ),
  Article(
    id: 'edu_balance',
    title: 'Why is my balance off?',
    content: 'Your brain is temporarily having trouble coordinating vision, inner ear, and body awareness. Balance improves with targeted exercises.',
  ),
  Article(
    id: 'edu_vision',
    title: 'Why is my vision fuzzy or blurred?',
    content: 'Your eyes and brain aren’t coordinating smoothly. This improves with gradual exposure and targeted exercises.',
  ),
  Article(
    id: 'edu_headache_exercise',
    title: 'Why do I get a headache if I exercise?',
    content: 'Your brain is relearning how to regulate blood flow and stress. The right level of exercise helps fix this.',
  ),
  Article(
    id: 'edu_self_help',
    title: 'What can I do to help myself heal?',
    content: 'Gradual activity, consistency, sleep, and stress control are the most effective tools for recovery.',
  ),
  Article(
    id: 'edu_mental_health',
    title: 'How does a concussion affect mental health?',
    content: 'Concussions can affect mood and increase risk of anxiety/depression—but early support and activity help prevent long-term issues.',
  ),
  Article(
    id: 'edu_overwhelmed',
    title: 'What can I do when I start to feel overwhelmed?',
    content: 'Pause, breathe, and reduce stimulation—then restart at a lower level. Adjusting is how you progress.',
  ),
  Article(
    id: 'edu_emotional_changes',
    title: 'Why have my emotional responses changed since I had a concussion?',
    content: 'Your brain’s emotional control system is temporarily less efficient. This improves as your brain heals.',
  ),
  Article(
    id: 'edu_read_write',
    title: 'Is there anything I can do to help with reading and writing?',
    content: 'Start small, take breaks, and gradually increase tolerance. Tools like audiobooks or larger text can help early on.',
  ),
  Article(
    id: 'edu_long_term',
    title: 'What are the long-term effects of a concussion?',
    content: 'Most people fully recover. Early, active rehab greatly reduces risk of lingering symptoms.',
  ),
  Article(
    id: 'edu_return_school_work',
    title: 'How do I know when it\'s safe to go back to school/work?',
    content: 'When you can focus and complete tasks without major symptom increases—start part-time and build up.',
  ),
  Article(
    id: 'edu_accommodations',
    title: 'What accommodations are available after a concussion?',
    content: 'Short-term supports like breaks, reduced workload, and limited screen time help you stay functional while recovering.',
  ),
  Article(
    id: 'edu_contact_sports',
    title: 'When can I go back to contact sports after a concussion?',
    content: 'After full progression, symptom-free exercise, and successful return to practice.',
  ),
  Article(
    id: 'edu_prevalence',
    title: 'How common are concussions?',
    content: 'Concussions are very common across sports, work, and daily life—and we now have strong evidence on how to treat them effectively.',
  ),
  Article(
    id: 'edu_sleep_improve',
    title: 'How can I improve my sleep?',
    content: 'Consistent schedule + low stimulation before bed = better recovery and energy.',
  ),
  Article(
    id: 'edu_focus',
    title: 'How can I improve my focus?',
    content: 'Start with short, simple tasks and build up. Reduce distractions. Focus improves as your brain becomes more efficient.',
  ),
  Article(
    id: 'edu_exercise_type',
    title: 'Does the kind of exercise you do after a concussion matter?',
    content: 'Yes—start aerobic, then progress to balance, vision, strength, and work/sport specific work.',
  ),
  Article(
    id: 'edu_history',
    title: 'What\'s the history behind concussion care?',
    content: 'We’ve shifted from strict rest to active rehab—because movement improves recovery.',
  ),
  Article(
    id: 'edu_fatigue',
    title: 'Why am I so tired?',
    content: 'Your brain is using more energy but delivering it less efficiently. Fatigue is normal and improves with gradual activity.',
  ),
];
