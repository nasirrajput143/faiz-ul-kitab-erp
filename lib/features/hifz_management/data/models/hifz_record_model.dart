import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/hifz_management/domain/entities/hifz_record.dart';

/// Phase 6c structured columns on public.hifz_records. A save payload
/// carries the keys that are set; before
/// supabase/phase6c_exams_hifz.sql runs, the datasource retries once
/// with these keys stripped — see HifzRemoteDataSourceImpl.
const List<String> hifzPhase6cColumns = [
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
];

String? _nullableText(Object? value) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? null : text;
}

class HifzRecordModel extends HifzRecord {
  const HifzRecordModel({
    required super.id,
    required super.studentId,
    required super.studentName,
    required super.rollNumber,
    required super.currentPara,
    required super.sabaq,
    required super.sabqi,
    required super.manzil,
    required super.grade,
    required super.recordDate,
    super.teacherRemarks,
    super.isCompletedHafiz,
    super.completionDate,
    super.totalParasCompleted,
    super.sabaqSurah,
    super.sabaqAyahFrom,
    super.sabaqAyahTo,
    super.sabqiPara,
    super.manzilPara,
    super.ghaltiCount,
    super.sabaqGrade,
    super.sabqiGrade,
    super.manzilGrade,
    super.targetPara,
    super.targetDate,
    super.recordType,
    super.nazraLevel,
    super.nazraPara,
    super.nazraPage,
  });

  factory HifzRecordModel.fromRecord(HifzRecord record) {
    return HifzRecordModel(
      id: record.id,
      studentId: record.studentId,
      studentName: record.studentName,
      rollNumber: record.rollNumber,
      currentPara: record.currentPara,
      sabaq: record.sabaq,
      sabqi: record.sabqi,
      manzil: record.manzil,
      grade: record.grade,
      recordDate: record.recordDate,
      teacherRemarks: record.teacherRemarks,
      isCompletedHafiz: record.isCompletedHafiz,
      completionDate: record.completionDate,
      totalParasCompleted: record.totalParasCompleted,
      sabaqSurah: record.sabaqSurah,
      sabaqAyahFrom: record.sabaqAyahFrom,
      sabaqAyahTo: record.sabaqAyahTo,
      sabqiPara: record.sabqiPara,
      manzilPara: record.manzilPara,
      ghaltiCount: record.ghaltiCount,
      sabaqGrade: record.sabaqGrade,
      sabqiGrade: record.sabqiGrade,
      manzilGrade: record.manzilGrade,
      targetPara: record.targetPara,
      targetDate: record.targetDate,
      recordType: record.recordType,
      nazraLevel: record.nazraLevel,
      nazraPara: record.nazraPara,
      nazraPage: record.nazraPage,
    );
  }

  factory HifzRecordModel.fromJson(Map<String, dynamic> json) {
    final currentPara = (json['current_para'] as num?)?.toInt() ?? 1;
    return HifzRecordModel(
      id: json['id'] as String? ?? '',
      studentId: json['student_id'] as String? ?? '',
      studentName: json['student_name'] as String? ?? '',
      rollNumber: json['roll_number'] as String? ?? '',
      currentPara: currentPara,
      sabaq: json['sabaq'] as String? ?? '',
      sabqi: json['sabqi'] as String? ?? '',
      manzil: json['manzil'] as String? ?? '',
      grade: HifzGrade.values.firstWhere(
        (e) => e.name == json['grade'],
        orElse: () => HifzGrade.mumtaz,
      ),
      recordDate: json['record_date'] != null
          ? DateTime.parse(json['record_date'] as String)
          : DateTime.now(),
      teacherRemarks: json['teacher_remarks'] as String? ?? '',
      // The live `hifz_records` table has no is_completed_hafiz /
      // total_paras_completed columns, so derive them from current_para
      // when they are absent.
      isCompletedHafiz:
          json['is_completed_hafiz'] as bool? ?? currentPara >= 30,
      completionDate: json['completion_date'] != null
          ? DateTime.parse(json['completion_date'] as String)
          : null,
      totalParasCompleted:
          (json['total_paras_completed'] as num?)?.toInt() ?? currentPara,
      // Phase 6c structured fields: absent (pre-SQL rows) parse null.
      sabaqSurah: _nullableText(json['sabaq_surah']),
      sabaqAyahFrom: (json['sabaq_ayah_from'] as num?)?.toInt(),
      sabaqAyahTo: (json['sabaq_ayah_to'] as num?)?.toInt(),
      sabqiPara: (json['sabqi_para'] as num?)?.toInt(),
      manzilPara: (json['manzil_para'] as num?)?.toInt(),
      ghaltiCount: (json['ghalti_count'] as num?)?.toInt(),
      sabaqGrade: _nullableText(json['sabaq_grade']),
      sabqiGrade: _nullableText(json['sabqi_grade']),
      manzilGrade: _nullableText(json['manzil_grade']),
      targetPara: (json['target_para'] as num?)?.toInt(),
      targetDate: json['target_date'] == null
          ? null
          : DateTime.tryParse(json['target_date'].toString()),
      recordType: _nullableText(json['record_type']) ?? 'daily',
      nazraLevel: _nullableText(json['nazra_level']),
      nazraPara: (json['nazra_para'] as num?)?.toInt(),
      nazraPage: (json['nazra_page'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'student_id': studentId,
      'student_name': studentName,
      'roll_number': rollNumber,
      'current_para': currentPara,
      'sabaq': sabaq,
      'sabqi': sabqi,
      'manzil': manzil,
      'grade': grade.name,
      'record_date': recordDate.toIso8601String(),
      'teacher_remarks': teacherRemarks,
      'is_completed_hafiz': isCompletedHafiz,
      'completion_date': completionDate?.toIso8601String(),
      'total_paras_completed': totalParasCompleted,
      ...structuredJson(),
    };
  }

  /// The Phase 6c structured part of the save payload. Only set
  /// values are sent (record_type always, so para tests are marked);
  /// blank strings become omitted keys rather than empty text.
  Map<String, dynamic> structuredJson() {
    return {
      if (_nullableText(sabaqSurah) != null)
        'sabaq_surah': _nullableText(sabaqSurah),
      if (sabaqAyahFrom != null) 'sabaq_ayah_from': sabaqAyahFrom,
      if (sabaqAyahTo != null) 'sabaq_ayah_to': sabaqAyahTo,
      if (sabqiPara != null) 'sabqi_para': sabqiPara,
      if (manzilPara != null) 'manzil_para': manzilPara,
      if (ghaltiCount != null) 'ghalti_count': ghaltiCount,
      if (_nullableText(sabaqGrade) != null)
        'sabaq_grade': _nullableText(sabaqGrade),
      if (_nullableText(sabqiGrade) != null)
        'sabqi_grade': _nullableText(sabqiGrade),
      if (_nullableText(manzilGrade) != null)
        'manzil_grade': _nullableText(manzilGrade),
      if (targetPara != null) 'target_para': targetPara,
      if (targetDate != null) 'target_date': _dateOnly(targetDate!),
      'record_type': recordType,
      if (_nullableText(nazraLevel) != null)
        'nazra_level': _nullableText(nazraLevel),
      if (nazraPara != null) 'nazra_para': nazraPara,
      if (nazraPage != null) 'nazra_page': nazraPage,
    };
  }

  /// Payload for the Supabase `hifz_records` table.
  ///
  /// `id` and `student_id` are uuid columns, so UI-generated placeholder
  /// values are omitted. Phase 3 adds the `teacher_remarks` column
  /// (supabase/phase3_parent_links.sql), so remarks are now sent; the
  /// datasource retries without them if the column is missing. The
  /// table still has no is_completed_hafiz / completion_date /
  /// total_paras_completed columns, so those fields are never sent.
  /// `record_date` is a `date` column, sent as `yyyy-MM-dd` only.
  Map<String, dynamic> toSupabaseJson() {
    final map = <String, dynamic>{
      'student_name': studentName,
      'roll_number': rollNumber,
      'current_para': currentPara,
      'sabaq': sabaq,
      'sabqi': sabqi,
      'manzil': manzil,
      'grade': grade.name,
      'record_date': _dateOnly(recordDate),
      'teacher_remarks': teacherRemarks,
      ...structuredJson(),
    };
    if (isUuidValue(id)) {
      map['id'] = id;
    }
    if (isUuidValue(studentId)) {
      map['student_id'] = studentId;
    }
    return map;
  }

  static String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
