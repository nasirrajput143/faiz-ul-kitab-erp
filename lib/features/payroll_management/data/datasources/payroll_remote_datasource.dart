import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/audit/audit_logger.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/errors/setup_errors.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/finance_depth.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/finance_math.dart'
    show roundMoney;
import 'package:faiz_ul_kitab/features/payroll_management/domain/entities/payroll.dart';
import 'package:faiz_ul_kitab/features/payroll_management/domain/payroll_math.dart';

/// Phase 6b payroll datasource: salary profiles, monthly runs,
/// payslips and salary advances (supabase/phase6b_finance.sql).
///
/// Flow: generate a DRAFT run from active salary profiles (planned
/// advance recovery is shown on each payslip but advances are not
/// touched yet) -> adjust payslips (bonus / absent deduction) ->
/// FINALIZE (locks the run; advance recovery is applied oldest-first
/// and salary_advances.recovered_amount is updated) -> mark payslips
/// / the whole run paid. Paid payslip totals feed the finance
/// overview as a derived expense line; they are never copied into
/// financial_transactions (see FinanceOverviewExtras).
///
/// Missing tables -> Phase6bSetupException (Urdu setup state).
class PayrollRemoteDataSource {
  final SupabaseClientService? supabaseService;

  PayrollRemoteDataSource({this.supabaseService});

  SupabaseClient get _client => resolveSupabaseClient(supabaseService);

  Future<T> _guard<T>(Future<T> Function() operation) async {
    try {
      return await operation();
    } catch (e) {
      if (isPhase6bSetupMissing(e)) throw const Phase6bSetupException();
      rethrow;
    }
  }

  List<Map<String, dynamic>> _rows(Object? data) => (data as List)
      .map((item) => Map<String, dynamic>.from(item as Map))
      .toList();

  static String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  Future<Map<String, ({String name, String employeeId, String designation})>>
      _teacherNames() async {
    final data = await _client
        .from('teachers')
        .select('id, name, employee_id, designation');
    return {
      for (final row in _rows(data))
        row['id'].toString(): (
          name: row['name']?.toString() ?? '',
          employeeId: row['employee_id']?.toString() ?? '',
          designation: row['designation']?.toString() ?? '',
        ),
    };
  }

  // -------------------------------------------------------------------------
  // Salary profiles
  // -------------------------------------------------------------------------

  Future<List<SalaryProfile>> getSalaryProfiles() => _guard(() async {
        final data = await _client.from('salary_profiles').select();
        final teachers = await _teacherNames();
        final profiles = _rows(data)
            .map((row) => SalaryProfile.fromJson(
                  row,
                  teacherName:
                      teachers[row['teacher_id'].toString()]?.name ?? '',
                  employeeId:
                      teachers[row['teacher_id'].toString()]?.employeeId ?? '',
                ))
            .toList()
          ..sort((a, b) => a.teacherName.compareTo(b.teacherName));
        return profiles;
      });

  Future<void> saveSalaryProfile({
    String? id,
    required String teacherId,
    required double basic,
    required List<AmountRow> allowances,
    required List<AmountRow> deductions,
    bool isActive = true,
  }) =>
      _guard(() async {
        final payload = {
          'teacher_id': teacherId,
          'basic': basic,
          'allowances': AmountRow.listToJson(allowances),
          'deductions': AmountRow.listToJson(deductions),
          'is_active': isActive,
          'updated_at': DateTime.now().toIso8601String(),
        };
        if (id != null && isUuidValue(id)) {
          await _client.from('salary_profiles').update(payload).eq('id', id);
        } else {
          await _client.from('salary_profiles').insert(payload);
        }
      });

  Future<void> setSalaryProfileActive(String id, bool isActive) =>
      _guard(() async {
        await _client
            .from('salary_profiles')
            .update({'is_active': isActive}).eq('id', id);
      });

  // -------------------------------------------------------------------------
  // Advances
  // -------------------------------------------------------------------------

  Future<List<SalaryAdvance>> getAdvances({String? teacherId}) =>
      _guard(() async {
        var query = _client.from('salary_advances').select();
        if (teacherId != null && teacherId.isNotEmpty) {
          query = query.eq('teacher_id', teacherId);
        }
        final data = await query
            .order('date', ascending: true)
            .order('created_at', ascending: true);
        final teachers = await _teacherNames();
        return _rows(data)
            .map((row) => SalaryAdvance.fromJson(
                  row,
                  teacherName:
                      teachers[row['teacher_id'].toString()]?.name ?? '',
                ))
            .toList();
      });

  Future<void> addAdvance({
    required String teacherId,
    required double amount,
    required DateTime date,
    required String reason,
  }) =>
      _guard(() async {
        await _client.from('salary_advances').insert({
          'teacher_id': teacherId,
          'amount': amount,
          'recovered_amount': 0,
          'date': _dateOnly(date),
          'reason': reason.trim().isEmpty ? null : reason.trim(),
          'status': 'outstanding',
        });
      });

  Map<String, List<SalaryAdvance>> _advancesByTeacher(
      List<SalaryAdvance> advances) {
    final byTeacher = <String, List<SalaryAdvance>>{};
    for (final advance in advances) {
      byTeacher.putIfAbsent(advance.teacherId, () => []).add(advance);
    }
    return byTeacher;
  }

  // -------------------------------------------------------------------------
  // Runs + payslips
  // -------------------------------------------------------------------------

  Future<List<PayrollRun>> getRuns() => _guard(() async {
        final data = await _client
            .from('payroll_runs')
            .select()
            .order('created_at', ascending: false);
        return _rows(data).map(PayrollRun.fromJson).toList();
      });

  Future<List<Payslip>> getPayslips(String runId) => _guard(() async {
        final data =
            await _client.from('payslips').select().eq('run_id', runId);
        final teachers = await _teacherNames();
        final payslips = _rows(data)
            .map((row) => Payslip.fromJson(
                  row,
                  teacherName:
                      teachers[row['teacher_id'].toString()]?.name ?? '',
                  employeeId:
                      teachers[row['teacher_id'].toString()]?.employeeId ?? '',
                  designation:
                      teachers[row['teacher_id'].toString()]?.designation ?? '',
                ))
            .toList()
          ..sort((a, b) => a.teacherName.compareTo(b.teacherName));
        return payslips;
      });

  /// Payslip payloads for [profiles] with PLANNED advance recovery
  /// (oldest-first, capped so net >= 0). Advances themselves are
  /// only updated on finalize.
  List<Map<String, dynamic>> _draftPayslipPayloads({
    required String runId,
    required List<SalaryProfile> profiles,
    required Map<String, List<SalaryAdvance>> advancesByTeacher,
  }) {
    return [
      for (final profile in profiles)
        () {
          final cap = maxAdvanceRecovery(
            basic: profile.basic,
            allowancesTotal: profile.allowancesTotal,
            deductionsTotal: profile.deductionsTotal,
          );
          final recovery = totalAllocated(allocateAdvanceRecovery(
            advances: advancesByTeacher[profile.teacherId] ?? const [],
            cap: cap,
          ));
          return <String, dynamic>{
            'run_id': runId,
            'teacher_id': profile.teacherId,
            'basic': profile.basic,
            'allowances': AmountRow.listToJson(profile.allowances),
            'deductions': AmountRow.listToJson(profile.deductions),
            'allowances_total': roundMoney(profile.allowancesTotal),
            'deductions_total': roundMoney(profile.deductionsTotal),
            'advance_recovery': recovery,
            'absent_days': 0,
            'absent_deduction': 0,
            'bonus': 0,
            'net_amount': payslipNet(
              basic: profile.basic,
              allowancesTotal: profile.allowancesTotal,
              deductionsTotal: profile.deductionsTotal,
              advanceRecovery: recovery,
            ),
            'status': 'pending',
          };
        }(),
    ];
  }

  double _payloadTotal(List<Map<String, dynamic>> payloads) => payloads
      .fold<double>(0, (sum, p) => sum + (p['net_amount'] as num).toDouble());

  /// Generates a draft run for [month] from active salary profiles.
  /// Throws a user-facing error when a run for the month already
  /// exists (regenerate the draft instead; finalized/paid months are
  /// locked) or when there are no active profiles.
  Future<PayrollRun> generateRun(String month) => _guard(() async {
        final existing = await getRuns();
        for (final run in existing) {
          if (run.month.trim().toLowerCase() == month.trim().toLowerCase()) {
            throw UserFacingException(
              urduMessage: run.isDraft
                  ? 'اس مہینے کی تنخواہ کا مسودہ پہلے سے موجود ہے۔ '
                      'اسے دوبارہ بنانے کا بٹن استعمال کریں۔'
                  : 'اس مہینے کی تنخواہ حتمی/ادا ہو چکی ہے، '
                      'دوبارہ نہیں بن سکتی۔',
              englishMessage: run.isDraft
                  ? 'A draft payroll for this month already exists. '
                      'Use Regenerate draft instead.'
                  : 'Payroll for this month is already '
                      '${run.status.name} and cannot be regenerated.',
            );
          }
        }

        final profiles =
            (await getSalaryProfiles()).where((p) => p.isActive).toList();
        if (profiles.isEmpty) {
          throw const UserFacingException(
            urduMessage: 'کوئی فعال تنخواہ پروفائل موجود نہیں۔ پہلے اساتذہ کی '
                'تنخواہ پروفائل بنائیں۔',
            englishMessage: 'No active salary profiles. Create teacher salary '
                'profiles first.',
          );
        }
        final advancesByTeacher = _advancesByTeacher(await getAdvances());

        final inserted = await _client
            .from('payroll_runs')
            .insert({'month': month.trim(), 'status': 'draft'})
            .select()
            .single();
        final run = PayrollRun.fromJson(Map<String, dynamic>.from(inserted));

        final payloads = _draftPayslipPayloads(
          runId: run.id,
          profiles: profiles,
          advancesByTeacher: advancesByTeacher,
        );
        try {
          await _client.from('payslips').insert(payloads);
          await _client.from('payroll_runs').update(
              {'total_amount': _payloadTotal(payloads)}).eq('id', run.id);
        } catch (e) {
          // Do not leave an empty run blocking the month.
          try {
            await _client.from('payroll_runs').delete().eq('id', run.id);
          } catch (_) {}
          rethrow;
        }
        return run;
      });

  /// Regenerates a DRAFT run from current profiles (adjustments on
  /// the old draft payslips are discarded — the UI confirms first).
  Future<void> regenerateDraftRun(PayrollRun run) => _guard(() async {
        if (!run.isDraft) {
          throw const UserFacingException(
            urduMessage: 'صرف مسودہ دوبارہ بن سکتا ہے۔',
            englishMessage: 'Only a draft payroll can be regenerated.',
          );
        }
        final profiles =
            (await getSalaryProfiles()).where((p) => p.isActive).toList();
        if (profiles.isEmpty) {
          throw const UserFacingException(
            urduMessage: 'کوئی فعال تنخواہ پروفائل موجود نہیں۔',
            englishMessage: 'No active salary profiles.',
          );
        }
        final advancesByTeacher = _advancesByTeacher(await getAdvances());
        await _client.from('payslips').delete().eq('run_id', run.id);
        final payloads = _draftPayslipPayloads(
          runId: run.id,
          profiles: profiles,
          advancesByTeacher: advancesByTeacher,
        );
        await _client.from('payslips').insert(payloads);
        await _client
            .from('payroll_runs')
            .update({'total_amount': _payloadTotal(payloads)}).eq('id', run.id);
      });

  /// Adjusts one draft payslip: bonus and/or absent days. The absent
  /// deduction (basic/30 x days) is only applied when [applyAbsent]
  /// is ticked. Planned advance recovery is recomputed against the
  /// new cap so net never goes below 0.
  Future<Payslip> adjustPayslip({
    required Payslip payslip,
    required double bonus,
    required int absentDays,
    required bool applyAbsent,
  }) =>
      _guard(() async {
        final runRow = await _client
            .from('payroll_runs')
            .select('status')
            .eq('id', payslip.runId)
            .maybeSingle();
        if (runRow?['status']?.toString() != 'draft') {
          throw const UserFacingException(
            urduMessage: 'یہ تنخواہ حتمی ہو چکی ہے، پے سلپ نہیں بدل سکتی۔',
            englishMessage:
                'This payroll run is finalized; payslips are locked.',
          );
        }
        final absentDeduction = applyAbsent
            ? absentDeductionFor(basic: payslip.basic, absentDays: absentDays)
            : 0.0;
        final advances = await getAdvances(teacherId: payslip.teacherId);
        final cap = maxAdvanceRecovery(
          basic: payslip.basic,
          allowancesTotal: payslip.allowancesTotal,
          deductionsTotal: payslip.deductionsTotal,
          bonus: bonus,
          absentDeduction: absentDeduction,
        );
        final recovery = totalAllocated(
            allocateAdvanceRecovery(advances: advances, cap: cap));
        final net = payslipNet(
          basic: payslip.basic,
          allowancesTotal: payslip.allowancesTotal,
          deductionsTotal: payslip.deductionsTotal,
          bonus: bonus,
          absentDeduction: absentDeduction,
          advanceRecovery: recovery,
        );
        await _client.from('payslips').update({
          'bonus': roundMoney(bonus),
          'absent_days': applyAbsent ? absentDays : 0,
          'absent_deduction': absentDeduction,
          'advance_recovery': recovery,
          'net_amount': net,
        }).eq('id', payslip.id);

        // Keep the run total in sync.
        final siblings = await getPayslips(payslip.runId);
        final total = siblings.fold<double>(
            0, (sum, p) => sum + (p.id == payslip.id ? net : p.netAmount));
        await _client.from('payroll_runs').update(
            {'total_amount': roundMoney(total)}).eq('id', payslip.runId);

        return payslip.copyWith(
          bonus: roundMoney(bonus),
          absentDays: applyAbsent ? absentDays : 0,
          absentDeduction: absentDeduction,
          advanceRecovery: recovery,
          netAmount: net,
        );
      });

  /// Finalizes a draft run: advance recovery is recomputed from the
  /// CURRENT outstanding advances (oldest-first, capped per payslip),
  /// applied to salary_advances, payslip nets are locked, and the
  /// run becomes finalized. After this, payslips can only be marked
  /// paid — no more adjustments.
  Future<void> finalizeRun(PayrollRun run) => _guard(() async {
        if (!run.isDraft) {
          throw const UserFacingException(
            urduMessage: 'یہ تنخواہ پہلے ہی حتمی ہو چکی ہے۔',
            englishMessage: 'This payroll run is already finalized.',
          );
        }
        final payslips = await getPayslips(run.id);
        if (payslips.isEmpty) {
          throw const UserFacingException(
            urduMessage: 'اس مسودے میں کوئی پے سلپ نہیں ہے۔',
            englishMessage: 'This draft has no payslips.',
          );
        }
        final advances = await getAdvances();
        final advancesByTeacher = _advancesByTeacher(advances);
        final advanceById = {for (final a in advances) a.id: a};

        var total = 0.0;
        for (final payslip in payslips) {
          final cap = maxAdvanceRecovery(
            basic: payslip.basic,
            allowancesTotal: payslip.allowancesTotal,
            deductionsTotal: payslip.deductionsTotal,
            bonus: payslip.bonus,
            absentDeduction: payslip.absentDeduction,
          );
          final allocations = allocateAdvanceRecovery(
            advances: advancesByTeacher[payslip.teacherId] ?? const [],
            cap: cap,
          );
          final recovery = totalAllocated(allocations);
          final net = payslipNet(
            basic: payslip.basic,
            allowancesTotal: payslip.allowancesTotal,
            deductionsTotal: payslip.deductionsTotal,
            bonus: payslip.bonus,
            absentDeduction: payslip.absentDeduction,
            advanceRecovery: recovery,
          );
          total += net;

          for (final allocation in allocations) {
            final advance = advanceById[allocation.advanceId]!;
            final newRecovered =
                roundMoney(advance.recoveredAmount + allocation.amount);
            await _client.from('salary_advances').update({
              'recovered_amount': newRecovered,
              'status': advanceStatusName(
                amount: advance.amount,
                recoveredAmount: newRecovered,
              ),
            }).eq('id', advance.id);
            // Keep the in-memory copy current for later payslips.
            advanceById[advance.id] = SalaryAdvance(
              id: advance.id,
              teacherId: advance.teacherId,
              teacherName: advance.teacherName,
              amount: advance.amount,
              recoveredAmount: newRecovered,
              date: advance.date,
              reason: advance.reason,
              createdAt: advance.createdAt,
            );
            advancesByTeacher[payslip.teacherId] = [
              for (final a in advancesByTeacher[payslip.teacherId]!)
                if (a.id == advance.id) advanceById[advance.id]! else a,
            ];
          }

          await _client.from('payslips').update({
            'advance_recovery': recovery,
            'net_amount': net,
          }).eq('id', payslip.id);
        }

        await _client.from('payroll_runs').update({
          'status': 'finalized',
          'total_amount': roundMoney(total),
          'finalized_at': DateTime.now().toIso8601String(),
        }).eq('id', run.id);
        // Phase 7c audit (fire-and-forget, silent pre-SQL).
        AuditLogger.log(
          AuditActions.payrollFinalized,
          'payroll_run',
          entityId: run.id,
          summary: 'Finalized payroll for ${run.month}: '
              '${payslips.length} payslip(s), total Rs ${roundMoney(total)}',
        );
      });

  /// Marks one payslip paid; when every payslip in the run is paid
  /// the run itself becomes paid.
  Future<void> markPayslipPaid(Payslip payslip) => _guard(() async {
        final runRow = await _client
            .from('payroll_runs')
            .select('status')
            .eq('id', payslip.runId)
            .maybeSingle();
        if (runRow?['status']?.toString() == 'draft') {
          throw const UserFacingException(
            urduMessage: 'پہلے تنخواہ حتمی کریں، پھر ادائیگی درج کریں۔',
            englishMessage:
                'Finalize the payroll run before marking payslips paid.',
          );
        }
        await _client.from('payslips').update({
          'status': 'paid',
          'paid_at': DateTime.now().toIso8601String(),
        }).eq('id', payslip.id);
        final siblings = await getPayslips(payslip.runId);
        if (siblings.every((p) => p.id == payslip.id || p.isPaid)) {
          await _client
              .from('payroll_runs')
              .update({'status': 'paid'}).eq('id', payslip.runId);
        }
        // Phase 7c audit (fire-and-forget, silent pre-SQL).
        AuditLogger.log(
          AuditActions.payrollPaid,
          'payslip',
          entityId: payslip.id,
          summary: 'Marked payslip paid for ${payslip.teacherName} '
              '(Rs ${payslip.netAmount})',
        );
      });

  Future<void> markRunPaid(PayrollRun run) => _guard(() async {
        await _client
            .from('payslips')
            .update({
              'status': 'paid',
              'paid_at': DateTime.now().toIso8601String(),
            })
            .eq('run_id', run.id)
            .eq('status', 'pending');
        await _client
            .from('payroll_runs')
            .update({'status': 'paid'}).eq('id', run.id);
        // Phase 7c audit (fire-and-forget, silent pre-SQL).
        AuditLogger.log(
          AuditActions.payrollPaid,
          'payroll_run',
          entityId: run.id,
          summary: 'Marked whole payroll run paid for ${run.month} '
              '(Rs ${run.totalAmount})',
        );
      });

  /// Absent-day counts per teacher id for a display month
  /// ('December 2026'), from staff attendance records. Empty when the
  /// month label cannot be parsed (suggestion simply unavailable).
  Future<Map<String, int>> getAbsentCounts(String monthLabel) async {
    final parsed = parseDisplayMonth(monthLabel);
    if (parsed == null) return const {};
    final start = DateTime(parsed.year, parsed.month, 1);
    final end = DateTime(parsed.year, parsed.month + 1, 1);
    final data = await _client
        .from('attendance_records')
        .select('person_id, status, type, date')
        .eq('type', 'staff')
        .eq('status', 'absent')
        .gte('date', _dateOnly(start))
        .lt('date', _dateOnly(end));
    final counts = <String, int>{};
    for (final row in _rows(data)) {
      final personId = row['person_id']?.toString() ?? '';
      if (personId.isEmpty) continue;
      counts[personId] = (counts[personId] ?? 0) + 1;
    }
    return counts;
  }
}
