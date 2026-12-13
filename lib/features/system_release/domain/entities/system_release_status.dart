import 'package:equatable/equatable.dart';

class SystemReleaseStatus extends Equatable {
  final String version;
  final String buildNumber;
  final int modulesVerified;
  final int totalTestsPassed;
  final DateTime releaseDate;
  final bool isProductionReady;

  const SystemReleaseStatus({
    required this.version,
    required this.buildNumber,
    required this.modulesVerified,
    required this.totalTestsPassed,
    required this.releaseDate,
    required this.isProductionReady,
  });

  @override
  List<Object?> get props => [
        version,
        buildNumber,
        modulesVerified,
        totalTestsPassed,
        releaseDate,
        isProductionReady,
      ];
}
