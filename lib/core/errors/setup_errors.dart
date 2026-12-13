import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';

/// Phase 6a setup detection: the structure tables / profile columns /
/// photos bucket only exist after supabase/phase6a_structure.sql has
/// been run in the Supabase SQL Editor. Until then the app must degrade
/// gracefully — clear Urdu setup message, no crashes, existing modules
/// keep working — exactly like Phase 3 parent_links / Hifz remarks.
///
/// Postgres reports a missing table as SQLSTATE 42P01 and a missing
/// column as 42703; PostgREST reports them missing from its schema
/// cache as PGRST205 (table) / PGRST204 (column). The message fallback
/// requires one of the known Phase 6a names plus a missing-object
/// phrase, so an unrelated error that merely mentions a class or a
/// photo is not misclassified as "setup pending".

/// Urdu-first message shown wherever Phase 6a structure is needed but
/// the SQL has not run yet.
const String phase6aSetupUrdu =
    'کلاسز کی ترتیب ابھی ڈیٹا بیس میں موجود نہیں ہے۔ '
    'براہ کرم منتظم سے کہیں کہ Supabase SQL Editor میں '
    'supabase/phase6a_structure.sql فائل چلائیں، پھر دوبارہ کوشش کریں۔';

const String phase6aSetupEnglish =
    'Class structure is not set up in the database yet. '
    'Please ask the administrator to run '
    'supabase/phase6a_structure.sql in the Supabase SQL Editor, '
    'then try again.';

/// Same, for the photos bucket / photo_path column.
const String phase6aPhotoSetupUrdu = 'تصویر کی سہولت ابھی ترتیب نہیں دی گئی۔ '
    'براہ کرم منتظم سے کہیں کہ Supabase SQL Editor میں '
    'supabase/phase6a_structure.sql فائل چلائیں '
    '(اس سے private "photos" bucket بھی بن جاتا ہے)، پھر دوبارہ کوشش کریں۔';

const String phase6aPhotoSetupEnglish =
    'Photo upload is not set up yet. Please ask the administrator to '
    'run supabase/phase6a_structure.sql in the Supabase SQL Editor '
    '(it also creates the private "photos" bucket), then try again.';

/// Thrown when a Phase 6a feature is used before the SQL has run.
/// [friendlyError] passes the Urdu/English wording through unchanged.
class Phase6SetupException extends UserFacingException {
  const Phase6SetupException({
    super.urduMessage = phase6aSetupUrdu,
    super.englishMessage = phase6aSetupEnglish,
  });

  const Phase6SetupException.photo()
      : super(
          urduMessage: phase6aPhotoSetupUrdu,
          englishMessage: phase6aPhotoSetupEnglish,
        );
}

/// Table/column names created by phase6a_structure.sql. Used by the
/// message fallback in [isPhase6SetupMissing].
const List<String> phase6aObjectNames = [
  'academic_years',
  'classes',
  'sections',
  'subjects',
  'subject_assignments',
  'class_id',
  'section_id',
  'date_of_birth',
  'guardian_relation',
  'guardian_phone2',
  'previous_school',
  'b_form_number',
  'photo_path',
  'cnic',
  'salary_basic',
  'bank_name',
  'bank_account',
];

/// True when [error] means a Phase 6a table/column does not exist yet
/// (the SQL file has not run), as opposed to a real failure such as an
/// RLS denial (42501) or a duplicate value (23505).
bool isPhase6SetupMissing(Object? error) {
  if (error == null) return false;
  String? code;
  final text = StringBuffer(error.toString());
  if (error is PostgrestException) {
    code = error.code;
    text
      ..write(' ${error.message}')
      ..write(' ${error.details ?? ''}')
      ..write(' ${error.hint ?? ''}');
  }
  if (code == '42P01' ||
      code == '42703' ||
      code == 'PGRST205' ||
      code == 'PGRST204') {
    return true;
  }
  final lower = text.toString().toLowerCase();
  if (lower.contains('42p01') ||
      lower.contains('42703') ||
      lower.contains('pgrst205') ||
      lower.contains('pgrst204')) {
    return true;
  }
  final mentionsPhase6Object =
      phase6aObjectNames.any((name) => lower.contains(name));
  if (!mentionsPhase6Object) return false;
  return lower.contains('does not exist') ||
      lower.contains('schema cache') ||
      lower.contains('could not find') ||
      (lower.contains('column') && lower.contains('not found')) ||
      (lower.contains('relation') && lower.contains('not found'));
}

/// True when [error] means the Supabase Storage bucket does not exist
/// yet. Storage reports this as a StorageException with status 404 and
/// a "Bucket not found" message (not a PostgrestException).
bool isPhotosBucketMissing(Object? error) {
  if (error == null) return false;
  if (error is StorageException) {
    final lower = error.message.toLowerCase();
    if (lower.contains('bucket not found') ||
        lower.contains('bucket does not exist') ||
        (error.statusCode == '404' && lower.contains('bucket'))) {
      return true;
    }
  }
  final lower = error.toString().toLowerCase();
  return lower.contains('bucket not found') ||
      lower.contains('bucket does not exist');
}

// ---------------------------------------------------------------------------
// Phase 6b: finance depth + payroll + donations
// (supabase/phase6b_finance.sql)
// ---------------------------------------------------------------------------

/// Urdu-first message shown wherever a Phase 6b feature is used before
/// the SQL has run. Names the exact file, like the Phase 6a message.
const String phase6bSetupUrdu =
    'مالیاتی سہولتیں (فیس اسٹرکچر، رعایت، ادائیگی ریکارڈ، تنخواہ، عطیات) '
    'ابھی ڈیٹا بیس میں موجود نہیں ہیں۔ '
    'براہ کرم منتظم سے کہیں کہ Supabase SQL Editor میں '
    'supabase/phase6b_finance.sql فائل چلائیں، پھر دوبارہ کوشش کریں۔';

const String phase6bSetupEnglish =
    'Finance depth (fee structures, concessions, payment history, '
    'payroll, donations) is not set up in the database yet. '
    'Please ask the administrator to run '
    'supabase/phase6b_finance.sql in the Supabase SQL Editor, '
    'then try again.';

/// Notice (not an error) when a fee was collected the old voucher-only
/// way because fee_payments does not exist yet.
const String phase6bPaymentFallbackUrdu =
    'ادائیگی درج ہو گئی ہے، مگر ادائیگی کی تاریخ (payment history) '
    'محفوظ نہیں ہو سکی کیونکہ supabase/phase6b_finance.sql ابھی نہیں چلائی گئی۔';

const String phase6bPaymentFallbackEnglish =
    'Payment recorded, but payment history could not be saved because '
    'supabase/phase6b_finance.sql has not been run yet.';

/// Thrown when a Phase 6b feature is used before the SQL has run.
class Phase6bSetupException extends UserFacingException {
  const Phase6bSetupException({
    super.urduMessage = phase6bSetupUrdu,
    super.englishMessage = phase6bSetupEnglish,
  });
}

/// Table/column names created by phase6b_finance.sql.
const List<String> phase6bObjectNames = [
  'fee_structures',
  'student_concessions',
  'fee_payments',
  'salary_profiles',
  'payroll_runs',
  'payslips',
  'salary_advances',
  'funds',
  'donations',
  'discount_amount',
  'discount_reason',
  'late_fine_amount',
  'late_fine_reason',
  'late_fine_grace_days',
  'late_fine_enabled',
];

/// True when [error] means a Phase 6b table/column does not exist yet.
///
/// Stricter than [isPhase6SetupMissing]: a bare missing-object code is
/// NOT enough, because the same codes fire for missing Phase 6a
/// structure (classes) or Phase 5 objects, and those must keep naming
/// their own SQL file. The error must also mention a Phase 6b object
/// (PostgREST messages include the table/column name).
bool isPhase6bSetupMissing(Object? error) {
  if (error == null) return false;
  if (error is Phase6bSetupException) return true;
  String? code;
  final text = StringBuffer(error.toString());
  if (error is PostgrestException) {
    code = error.code;
    text
      ..write(' ${error.message}')
      ..write(' ${error.details ?? ''}')
      ..write(' ${error.hint ?? ''}');
  }
  final lower = text.toString().toLowerCase();
  final mentionsPhase6bObject =
      phase6bObjectNames.any((name) => lower.contains(name));
  if (!mentionsPhase6bObject) return false;
  if (code == '42P01' ||
      code == '42703' ||
      code == 'PGRST205' ||
      code == 'PGRST204') {
    return true;
  }
  return lower.contains('42p01') ||
      lower.contains('42703') ||
      lower.contains('pgrst205') ||
      lower.contains('pgrst204') ||
      lower.contains('does not exist') ||
      lower.contains('schema cache') ||
      lower.contains('could not find') ||
      (lower.contains('column') && lower.contains('not found')) ||
      (lower.contains('relation') && lower.contains('not found'));
}

// ---------------------------------------------------------------------------
// Phase 6c: exams depth + Hifz depth (supabase/phase6c_exams_hifz.sql)
// ---------------------------------------------------------------------------

/// Urdu-first message shown wherever a Phase 6c feature is used before
/// the SQL has run. Names the exact file, like the 6a/6b messages.
const String phase6cSetupUrdu =
    'امتحانات کا نیا نظام (امتحان، مضامین، نمبرات، شائع شدہ نتائج) '
    'ابھی ڈیٹا بیس میں موجود نہیں ہے۔ '
    'براہ کرم منتظم سے کہیں کہ Supabase SQL Editor میں '
    'supabase/phase6c_exams_hifz.sql فائل چلائیں، پھر دوبارہ کوشش کریں۔ '
    'پرانے نتائج اس دوران معمول کے مطابق دستیاب رہیں گے۔';

const String phase6cSetupEnglish =
    'The new exams system (exams, subjects, marks, published results) '
    'is not set up in the database yet. Please ask the administrator '
    'to run supabase/phase6c_exams_hifz.sql in the Supabase SQL '
    'Editor, then try again. Legacy results keep working meanwhile.';

/// Notice (not an error) when a Hifz record saved without its
/// structured Phase 6c fields because the columns do not exist yet.
const String phase6cHifzFallbackUrdu =
    'حفظ کا ریکارڈ محفوظ ہو گیا ہے، مگر نئی تفصیلات (سورت/آیات، '
    'غلطیاں، ہدف، ناظرہ) محفوظ نہیں ہو سکیں کیونکہ '
    'supabase/phase6c_exams_hifz.sql ابھی نہیں چلائی گئی۔';

const String phase6cHifzFallbackEnglish =
    'Hifz record saved, but the structured details (surah/ayah, '
    'ghalti count, target, nazra) could not be stored because '
    'supabase/phase6c_exams_hifz.sql has not been run yet.';

/// Thrown when a Phase 6c feature is used before the SQL has run.
class Phase6cSetupException extends UserFacingException {
  const Phase6cSetupException({
    super.urduMessage = phase6cSetupUrdu,
    super.englishMessage = phase6cSetupEnglish,
  });
}

/// Table/column names created by phase6c_exams_hifz.sql. Note: bare
/// 'exams' is safe here — the legacy table is 'exam_results', which
/// does not contain the substring 'exams'.
const List<String> phase6cObjectNames = [
  'exams',
  'exam_subjects',
  'exam_marks',
  'grading_scale',
  'sabaq_surah',
  'sabaq_ayah_from',
  'sabaq_ayah_to',
  'sabqi_para',
  'manzil_para',
  'ghalti_count',
  'sabaq_grade',
  'sabqi_grade',
  'manzil_grade',
  'target_para',
  'target_date',
  'record_type',
  'nazra_level',
  'nazra_para',
  'nazra_page',
  'hifz_completed_at',
  'hifz_sanad_number',
];

/// True when [error] means a Phase 6c table/column does not exist yet.
///
/// Strict like [isPhase6bSetupMissing]: a bare missing-object code is
/// NOT enough (the same codes fire for Phase 6a/6b objects); the error
/// must also mention a Phase 6c object so the message names the right
/// SQL file.
bool isPhase6cSetupMissing(Object? error) {
  if (error == null) return false;
  if (error is Phase6cSetupException) return true;
  String? code;
  final text = StringBuffer(error.toString());
  if (error is PostgrestException) {
    code = error.code;
    text
      ..write(' ${error.message}')
      ..write(' ${error.details ?? ''}')
      ..write(' ${error.hint ?? ''}');
  }
  final lower = text.toString().toLowerCase();
  final mentionsPhase6cObject =
      phase6cObjectNames.any((name) => lower.contains(name));
  if (!mentionsPhase6cObject) return false;
  if (code == '42P01' ||
      code == '42703' ||
      code == 'PGRST205' ||
      code == 'PGRST204') {
    return true;
  }
  return lower.contains('42p01') ||
      lower.contains('42703') ||
      lower.contains('pgrst205') ||
      lower.contains('pgrst204') ||
      lower.contains('does not exist') ||
      lower.contains('schema cache') ||
      lower.contains('could not find') ||
      (lower.contains('column') && lower.contains('not found')) ||
      (lower.contains('relation') && lower.contains('not found'));
}
