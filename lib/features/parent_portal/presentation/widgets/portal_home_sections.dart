import 'package:flutter/material.dart';
import 'package:faiz_ul_kitab/core/export/export_helpers.dart';
import 'package:faiz_ul_kitab/core/export/report_card_pdf.dart';
import 'package:faiz_ul_kitab/core/i18n/i18n.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/core/utils/money_format.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/models/exam_result_model.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/data/models/calendar_event_model.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/data/models/leave_application_model.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/domain/calendar_leave_logic.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/fee_voucher.dart';
import 'package:faiz_ul_kitab/features/finance_management/domain/entities/finance_depth.dart';
import 'package:faiz_ul_kitab/features/notices/data/models/notice_model.dart';
import 'package:faiz_ul_kitab/features/parent_portal/data/portal_home_datasource.dart';
import 'package:faiz_ul_kitab/features/parent_portal/domain/portal_home_logic.dart';

/// Phase 8A shared portal-home sections, used by BOTH the parent
/// portal (per linked child) and the student portal (self) so the two
/// homes cannot drift apart. All data arrives pre-scoped in
/// [PortalHomeData]; these widgets only render it. Layout uses
/// directional padding/alignment so Urdu RTL mirrors correctly.

class PortalSectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final Widget child;
  final String? actionLabel;
  final VoidCallback? onAction;

  const PortalSectionCard({
    super.key,
    required this.title,
    required this.icon,
    required this.color,
    required this.child,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 1.5,
      child: Padding(
        padding: const EdgeInsetsDirectional.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsetsDirectional.all(8),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                if (actionLabel != null && onAction != null)
                  TextButton(onPressed: onAction, child: Text(actionLabel!)),
              ],
            ),
            const Divider(height: 20),
            child,
          ],
        ),
      ),
    );
  }
}

/// Honest per-section failure/setup state (Urdu first), shown instead
/// of silently hiding a section that could not load.
class PortalSectionError extends StatelessWidget {
  final String message;
  const PortalSectionError({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsetsDirectional.all(12),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.amber.shade200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded,
              size: 18, color: Colors.amber.shade900),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontSize: 12, color: Colors.amber.shade900),
            ),
          ),
        ],
      ),
    );
  }
}

class PortalEmptyText extends StatelessWidget {
  final String text;
  const PortalEmptyText({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(vertical: 8),
      child: Text(
        text,
        style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Metric cards: attendance % / fee dues / latest published result / Hifz
// ---------------------------------------------------------------------------

class PortalMetricCards extends StatelessWidget {
  final PortalHomeData data;
  final VoidCallback? onAttendanceTap;
  final VoidCallback? onFeesTap;
  final VoidCallback? onResultTap;
  final VoidCallback? onHifzTap;

  const PortalMetricCards({
    super.key,
    required this.data,
    this.onAttendanceTap,
    this.onFeesTap,
    this.onResultTap,
    this.onHifzTap,
  });

  @override
  Widget build(BuildContext context) {
    final attendance = data.attendanceSummary;
    final dues = data.feeDues(DateTime.now());
    final latest = data.latestResult;
    final legacyPct = legacyOverallPercentage(data.legacyResults);
    final hifz = data.hifz;

    final attendancePct = attendance.percentage;
    final resultValue = latest != null
        ? '${latest.percentage.toStringAsFixed(1)}%'
        : legacyPct != null
            ? '${legacyPct.toStringAsFixed(1)}%'
            : '—';
    final resultSubtitle = latest != null
        ? '${latest.exam.name} • ${context.tr('grade')} '
            '${latest.grade(data.gradingScale)}'
        : legacyPct != null
            ? context.tr('legacy_result')
            : context.tr('no_published_result');

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 650;
        return GridView.count(
          crossAxisCount: isWide ? 4 : 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: isWide ? 1.5 : 1.25,
          children: [
            _MetricCard(
              title: context.tr('attendance'),
              value: attendancePct == null
                  ? '—'
                  : '${attendancePct.toStringAsFixed(1)}%',
              subtitle: attendance.total == 0
                  ? context.tr('no_records')
                  : '${attendance.present + attendance.late}/'
                      '${attendance.countable} • '
                      '${context.tr('last_90_days')}',
              icon: Icons.fact_check_rounded,
              color: AppColors.primaryLight,
              onTap: onAttendanceTap,
            ),
            _MetricCard(
              title: context.tr('fee_dues'),
              value: dues.hasDues ? formatPkrCompact(dues.totalDue) : '—',
              subtitle: !dues.hasDues
                  ? context.tr('no_dues')
                  : dues.overdueCount > 0
                      ? '${dues.overdueCount} ${context.tr('overdue')} • '
                          '${dues.openMonths.join(', ')}'
                      : '${context.tr('due')} '
                          '${dues.nextDueDate == null ? '' : displayDate(dues.nextDueDate!)}',
              icon: Icons.receipt_long_rounded,
              color: dues.overdueCount > 0 ? Colors.red : AppColors.accent,
              onTap: onFeesTap,
            ),
            _MetricCard(
              title: context.tr('latest_result'),
              value: resultValue,
              subtitle: resultSubtitle,
              icon: Icons.workspace_premium_rounded,
              color: Colors.purple,
              onTap: onResultTap,
            ),
            _MetricCard(
              title: context.tr('hifz_progress'),
              value: hifz != null
                  ? '${context.tr('para')} ${hifz.currentPara}'
                  : '—',
              subtitle: hifz != null
                  ? '${hifz.totalParasCompleted} / 30 ${context.tr('completed')}'
                  : context.tr('no_records'),
              icon: Icons.menu_book_rounded,
              color: Colors.teal,
              onTap: onHifzTap,
            ),
          ],
        );
      },
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  const _MetricCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(icon, color: color, size: 22),
                  Container(
                    width: 8,
                    height: 8,
                    decoration:
                        BoxDecoration(color: color, shape: BoxShape.circle),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.grey.shade600,
                          fontSize: 10,
                        ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Diary / homework
// ---------------------------------------------------------------------------

class PortalDiaryCard extends StatelessWidget {
  final PortalHomeData data;
  final VoidCallback onViewAll;

  const PortalDiaryCard({
    super.key,
    required this.data,
    required this.onViewAll,
  });

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final error = data.sectionErrors['diary'];
    return PortalSectionCard(
      title: context.tr('diary_homework'),
      icon: Icons.book_rounded,
      color: Colors.indigo,
      actionLabel: context.tr('view_all'),
      onAction: onViewAll,
      child: error != null
          ? PortalSectionError(message: error)
          : data.diaries.isEmpty
              ? PortalEmptyText(text: context.tr('no_homework'))
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final d in data.diaries.take(3))
                      Padding(
                        padding: const EdgeInsetsDirectional.only(bottom: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    d.subject,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14),
                                  ),
                                ),
                                if (isDiaryForDate(d, today))
                                  Chip(
                                    label: Text(context.tr('today'),
                                        style: const TextStyle(fontSize: 10)),
                                    visualDensity: VisualDensity.compact,
                                  )
                                else
                                  Text(
                                    displayDate(d.date),
                                    style: TextStyle(
                                        color: Colors.grey.shade600,
                                        fontSize: 11),
                                  ),
                              ],
                            ),
                            if (d.classwork.trim().isNotEmpty)
                              Text(
                                '${context.tr('classwork')}: ${d.classwork}',
                                style: const TextStyle(fontSize: 12),
                              ),
                            if (d.homework.trim().isNotEmpty)
                              Container(
                                width: double.infinity,
                                margin:
                                    const EdgeInsetsDirectional.only(top: 4),
                                padding: const EdgeInsetsDirectional.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.amber.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${context.tr('homework')}: ${d.homework}',
                                  style: const TextStyle(
                                      fontSize: 12, color: Colors.black87),
                                ),
                              ),
                            Text(
                              '${context.tr('teacher')}: ${d.teacherName}',
                              style: TextStyle(
                                  color: Colors.grey.shade600, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
    );
  }
}

// ---------------------------------------------------------------------------
// Today's timetable
// ---------------------------------------------------------------------------

class PortalTimetableCard extends StatelessWidget {
  final PortalHomeData data;
  final VoidCallback onViewAll;

  const PortalTimetableCard({
    super.key,
    required this.data,
    required this.onViewAll,
  });

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final entries = timetableForDate(data.timetable, today);
    final error = data.sectionErrors['timetable'];
    final isUrdu = LanguageScope.of(context) == AppLanguage.ur;
    return PortalSectionCard(
      title:
          '${context.tr('todays_timetable')} • ${isUrdu ? weekdayNameUrdu(today) : weekdayName(today)}',
      icon: Icons.schedule_rounded,
      color: Colors.blue,
      actionLabel: context.tr('view_all'),
      onAction: onViewAll,
      child: error != null
          ? PortalSectionError(message: error)
          : entries.isEmpty
              ? PortalEmptyText(text: context.tr('no_classes_today'))
              : Column(
                  children: [
                    for (final item in entries)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(bottom: 8),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsetsDirectional.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${item.startTime} - ${item.endTime}',
                                style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.blue),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(item.subject,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13)),
                                  Text(
                                    [
                                      if (item.teacherName.trim().isNotEmpty)
                                        item.teacherName,
                                      if (item.roomNumber.trim().isNotEmpty)
                                        item.roomNumber,
                                    ].join(' • '),
                                    style: TextStyle(
                                        color: Colors.grey.shade600,
                                        fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
    );
  }
}

// ---------------------------------------------------------------------------
// Notices + upcoming events/holidays
// ---------------------------------------------------------------------------

class PortalNoticesCard extends StatelessWidget {
  final List<NoticeModel> notices;
  final String? error;
  final VoidCallback onViewAll;

  const PortalNoticesCard({
    super.key,
    required this.notices,
    this.error,
    required this.onViewAll,
  });

  @override
  Widget build(BuildContext context) {
    return PortalSectionCard(
      title: context.tr('notices'),
      icon: Icons.campaign_rounded,
      color: Colors.orange,
      actionLabel: context.tr('view_all'),
      onAction: onViewAll,
      child: error != null
          ? PortalSectionError(message: error!)
          : notices.isEmpty
              ? PortalEmptyText(text: context.tr('no_notices'))
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final n in notices.take(3))
                      Padding(
                        padding: const EdgeInsetsDirectional.only(bottom: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    n.title,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13),
                                  ),
                                ),
                                Text(
                                  displayDate(n.createdAt),
                                  style: TextStyle(
                                      color: Colors.grey.shade600,
                                      fontSize: 11),
                                ),
                              ],
                            ),
                            Text(
                              n.content,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
    );
  }
}

class PortalUpcomingEventsCard extends StatelessWidget {
  final List<CalendarEventModel> events;
  final String? error;
  final VoidCallback onViewAll;

  const PortalUpcomingEventsCard({
    super.key,
    required this.events,
    this.error,
    required this.onViewAll,
  });

  @override
  Widget build(BuildContext context) {
    return PortalSectionCard(
      title: context.tr('upcoming_events'),
      icon: Icons.event_rounded,
      color: Colors.teal,
      actionLabel: context.tr('calendar'),
      onAction: onViewAll,
      child: error != null
          ? PortalSectionError(message: error!)
          : events.isEmpty
              ? PortalEmptyText(text: context.tr('no_upcoming_events'))
              : Column(
                  children: [
                    for (final e in events)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(bottom: 8),
                        child: Row(
                          children: [
                            Icon(
                              e.isHoliday
                                  ? Icons.celebration_rounded
                                  : Icons.event_note_rounded,
                              size: 18,
                              color: e.isHoliday ? Colors.orange : Colors.teal,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(e.title,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13)),
                                  Text(
                                    e.startDate == e.endDate
                                        ? displayDate(e.startDate)
                                        : '${displayDate(e.startDate)} - '
                                            '${displayDate(e.endDate)}',
                                    style: TextStyle(
                                        color: Colors.grey.shade600,
                                        fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                            if (e.isHoliday)
                              Chip(
                                label: Text(context.tr('holiday'),
                                    style: const TextStyle(fontSize: 10)),
                                visualDensity: VisualDensity.compact,
                                backgroundColor: Colors.orange.shade50,
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
    );
  }
}

// ---------------------------------------------------------------------------
// Leave apply + status
// ---------------------------------------------------------------------------

class PortalLeaveCard extends StatelessWidget {
  final List<LeaveApplicationModel> applications;
  final String? error;

  /// Opens the existing leave screen (apply form lives there and is
  /// already fenced to self / linked children).
  final VoidCallback onApply;

  const PortalLeaveCard({
    super.key,
    required this.applications,
    this.error,
    required this.onApply,
  });

  @override
  Widget build(BuildContext context) {
    final isUrdu = LanguageScope.of(context) == AppLanguage.ur;
    return PortalSectionCard(
      title: context.tr('leave_status'),
      icon: Icons.event_busy_rounded,
      color: Colors.deepPurple,
      actionLabel: context.tr('apply_leave'),
      onAction: onApply,
      child: error != null
          ? PortalSectionError(message: error!)
          : applications.isEmpty
              ? PortalEmptyText(text: context.tr('no_leave_applications'))
              : Column(
                  children: [
                    for (final a in applications.take(5))
                      Padding(
                        padding: const EdgeInsetsDirectional.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${displayDate(a.startDate)} - '
                                    '${displayDate(a.endDate)}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13),
                                  ),
                                  if (a.reason.trim().isNotEmpty)
                                    Text(
                                      a.reason,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          color: Colors.grey.shade700,
                                          fontSize: 12),
                                    ),
                                  if ((a.approverNote ?? '').trim().isNotEmpty)
                                    Text(
                                      '${context.tr('remarks')}: '
                                      '${a.approverNote}',
                                      style: TextStyle(
                                          color: Colors.grey.shade600,
                                          fontSize: 11,
                                          fontStyle: FontStyle.italic),
                                    ),
                                ],
                              ),
                            ),
                            _LeaveStatusChip(status: a.status, isUrdu: isUrdu),
                          ],
                        ),
                      ),
                  ],
                ),
    );
  }
}

class _LeaveStatusChip extends StatelessWidget {
  final String status;
  final bool isUrdu;
  const _LeaveStatusChip({required this.status, required this.isUrdu});

  @override
  Widget build(BuildContext context) {
    final label = leaveStatusLabel(status);
    final color = switch (status.toLowerCase().trim()) {
      'approved' => Colors.green,
      'rejected' => Colors.red,
      _ => Colors.orange,
    };
    return Chip(
      label: Text(isUrdu ? label.ur : label.en,
          style: TextStyle(fontSize: 10, color: color.shade900)),
      visualDensity: VisualDensity.compact,
      backgroundColor: color.withOpacity(0.12),
      side: BorderSide(color: color.withOpacity(0.4)),
    );
  }
}

// ---------------------------------------------------------------------------
// Fee payment history + receipt PDF, report card PDF
// ---------------------------------------------------------------------------

class PortalFeeHistoryCard extends StatelessWidget {
  final PortalHomeData data;
  const PortalFeeHistoryCard({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final vouchers = sortVouchersForHistory(data.vouchers);
    final error = data.sectionErrors['fees'];
    final paymentsError = data.sectionErrors['payments'];
    return PortalSectionCard(
      title: context.tr('fee_payment_history'),
      icon: Icons.receipt_long_rounded,
      color: AppColors.accent,
      child: error != null
          ? PortalSectionError(message: error)
          : vouchers.isEmpty
              ? PortalEmptyText(text: context.tr('no_fee_vouchers'))
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final v in vouchers.take(6))
                      Padding(
                        padding: const EdgeInsetsDirectional.only(bottom: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    v.month,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13),
                                  ),
                                  Text(
                                    '${context.tr('paid')}: '
                                    '${formatPkr(v.paidAmount)} • '
                                    '${context.tr('dues')}: '
                                    '${formatPkr(v.remainingAmount)} • '
                                    '${context.tr('due')} '
                                    '${displayDate(v.dueDate)}',
                                    style: TextStyle(
                                        color: Colors.grey.shade700,
                                        fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                            _FeeStatusChip(status: v.status),
                            PrintShareMenu(
                              tooltip: '${context.tr('receipt')} PDF / رسید',
                              onPrint: () => printFeeReceipt(context, v),
                              onShare: () => shareFeeReceipt(context, v),
                            ),
                          ],
                        ),
                      ),
                    if (data.payments.isNotEmpty) ...[
                      const Divider(height: 20),
                      Text(
                        context.tr('payment_history'),
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      const SizedBox(height: 6),
                      for (final p in data.payments.take(6))
                        Padding(
                          padding: const EdgeInsetsDirectional.only(bottom: 6),
                          child: Row(
                            children: [
                              Icon(
                                p.isReversed
                                    ? Icons.undo_rounded
                                    : Icons.check_circle_rounded,
                                size: 16,
                                color: p.isReversed ? Colors.red : Colors.green,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${formatPkr(p.amount)} • ${p.month} • '
                                  '${p.method.label}'
                                  '${p.paidAt == null ? '' : ' • ${displayDate(p.paidAt!)}'}'
                                  '${p.isReversed ? ' • ${context.tr('reversed')}' : ''}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    decoration: p.isReversed
                                        ? TextDecoration.lineThrough
                                        : null,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ] else if (paymentsError != null) ...[
                      const SizedBox(height: 8),
                      PortalSectionError(message: paymentsError),
                    ],
                  ],
                ),
    );
  }
}

class _FeeStatusChip extends StatelessWidget {
  final FeeStatus status;
  const _FeeStatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      FeeStatus.paid => (context.tr('paid'), Colors.green),
      FeeStatus.partial => (context.tr('partial'), Colors.orange),
      FeeStatus.pending => (context.tr('unpaid'), Colors.grey),
      FeeStatus.overdue => (context.tr('overdue'), Colors.red),
    };
    return Chip(
      label: Text(label, style: TextStyle(fontSize: 10, color: color.shade900)),
      visualDensity: VisualDensity.compact,
      backgroundColor: color.withOpacity(0.12),
      side: BorderSide(color: color.withOpacity(0.4)),
    );
  }
}

/// Report-card PDF actions. Uses the latest PUBLISHED exam when one
/// exists, otherwise the legacy result rows; disabled with an honest
/// note when neither exists yet.
class PortalReportCardCard extends StatelessWidget {
  final PortalHomeData data;
  const PortalReportCardCard({super.key, required this.data});

  List<ExamResultModel> _rows() {
    final latest = data.latestResult;
    if (latest != null) {
      final rows = reportCardRowsForPublishedExam(
        exam: latest.exam,
        subjects: data.publishedSubjects,
        marks: data.publishedMarks,
        studentId: data.student.id,
        studentName: data.student.fullName,
        rollNumber: data.student.rollNumber,
        department: data.student.gradeOrDepartment,
        scale: data.gradingScale,
      );
      if (rows.isNotEmpty) return rows;
    }
    return data.legacyResults;
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows();
    final latest = data.latestResult;
    final student = ReportCardStudent(
      name: data.student.fullName,
      rollNumber: data.student.rollNumber,
      department: data.student.gradeOrDepartment,
    );
    final examInfo = latest == null
        ? null
        : ReportCardExamInfo(
            examName: latest.exam.name,
            term: latest.exam.term,
            academicYear: latest.exam.academicYear,
            gradingScale: data.gradingScale,
          );
    return PortalSectionCard(
      title: context.tr('report_card'),
      icon: Icons.badge_rounded,
      color: Colors.purple,
      child: rows.isEmpty
          ? PortalEmptyText(text: context.tr('no_published_result'))
          : Row(
              children: [
                Expanded(
                  child: Text(
                    latest != null
                        ? '${latest.exam.displayTitle} • '
                            '${latest.percentage.toStringAsFixed(1)}% • '
                            '${context.tr('grade')} '
                            '${latest.grade(data.gradingScale)}'
                        : context.tr('legacy_result'),
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => printReportCard(context, student, rows,
                      examInfo: examInfo),
                  icon: const Icon(Icons.print_rounded, size: 18),
                  label: Text(context.tr('print')),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: () => shareReportCard(context, student, rows,
                      examInfo: examInfo),
                  icon: const Icon(Icons.share_rounded, size: 18),
                  label: Text(context.tr('share')),
                ),
              ],
            ),
    );
  }
}
