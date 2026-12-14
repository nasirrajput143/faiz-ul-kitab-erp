import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/audit/audit_logger.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/settings_management/data/models/institution_settings_model.dart';

abstract class SettingsRemoteDataSource {
  Future<InstitutionSettingsModel> getSettings();
  Future<void> updateSettings(InstitutionSettingsModel settings);
}

/// Institution settings backed by the real Supabase
/// `institution_settings` table (a single-row table).
///
/// Phase 2 removed the hardcoded in-memory "cloud synced" settings.
/// Errors propagate to the UI. When the table has no row yet,
/// [getSettings] returns [defaultInstitutionSettings] (honest defaults,
/// no fake address/phone) and the first [updateSettings] inserts the row.
class SettingsRemoteDataSourceImpl implements SettingsRemoteDataSource {
  final SupabaseClientService? supabaseService;

  SettingsRemoteDataSourceImpl({this.supabaseService});

  SupabaseClient get _client => resolveSupabaseClient(supabaseService);

  @override
  Future<InstitutionSettingsModel> getSettings() async {
    final row = await _client
        .from('institution_settings')
        .select()
        .limit(1)
        .maybeSingle();
    if (row == null) return defaultInstitutionSettings;
    return InstitutionSettingsModel.fromJson(Map<String, dynamic>.from(row));
  }

  @override
  Future<void> updateSettings(InstitutionSettingsModel settings) async {
    final client = _client;
    final existing = await client
        .from('institution_settings')
        .select('id')
        .limit(1)
        .maybeSingle();
    final existingId = existing?['id'];
    if (existingId != null) {
      await client
          .from('institution_settings')
          .update(settings.toSupabaseJson())
          .eq('id', existingId);
    } else {
      await client
          .from('institution_settings')
          .insert(settings.toSupabaseJson());
    }
    // Phase 7c audit (fire-and-forget, silent pre-SQL).
    AuditLogger.log(
      AuditActions.settingsUpdated,
      'institution_settings',
      entityId: existingId?.toString(),
      summary: 'Institution settings updated (${settings.institutionName})',
    );
  }
}
