import 'dart:math';

/// Output of stationary-location anomaly evaluation.
class StationaryAnomalyScore {
  final double score; // 0.0 to 1.0 (higher = more unusual)
  final bool isFlagged;
  final double threshold;
  final List<String> contributingReasons;
  final bool hasSufficientHistory;
  final DateTime evaluatedAt;

  const StationaryAnomalyScore({
    required this.score,
    required this.isFlagged,
    required this.threshold,
    required this.contributingReasons,
    required this.hasSufficientHistory,
    required this.evaluatedAt,
  });
}

/// Baseline user profile parameters learned from stored, consented historical sessions
class UserStationaryProfile {
  final double meanDurationMinutes;
  final double stdDurationMinutes;
  final int totalObservedSessions;
  final Set<String> normalTimeSlots; // e.g. "09:00", "14:00"

  const UserStationaryProfile({
    this.meanDurationMinutes = 15.0,
    this.stdDurationMinutes = 8.0,
    this.totalObservedSessions = 0,
    this.normalTimeSlots = const {},
  });

  UserStationaryProfile copyWith({
    double? meanDurationMinutes,
    double? stdDurationMinutes,
    int? totalObservedSessions,
    Set<String>? normalTimeSlots,
  }) {
    return UserStationaryProfile(
      meanDurationMinutes: meanDurationMinutes ?? this.meanDurationMinutes,
      stdDurationMinutes: stdDurationMinutes ?? this.stdDurationMinutes,
      totalObservedSessions:
          totalObservedSessions ?? this.totalObservedSessions,
      normalTimeSlots: normalTimeSlots ?? this.normalTimeSlots,
    );
  }
}

/// Data Science Service for Stationary Location Anomaly Scoring
class StationaryAnomalyModel {
  static const double defaultAnomalyThreshold = 0.65;
  UserStationaryProfile _userProfile = const UserStationaryProfile();

  UserStationaryProfile get userProfile => _userProfile;

  /// Evaluates an observed stationary session against personal baseline and contextual risk factors
  StationaryAnomalyScore evaluateSession({
    required double durationMinutes,
    required int hourOfDay,
    required double distanceFromSafeMeters,
    required bool isTransitJourney,
    required bool priorSuspectedFall,
  }) {
    final reasons = <String>[];
    var anomalyScore = 0.0;

    final hasHistory = _userProfile.totalObservedSessions >= 3;

    // 1. Duration deviation
    final expectedDuration = _userProfile.meanDurationMinutes;
    final stdDuration = max(_userProfile.stdDurationMinutes, 5.0);
    final zScore = (durationMinutes - expectedDuration) / stdDuration;

    if (zScore > 2.0) {
      final mult = (durationMinutes / expectedDuration).toStringAsFixed(1);
      reasons.add(
          'Duration (${durationMinutes.toInt()}m) is ${mult}x above typical baseline ($expectedDuration min)');
      anomalyScore += min(0.35, zScore * 0.10);
    }

    // 2. Critical Context: Prior fall preceding stillness
    if (priorSuspectedFall) {
      reasons.add(
          'Stationary stillness immediately preceded by a suspected fall event');
      anomalyScore += 0.50;
    }

    // 3. Active Transit Journey Conflict
    if (isTransitJourney && durationMinutes >= 5.0) {
      reasons.add(
          'Stationary period exceeds expected transit movement while on an active journey');
      anomalyScore += 0.30;
    }

    // 4. Safe Zone Distance
    if (distanceFromSafeMeters > 500.0) {
      reasons.add(
          'Stationary at unfamiliar location (${(distanceFromSafeMeters / 1000.0).toStringAsFixed(1)}km from safe zones)');
      anomalyScore += 0.15;
    }

    // 5. Unfamiliar time of day
    final isNight = hourOfDay >= 23 || hourOfDay < 6;
    if (isNight && durationMinutes > 10.0) {
      reasons.add(
          'Stationary outside standard daylight hours (Time: ${hourOfDay.toString().padLeft(2, '0')}:00)');
      anomalyScore += 0.15;
    }

    anomalyScore = anomalyScore.clamp(0.0, 1.0);
    final isFlagged = anomalyScore >= defaultAnomalyThreshold;

    if (reasons.isEmpty) {
      reasons.add(
          'Normal stationary duration consistent with typical daily routine');
    }

    return StationaryAnomalyScore(
      score: (anomalyScore * 1000.0).roundToDouble() / 1000.0,
      isFlagged: isFlagged,
      threshold: defaultAnomalyThreshold,
      contributingReasons: reasons,
      hasSufficientHistory: hasHistory,
      evaluatedAt: DateTime.now(),
    );
  }

  /// Adapts personal baseline when user explicitly marks a flagged session as "Normal Activity"
  void markAsNormal({required double durationMinutes, required int hourOfDay}) {
    final n = _userProfile.totalObservedSessions;
    final newMean =
        ((_userProfile.meanDurationMinutes * n) + durationMinutes) / (n + 1);
    final newStd = max(
        5.0,
        (_userProfile.stdDurationMinutes * 0.9) +
            ((durationMinutes - newMean).abs() * 0.1));
    final newSlots = Set<String>.from(_userProfile.normalTimeSlots)
      ..add('${hourOfDay.toString().padLeft(2, '0')}:00');

    _userProfile = _userProfile.copyWith(
      meanDurationMinutes: (newMean * 10.0).roundToDouble() / 10.0,
      stdDurationMinutes: (newStd * 10.0).roundToDouble() / 10.0,
      totalObservedSessions: n + 1,
      normalTimeSlots: newSlots,
    );
  }
}
