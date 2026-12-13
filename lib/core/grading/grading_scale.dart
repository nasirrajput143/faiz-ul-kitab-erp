import 'package:equatable/equatable.dart';

/// The ONE grading scale for the whole app (Phase 6c).
///
/// Before Phase 6c three inconsistent scales lived in the code: the
/// full A+..F scale in the report-card PDF / result model, a truncated
/// A+..C scale in result entry and the portals, and an "80% = A+,
/// else A" shortcut on the results page. Every grade computation now
/// routes through [GradingScale.gradeFor] (or the [gradeForPercentage]
/// convenience), so a percentage means the same grade everywhere.
///
/// The scale is configurable by admin/principal and stored in
/// `institution_settings.grading_scale` (jsonb, added by
/// supabase/phase6c_exams_hifz.sql). When the column is missing/null
/// — or holds anything unusable — [GradingScale.defaultScale] applies:
/// A+ >=90, A >=80, B >=70, C >=60, D >=50, F <50.

/// One band of a [GradingScale]: [grade] is awarded at or above
/// [minPercentage] (and below the next higher band).
class GradeBand extends Equatable {
  final String grade;
  final double minPercentage;

  const GradeBand(this.grade, this.minPercentage);

  @override
  List<Object?> get props => [grade, minPercentage];
}

class GradingScale extends Equatable {
  /// Bands sorted by [GradeBand.minPercentage] descending. The lowest
  /// band is the floor grade (its threshold is normally 0).
  final List<GradeBand> bands;

  const GradingScale(this.bands);

  /// App default, used whenever no custom scale is stored.
  static const GradingScale defaultScale = GradingScale([
    GradeBand('A+', 90),
    GradeBand('A', 80),
    GradeBand('B', 70),
    GradeBand('C', 60),
    GradeBand('D', 50),
    GradeBand('F', 0),
  ]);

  /// Grade labels of the default scale, best first. The settings UI
  /// edits the thresholds of these grades (F stays the floor).
  static const List<String> defaultGrades = ['A+', 'A', 'B', 'C', 'D', 'F'];

  /// The grade for [percentage] (clamped to 0..100). NaN counts as 0.
  String gradeFor(double percentage) {
    final pct = percentage.isNaN ? 0.0 : percentage.clamp(0.0, 100.0);
    for (final band in bands) {
      if (pct >= band.minPercentage) return band.grade;
    }
    return bands.isEmpty ? 'F' : bands.last.grade;
  }

  /// Threshold for [grade], or null when the scale has no such band.
  double? thresholdFor(String grade) {
    for (final band in bands) {
      if (band.grade == grade) return band.minPercentage;
    }
    return null;
  }

  /// A copy with new thresholds for the named grades (bands not named
  /// keep their threshold). Result is re-sorted descending; callers
  /// should check [validate] before saving.
  GradingScale withThresholds(Map<String, double> thresholds) {
    final updated = [
      for (final band in bands)
        GradeBand(band.grade, thresholds[band.grade] ?? band.minPercentage),
    ]..sort((a, b) => b.minPercentage.compareTo(a.minPercentage));
    return GradingScale(updated);
  }

  /// Human-readable problems with this scale, empty when it is safe to
  /// save/use: at least two bands, unique non-empty grades, thresholds
  /// within 0..100 and strictly decreasing best-to-worst.
  List<String> validate() {
    final problems = <String>[];
    if (bands.length < 2) {
      problems.add('Grading scale needs at least two grades.');
      return problems;
    }
    final seen = <String>{};
    for (var i = 0; i < bands.length; i++) {
      final band = bands[i];
      if (band.grade.trim().isEmpty) {
        problems.add('Grade labels cannot be empty.');
      } else if (!seen.add(band.grade.trim().toUpperCase())) {
        problems.add('Grade "${band.grade}" appears more than once.');
      }
      if (band.minPercentage.isNaN ||
          band.minPercentage < 0 ||
          band.minPercentage > 100) {
        problems.add('Threshold for ${band.grade} must be between 0 and 100.');
      }
      if (i > 0 && band.minPercentage >= bands[i - 1].minPercentage) {
        problems.add('Thresholds must decrease: ${bands[i - 1].grade} '
            '(${_fmt(bands[i - 1].minPercentage)}) must be above '
            '${band.grade} (${_fmt(band.minPercentage)}).');
      }
    }
    return problems;
  }

  bool get isValid => validate().isEmpty;

  static String _fmt(double value) =>
      value == value.roundToDouble() ? value.toInt().toString() : '$value';

  /// JSON for `institution_settings.grading_scale`:
  /// `{"bands":[{"grade":"A+","min":90}, ...]}` best first.
  Map<String, dynamic> toJson() => {
        'bands': [
          for (final band in bands)
            {'grade': band.grade, 'min': band.minPercentage},
        ],
      };

  /// Parses the stored jsonb value. Accepts the [toJson] shape, a bare
  /// list of band maps, or a flat `{"A+": 90, "A": 80}` map. Anything
  /// missing/invalid yields [defaultScale] — a broken stored value
  /// must never break results screens.
  factory GradingScale.fromJson(Object? json) {
    final parsed = _tryParse(json);
    if (parsed == null || !parsed.isValid) return defaultScale;
    return parsed;
  }

  static GradingScale? _tryParse(Object? json) {
    if (json == null) return null;
    final bands = <GradeBand>[];
    void addBand(Object? grade, Object? min) {
      final label = grade?.toString().trim() ?? '';
      final threshold = min is num ? min.toDouble() : double.tryParse('$min');
      if (label.isNotEmpty && threshold != null) {
        bands.add(GradeBand(label, threshold));
      }
    }

    if (json is Map) {
      final rawBands = json['bands'];
      if (rawBands is List) {
        for (final entry in rawBands) {
          if (entry is Map) {
            addBand(entry['grade'], entry['min'] ?? entry['min_percentage']);
          }
        }
      } else {
        // Flat {"A+": 90, ...} shape.
        for (final entry in json.entries) {
          addBand(entry.key, entry.value);
        }
      }
    } else if (json is List) {
      for (final entry in json) {
        if (entry is Map) {
          addBand(entry['grade'], entry['min'] ?? entry['min_percentage']);
        }
      }
    }
    if (bands.isEmpty) return null;
    bands.sort((a, b) => b.minPercentage.compareTo(a.minPercentage));
    // Ensure a floor band so every percentage maps to a grade.
    if (bands.last.minPercentage > 0) {
      bands.add(const GradeBand('F', 0));
    }
    return GradingScale(bands);
  }

  @override
  List<Object?> get props => [bands];
}

/// Convenience for call sites that only have a percentage (and
/// optionally the institution's configured [scale]).
String gradeForPercentage(double percentage, [GradingScale? scale]) =>
    (scale ?? GradingScale.defaultScale).gradeFor(percentage);
