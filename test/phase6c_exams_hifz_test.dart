import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/errors/setup_errors.dart';
import 'package:faiz_ul_kitab/core/export/certificate_pdf.dart';
import 'package:faiz_ul_kitab/core/export/id_card_pdf.dart';
import 'package:faiz_ul_kitab/core/export/report_card_pdf.dart';
import 'package:faiz_ul_kitab/core/export/sanad_pdf.dart';
import 'package:faiz_ul_kitab/core/grading/grading_scale.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/models/exam_result_model.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';
import 'package:faiz_ul_kitab/features/exams/data/datasources/exams_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/exams/domain/exam.dart';
import 'package:faiz_ul_kitab/features/exams/presentation/pages/exams_page.dart';
import 'package:faiz_ul_kitab/features/exams/presentation/widgets/published_exam_results_section.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/models/hifz_record_model.dart';
import 'package:faiz_ul_kitab/features/hifz_management/domain/entities/hifz_record.dart';
import 'package:faiz_ul_kitab/features/hifz_management/domain/hifz_progress.dart';
import 'package:faiz_ul_kitab/features/settings_management/data/models/institution_settings_model.dart';

ExamSubject subject(String id, String name,
        {double total = 100, double pass = 33}) =>
    ExamSubject(
      id: id,
      examId: 'exam1',
      className: 'Class 5',
      subjectName: name,
      totalMarks: total,
      passMarks: pass,
    );

ExamMark mark(String subjectId, String roll, double? obtained,
        {bool absent = false}) =>
    ExamMark(
      examId: 'exam1',
      examSubjectId: subjectId,
      studentName: 'Student $roll',
      rollNumber: roll,
      obtainedMarks: obtained,
      isAbsent: absent,
    );

HifzRecord hifz({
  int para = 10,
  int? ghalti,
  int? targetPara,
  DateTime? targetDate,
  DateTime? date,
  String recordType = 'daily',
}) =>
    HifzRecord(
      id: 'h${date?.day ?? 0}-$para',
      studentId: 's1',
      studentName: 'Ali',
      rollNumber: 'FK-1',
      currentPara: para,
      sabaq: 'sabaq',
      sabqi: 'sabqi',
      manzil: 'manzil',
      grade: HifzGrade.mumtaz,
      recordDate: date ?? DateTime(2026, 12, 1),
      ghaltiCount: ghalti,
      targetPara: targetPara,
      targetDate: targetDate,
      recordType: recordType,
    );

class _SetupMissingExamsDataSource extends Fake
    implements ExamsRemoteDataSource {
  @override
  Future<List<Exam>> getExams() async => throw const Phase6cSetupException();

  @override
  Future<({List<Exam> exams, List<ExamSubject> subjects, List<ExamMark> marks})>
      getPublishedResultsForStudent({
    required String rollNumber,
    String? studentId,
  }) async =>
          throw const Phase6cSetupException();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('grading scale (the one scale)', () {
    test('default scale boundaries A+>=90 ... F<50', () {
      expect(gradeForPercentage(100), 'A+');
      expect(gradeForPercentage(90), 'A+');
      expect(gradeForPercentage(89.9), 'A');
      expect(gradeForPercentage(80), 'A');
      expect(gradeForPercentage(70), 'B');
      expect(gradeForPercentage(60), 'C');
      expect(gradeForPercentage(50), 'D');
      expect(gradeForPercentage(49.9), 'F');
      expect(gradeForPercentage(0), 'F');
      // Old truncated scale gave C at 55 and A+ at 80 on one page;
      // both are gone.
      expect(gradeForPercentage(55), 'D');
      expect(reportCardGrade(80), 'A');
      expect(ExamResultModel.calculateGrade(45), 'F');
    });

    test('custom scale applies everywhere it is passed', () {
      const scale = GradingScale([
        GradeBand('A+', 95),
        GradeBand('A', 85),
        GradeBand('B', 75),
        GradeBand('C', 65),
        GradeBand('D', 55),
        GradeBand('F', 0),
      ]);
      expect(scale.gradeFor(90), 'A');
      expect(reportCardGrade(90, scale), 'A');
      expect(gradeForPercentage(54, scale), 'F');
    });

    test('fromJson: stored shape, flat map, invalid -> default', () {
      final stored = GradingScale.fromJson({
        'bands': [
          {'grade': 'A+', 'min': 95},
          {'grade': 'A', 'min': 85},
          {'grade': 'F', 'min': 0},
        ],
      });
      expect(stored.gradeFor(90), 'A');

      final flat = GradingScale.fromJson({'A+': 92, 'A': 82, 'F': 0});
      expect(flat.gradeFor(91), 'A');

      expect(GradingScale.fromJson(null), GradingScale.defaultScale);
      expect(GradingScale.fromJson('junk'), GradingScale.defaultScale);
      expect(
        GradingScale.fromJson({
          'bands': [
            {'grade': 'A', 'min': 50},
            {'grade': 'B', 'min': 80},
          ],
        }).gradeFor(90),
        'B', // sorted descending, floor F appended; still valid
      );
      // Duplicate grades are invalid -> default.
      expect(
        GradingScale.fromJson({
          'bands': [
            {'grade': 'A', 'min': 80},
            {'grade': 'A', 'min': 70},
          ],
        }),
        GradingScale.defaultScale,
      );
    });

    test('toJson round-trips; validate catches bad thresholds', () {
      const scale = GradingScale([
        GradeBand('A+', 92),
        GradeBand('A', 82),
        GradeBand('F', 0),
      ]);
      expect(GradingScale.fromJson(scale.toJson()), scale);
      expect(scale.isValid, isTrue);

      const bad = GradingScale([
        GradeBand('A+', 80),
        GradeBand('A', 90),
        GradeBand('F', 0),
      ]);
      expect(bad.isValid, isFalse);
      const outOfRange = GradingScale([
        GradeBand('A+', 110),
        GradeBand('F', 0),
      ]);
      expect(outOfRange.isValid, isFalse);
    });

    test('institution settings parse grading_scale, default pre-SQL', () {
      final preSql = InstitutionSettingsModel.fromJson({
        'institution_name': 'Test',
      });
      expect(preSql.gradingScale, GradingScale.defaultScale);

      final withScale = InstitutionSettingsModel.fromJson({
        'institution_name': 'Test',
        'grading_scale': {
          'bands': [
            {'grade': 'A+', 'min': 95},
            {'grade': 'F', 'min': 0},
          ],
        },
      });
      expect(withScale.gradingScale.gradeFor(90), 'F');
      // Save payload must not carry the column (pre-SQL safe).
      expect(withScale.toSupabaseJson().containsKey('grading_scale'), isFalse);
    });

    test('legacy result model recomputes grade through the one scale', () {
      final result = ExamResultModel.fromJson({
        'id': 'r1',
        'student_name': 'Ali',
        'roll_number': '1',
        'subject': 'Quran',
        'total_marks': 100,
        'obtained_marks': 55,
        'grade': 'C', // stored by the old truncated scale
      });
      expect(result.grade, 'D');
    });
  });

  group('marks validation', () {
    test('blank ok, within total ok, over total / negative / junk fail', () {
      expect(validateMarksText('', 100), isNull);
      expect(validateMarksText('  ', 100), isNull);
      expect(validateMarksText('85', 100), isNull);
      expect(validateMarksText('100', 100), isNull);
      expect(validateMarksText('0', 100), isNull);
      expect(validateMarksText('100.5', 100), isNotNull);
      expect(validateMarksText('-1', 100), isNotNull);
      expect(validateMarksText('abc', 100), isNotNull);
      expect(validateMarksText('999', 100, isAbsent: true), isNull);
    });
  });

  group('result sheet + dense-rank positions', () {
    final subjects = [subject('s1', 'Quran'), subject('s2', 'Math')];
    final roster = [
      const ExamRosterStudent(name: 'Amina', rollNumber: '1', sectionName: 'A'),
      const ExamRosterStudent(name: 'Bilal', rollNumber: '2', sectionName: 'A'),
      const ExamRosterStudent(name: 'Chand', rollNumber: '3', sectionName: 'B'),
      const ExamRosterStudent(
          name: 'Danish', rollNumber: '4', sectionName: 'B'),
      const ExamRosterStudent(name: 'Eman', rollNumber: '5', sectionName: 'B'),
    ];
    final marks = [
      mark('s1', '1', 90), mark('s2', '1', 90), // 90% pos 1
      mark('s1', '2', 80), mark('s2', '2', 80), // 80% pos 2 (tie)
      mark('s1', '3', 80), mark('s2', '3', 80), // 80% pos 2 (tie)
      mark('s1', '4', 70), mark('s2', '4', 60), // 65% pos 3 (dense)
      mark('s1', '5', 20), mark('s2', '5', null, absent: true), // fail
    ];

    test('dense ranks 1,2,2,3 with section positions', () {
      final rows =
          buildResultSheet(subjects: subjects, marks: marks, roster: roster);
      expect(rows.map((r) => r.student.rollNumber).toList(),
          ['1', '2', '3', '4', '5']);
      expect(rows.map((r) => r.position).toList(), [1, 2, 2, 3, 4]);
      // Section A: rolls 1,2 -> 1,2. Section B: rolls 3,4,5 -> 1,2,3.
      expect(rows.map((r) => r.sectionPosition).toList(), [1, 2, 1, 2, 3]);
      expect(rows.first.grade, 'A+');
      expect(rows.first.percentage, 90);
      expect(rows.first.isPass, isTrue);
    });

    test('pass/fail per pass marks; absent and missing fail', () {
      final rows =
          buildResultSheet(subjects: subjects, marks: marks, roster: roster);
      final eman = rows.last;
      expect(eman.isPass, isFalse);
      expect(eman.obtainedMarks, 20);
      expect(eman.hasMissingMarks, isFalse); // absent counts as entered

      final missing = buildResultSheet(
        subjects: subjects,
        marks: [mark('s1', '1', 90)],
        roster: roster,
      );
      final amina = missing.firstWhere((r) => r.student.rollNumber == '1');
      expect(amina.hasMissingMarks, isTrue);
      expect(amina.isPass, isFalse);
      // Students with no marks at all get no position.
      final bilal = missing.firstWhere((r) => r.student.rollNumber == '2');
      expect(bilal.position, isNull);
    });

    test('mark-only students (not on roster) still appear', () {
      final rows = buildResultSheet(
        subjects: subjects,
        marks: [mark('s1', '99', 95), mark('s2', '99', 95)],
        roster: const [],
      );
      expect(rows, hasLength(1));
      expect(rows.first.student.rollNumber, '99');
      expect(rows.first.position, 1);
    });

    test('denseRanks ties and ordering', () {
      expect(denseRanks([90, 80, 80, 70]), [1, 2, 2, 3]);
      expect(denseRanks([50, 50, 50]), [1, 1, 1]);
      expect(denseRanks([]), isEmpty);
    });
  });

  group('published-only filtering', () {
    const published = Exam(id: 'e1', name: 'Mid', isPublished: true);
    const draft = Exam(id: 'e2', name: 'Final');

    test('parent/student see published only; staff see all', () {
      final exams = [published, draft];
      expect(visibleExamsForRole(exams, UserRole.parent), [published]);
      expect(visibleExamsForRole(exams, UserRole.student), [published]);
      expect(visibleExamsForRole(exams, UserRole.teacher), exams);
      expect(visibleExamsForRole(exams, UserRole.accountant), exams);
      expect(visibleExamsForRole(exams, null), isEmpty);
    });

    test('publishedOnlyMarks drops draft exam marks', () {
      final marks = [
        const ExamMark(
            examId: 'e1',
            examSubjectId: 's1',
            rollNumber: '1',
            obtainedMarks: 80),
        const ExamMark(
            examId: 'e2',
            examSubjectId: 's2',
            rollNumber: '1',
            obtainedMarks: 90),
      ];
      final filtered = publishedOnlyMarks(marks, [published, draft]);
      expect(filtered, hasLength(1));
      expect(filtered.first.examId, 'e1');
    });
  });

  group('phase6c setup detection', () {
    test('missing exams table / grading_scale column detected', () {
      expect(
        isPhase6cSetupMissing(const PostgrestException(
          message:
              "Could not find the table 'public.exams' in the schema cache",
          code: 'PGRST205',
        )),
        isTrue,
      );
      expect(
        isPhase6cSetupMissing(const PostgrestException(
          message:
              "Could not find the 'grading_scale' column of 'institution_settings'",
          code: 'PGRST204',
        )),
        isTrue,
      );
      expect(
        isPhase6cSetupMissing(const PostgrestException(
          message: 'column hifz_records.ghalti_count does not exist',
          code: '42703',
        )),
        isTrue,
      );
    });

    test('unrelated errors are not misclassified', () {
      // RLS denial on exams is not a setup problem.
      expect(
        isPhase6cSetupMissing(const PostgrestException(
          message: 'permission denied for table exams',
          code: '42501',
        )),
        isFalse,
      );
      // Missing Phase 6a table names its own file, not 6c.
      expect(
        isPhase6cSetupMissing(const PostgrestException(
          message:
              "Could not find the table 'public.classes' in the schema cache",
          code: 'PGRST205',
        )),
        isFalse,
      );
      expect(isPhase6cSetupMissing(null), isFalse);
      expect(phase6cSetupUrdu, contains('phase6c_exams_hifz.sql'));
    });
  });

  group('hifz structured model', () {
    test('structured fields parse and serialize; pre-SQL rows null', () {
      final parsed = HifzRecordModel.fromJson({
        'id': 'h1',
        'student_name': 'Ali',
        'roll_number': '1',
        'current_para': 12,
        'sabaq': 'x',
        'sabqi': 'y',
        'manzil': 'z',
        'grade': 'mumtaz',
        'record_date': '2026-12-01',
        'sabaq_surah': '12. Yusuf',
        'sabaq_ayah_from': 4,
        'sabaq_ayah_to': 10,
        'ghalti_count': 3,
        'target_para': 15,
        'target_date': '2027-01-15',
        'record_type': 'para_test',
        'nazra_level': 'nazra',
        'nazra_para': 5,
        'nazra_page': 9,
      });
      expect(parsed.sabaqSurah, '12. Yusuf');
      expect(parsed.ghaltiCount, 3);
      expect(parsed.recordType, 'para_test');
      expect(parsed.hasStructuredDetails, isTrue);

      final payload = parsed.toSupabaseJson();
      expect(payload['sabaq_surah'], '12. Yusuf');
      expect(payload['record_type'], 'para_test');
      expect(payload['target_date'], '2027-01-15');

      final legacy = HifzRecordModel.fromJson({
        'id': 'h2',
        'student_name': 'Ali',
        'roll_number': '1',
        'current_para': 3,
        'sabaq': 'x',
        'sabqi': 'y',
        'manzil': 'z',
        'grade': 'jayyid',
        'record_date': '2026-12-01',
      });
      expect(legacy.sabaqSurah, isNull);
      expect(legacy.recordType, 'daily');
      expect(legacy.hasStructuredDetails, isFalse);
    });

    test('surah list has 114 entries', () {
      expect(surahNames, hasLength(114));
      expect(surahLabels.first, '1. Al-Fatiha');
      expect(surahLabels.last, '114. An-Nas');
    });

    test('structured validation ranges', () {
      expect(validateHifzStructured(), isNull);
      expect(validateHifzStructured(sabqiPara: 31), isNotNull);
      expect(
          validateHifzStructured(sabaqAyahFrom: 10, sabaqAyahTo: 4), isNotNull);
      expect(validateHifzStructured(ghaltiCount: -1), isNotNull);
      expect(
          validateHifzStructured(
              sabaqAyahFrom: 1, sabaqAyahTo: 7, ghaltiCount: 0),
          isNull);
    });
  });

  group('hifz target + ghalti trend', () {
    test('target status: days remaining, paras to go, overdue', () {
      final records = [
        hifz(
            para: 12,
            targetPara: 15,
            targetDate: DateTime(2026, 12, 31),
            date: DateTime(2026, 12, 10)),
      ];
      final status = hifzTargetStatus(records, today: DateTime(2026, 12, 11));
      expect(status.currentPara, 12);
      expect(status.daysRemaining, 20);
      expect(status.parasRemaining, 3);
      expect(status.isOverdue, isFalse);
      expect(status.isReached, isFalse);

      final overdue = hifzTargetStatus(records, today: DateTime(2027, 1, 5));
      expect(overdue.isOverdue, isTrue);
      expect(overdue.daysRemaining, -5);

      final reached = hifzTargetStatus([hifz(para: 15, targetPara: 15)],
          today: DateTime(2026, 12, 11));
      expect(reached.isReached, isTrue);
      expect(reached.parasRemaining, 0);

      expect(hifzTargetStatus(const []).hasTarget, isFalse);
    });

    test('target taken from newest record that sets one', () {
      final records = [
        hifz(para: 12, date: DateTime(2026, 12, 10)),
        hifz(
            para: 11,
            targetPara: 20,
            targetDate: DateTime(2027, 3, 1),
            date: DateTime(2026, 12, 1)),
      ];
      final status = hifzTargetStatus(records, today: DateTime(2026, 12, 11));
      expect(status.currentPara, 12);
      expect(status.targetPara, 20);
      expect(status.parasRemaining, 8);
    });

    test('ghalti trend average + direction', () {
      final improving = ghaltiTrend([
        hifz(ghalti: 1, date: DateTime(2026, 12, 8)),
        hifz(ghalti: 2, date: DateTime(2026, 12, 7)),
        hifz(ghalti: 5, date: DateTime(2026, 12, 6)),
        hifz(ghalti: 6, date: DateTime(2026, 12, 5)),
        hifz(date: DateTime(2026, 12, 4)), // no count: skipped
      ]);
      expect(improving.entries, hasLength(4));
      expect(improving.average, 3.5);
      expect(improving.direction, 'improving');

      final worsening = ghaltiTrend([
        hifz(ghalti: 6, date: DateTime(2026, 12, 8)),
        hifz(ghalti: 5, date: DateTime(2026, 12, 7)),
        hifz(ghalti: 1, date: DateTime(2026, 12, 6)),
        hifz(ghalti: 2, date: DateTime(2026, 12, 5)),
      ]);
      expect(worsening.direction, 'worsening');

      final sparse = ghaltiTrend([hifz(ghalti: 3)]);
      expect(sparse.average, 3);
      expect(sparse.direction, isNull);
      expect(ghaltiTrend(const []).average, isNull);
    });

    test('sanad number suggestion', () {
      expect(
        suggestSanadNumber(
            rollNumber: 'FK-104', completedAt: DateTime(2026, 12, 14)),
        'SANAD-2026-FK-104',
      );
      expect(
        suggestSanadNumber(rollNumber: '  ', completedAt: DateTime(2027)),
        'SANAD-2027-STUDENT',
      );
    });
  });

  group('PDF smoke tests', () {
    final institution = defaultInstitutionSettings.copyWith(
      institutionName: 'فیض الکتاب مدرسہ',
      address: 'Test Address',
    );

    bool isPdf(List<int> bytes) =>
        bytes.length > 4 && latin1.decode(bytes.take(4).toList()) == '%PDF';

    test('ID cards PDF (bulk + Urdu name, initials fallback)', () async {
      final bytes = await buildIdCardsPdf(
        [
          const IdCardData(
            name: 'محمد علی',
            idNumber: 'FK-1',
            line1: 'Hifz • Section A',
            line2: 'Father: احمد',
            phone: '0300-1234567',
          ),
          for (var i = 2; i <= 12; i++)
            IdCardData(name: 'Student $i', idNumber: 'FK-$i'),
          const IdCardData(
            name: 'Ustad Sahib',
            idNumber: 'EMP-1',
            idLabel: 'Employee ID',
            line1: 'Qari',
            badge: 'TEACHER',
          ),
        ],
        institution,
      );
      expect(isPdf(bytes), isTrue);
    });

    test('certificates PDF: leaving/character/merit', () async {
      for (final type in CertificateType.values) {
        final bytes = await buildCertificatePdf(
          CertificateData(
            type: type,
            studentName: 'محمد علی',
            fatherName: 'احمد خان',
            rollNumber: 'FK-1',
            className: 'Hifz',
            certificateNumber: suggestCertificateNumber(
                type: type,
                rollNumber: 'FK-1',
                issueDate: DateTime(2026, 12, 14)),
            issueDate: DateTime(2026, 12, 14),
            details: const {'Position': '1st'},
          ),
          institution,
        );
        expect(isPdf(bytes), isTrue, reason: '$type');
      }
    });

    test('sanad PDF', () async {
      final bytes = await buildSanadPdf(
        SanadData(
          studentName: 'محمد علی',
          fatherName: 'احمد خان',
          rollNumber: 'FK-1',
          completionDate: DateTime(2026, 12, 14),
          sanadNumber: 'SANAD-2026-FK-1',
        ),
        institution,
      );
      expect(isPdf(bytes), isTrue);
    });

    test('report card with exam info (position/attendance/absent)', () async {
      final bytes = await buildReportCardPdf(
        const ReportCardStudent(
            name: 'محمد علی', rollNumber: 'FK-1', department: 'Hifz'),
        [
          ExamResultModel(
            id: '',
            studentId: '',
            studentName: 'محمد علی',
            rollNumber: 'FK-1',
            examTitle: 'Mid Term',
            department: 'Hifz',
            subject: 'قرآن',
            totalMarks: 100,
            obtainedMarks: 92,
            percentage: 92,
            grade: 'A+',
            teacherRemarks: 'ممتاز',
            examDate: DateTime(2026, 12, 14),
          ),
          ExamResultModel(
            id: '',
            studentId: '',
            studentName: 'محمد علی',
            rollNumber: 'FK-1',
            examTitle: 'Mid Term',
            department: 'Hifz',
            subject: 'Math',
            totalMarks: 50,
            obtainedMarks: 0,
            percentage: 0,
            grade: 'F',
            teacherRemarks: '',
            examDate: DateTime(2026, 12, 14),
            isAbsent: true,
          ),
        ],
        institution,
        examInfo: const ReportCardExamInfo(
          examName: 'Mid Term',
          term: 'Term 1',
          academicYear: '1447-1448 AH',
          position: 2,
          sectionPosition: 1,
          sectionName: 'A',
          attendanceSummary: 'Present 42 / 45 days (93.3%)',
          isPass: false,
        ),
      );
      expect(isPdf(bytes), isTrue);
    });
  });

  group('graceful pre-SQL UI', () {
    testWidgets('Exams page shows Urdu setup state naming phase6c',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: ExamsPage(dataSource: _SetupMissingExamsDataSource()),
      ));
      await tester.pumpAndSettle();
      expect(find.textContaining('phase6c_exams_hifz.sql'), findsWidgets);
    });

    testWidgets('published results section hides itself pre-SQL',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: PublishedExamResultsSection(
            rollNumber: 'FK-1',
            dataSource: _SetupMissingExamsDataSource(),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.textContaining('Published Exam Results'), findsNothing);
    });
  });
}
