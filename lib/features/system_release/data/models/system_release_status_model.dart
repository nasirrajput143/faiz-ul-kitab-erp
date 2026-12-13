import 'package:faiz_ul_kitab/features/system_release/domain/entities/system_release_status.dart';

class SystemReleaseStatusModel extends SystemReleaseStatus {
  const SystemReleaseStatusModel({
    required super.version,
    required super.buildNumber,
    required super.modulesVerified,
    required super.totalTestsPassed,
    required super.releaseDate,
    required super.isProductionReady,
  });

  factory SystemReleaseStatusModel.fromJson(Map<String, dynamic> json) {
    return SystemReleaseStatusModel(
      version: json['version'] as String? ?? '1.0.0',
      buildNumber: json['build_number'] as String? ?? '100',
      modulesVerified: (json['modules_verified'] as num?)?.toInt() ?? 8,
      totalTestsPassed: (json['total_tests_passed'] as num?)?.toInt() ?? 27,
      releaseDate: json['release_date'] != null
          ? DateTime.parse(json['release_date'] as String)
          : DateTime.now(),
      isProductionReady: json['is_production_ready'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'version': version,
      'build_number': buildNumber,
      'modules_verified': modulesVerified,
      'total_tests_passed': totalTestsPassed,
      'release_date': releaseDate.toIso8601String(),
      'is_production_ready': isProductionReady,
    };
  }
}
