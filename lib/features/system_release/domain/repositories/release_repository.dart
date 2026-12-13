import 'package:faiz_ul_kitab/features/system_release/domain/entities/system_release_status.dart';

abstract class ReleaseRepository {
  Future<SystemReleaseStatus> getReleaseStatus();
  Future<SystemReleaseStatus> runSystemDiagnostic();
}
