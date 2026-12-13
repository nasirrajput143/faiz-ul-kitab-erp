import 'package:flutter_test/flutter_test.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/models/attendance_record_model.dart';
import 'package:faiz_ul_kitab/features/attendance_management/domain/entities/attendance_record.dart';

void main() {
  group('AttendanceRecordModel', () {
    final testDate = DateTime(2026, 11, 28, 10, 30);
    const validUuid = '123e4567-e89b-12d3-a456-426614174000';
    const validPersonUuid = '987fcdeb-51a2-43d7-9012-345678901234';

    final testModel = AttendanceRecordModel(
      id: validUuid,
      personId: validPersonUuid,
      name: 'Muhammad Ali',
      rollOrEmployeeNumber: 'FK-2026-001',
      type: 'student',
      date: testDate,
      status: AttendanceStatus.present,
      departmentOrGrade: 'Hifz Department',
    );

    test('should be a subclass of AttendanceRecord entity', () {
      expect(testModel, isA<AttendanceRecord>());
    });

    test('fromJson should correctly parse all 8 fields from valid JSON map',
        () {
      final json = {
        'id': validUuid,
        'person_id': validPersonUuid,
        'name': 'Muhammad Ali',
        'roll_or_employee_number': 'FK-2026-001',
        'type': 'student',
        'date': '2026-11-28T10:30:00.000',
        'status': 'present',
        'department_or_grade': 'Hifz Department',
      };

      final result = AttendanceRecordModel.fromJson(json);

      expect(result.id, equals(validUuid));
      expect(result.personId, equals(validPersonUuid));
      expect(result.name, equals('Muhammad Ali'));
      expect(result.rollOrEmployeeNumber, equals('FK-2026-001'));
      expect(result.type, equals('student'));
      expect(result.date.year, equals(2026));
      expect(result.date.month, equals(11));
      expect(result.date.day, equals(28));
      expect(result.status, equals(AttendanceStatus.present));
      expect(result.departmentOrGrade, equals('Hifz Department'));
    });

    test('fromJson should handle absent, late, leave and case-insensitivity',
        () {
      final jsonAbsent = {'status': 'absent'};
      final jsonLate = {'status': 'LATE'};
      final jsonLeave = {'status': 'Leave'};
      final jsonInvalid = {'status': 'unknown_status'};

      expect(AttendanceRecordModel.fromJson(jsonAbsent).status,
          equals(AttendanceStatus.absent));
      expect(AttendanceRecordModel.fromJson(jsonLate).status,
          equals(AttendanceStatus.late));
      expect(AttendanceRecordModel.fromJson(jsonLeave).status,
          equals(AttendanceStatus.leave));
      expect(AttendanceRecordModel.fromJson(jsonInvalid).status,
          equals(AttendanceStatus.present));
    });

    test('toJson should output correct map with ISO8601 date string', () {
      final json = testModel.toJson();

      expect(json['id'], equals(validUuid));
      expect(json['person_id'], equals(validPersonUuid));
      expect(json['name'], equals('Muhammad Ali'));
      expect(json['roll_or_employee_number'], equals('FK-2026-001'));
      expect(json['type'], equals('student'));
      expect(json['status'], equals('present'));
      expect(json['department_or_grade'], equals('Hifz Department'));
      expect(json['date'], equals(testDate.toIso8601String()));
    });

    test(
        'toSupabaseJson should format date as YYYY-MM-DD and preserve valid UUID',
        () {
      final supabaseJson = testModel.toSupabaseJson();

      expect(supabaseJson['id'], equals(validUuid));
      expect(supabaseJson['date'], equals('2026-11-28'));
      expect(supabaseJson['person_id'], equals(validPersonUuid));
      expect(supabaseJson['status'], equals('present'));
      expect(supabaseJson['department_or_grade'], equals('Hifz Department'));
    });

    test(
        'toSupabaseJson should omit non-UUID or empty id for database auto-generation',
        () {
      final nonUuidModel = AttendanceRecordModel(
        id: 'att_temp_123',
        personId: validPersonUuid,
        name: 'Usman Ghani',
        rollOrEmployeeNumber: 'FK-2026-002',
        type: 'student',
        date: testDate,
        status: AttendanceStatus.absent,
        departmentOrGrade: 'Dars-e-Nizami',
      );

      final supabaseJson = nonUuidModel.toSupabaseJson();

      expect(supabaseJson.containsKey('id'), isFalse);
      expect(supabaseJson['person_id'], equals(validPersonUuid));
      expect(supabaseJson['date'], equals('2026-11-28'));
    });

    test('fromEntity should accurately convert an AttendanceRecord entity', () {
      final entity = AttendanceRecord(
        id: 'ent_1',
        personId: 'p_1',
        name: 'Teacher Khalid',
        rollOrEmployeeNumber: 'TCH-02',
        type: 'staff',
        date: DateTime(2026, 11, 28),
        status: AttendanceStatus.late,
        departmentOrGrade: 'Hifz Department',
      );

      final model = AttendanceRecordModel.fromEntity(entity);

      expect(model.id, equals('ent_1'));
      expect(model.personId, equals('p_1'));
      expect(model.name, equals('Teacher Khalid'));
      expect(model.type, equals('staff'));
      expect(model.status, equals(AttendanceStatus.late));
    });
  });
}
