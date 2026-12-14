import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/data/datasources/calendar_leave_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/data/models/calendar_event_model.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/domain/calendar_leave_logic.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/presentation/calendar_leave_ui.dart';

/// Dashboard card: next 5 calendar events for the signed-in role's
/// audience. Tap (card or row) calls [onTap] when given, otherwise
/// pushes '/calendar' via go_router.
///
/// Graceful before supabase/phase7_operations.sql runs (and on any
/// load error): renders nothing, so the dashboard never breaks.
class UpcomingEventsWidget extends StatefulWidget {
  final CalendarLeaveRemoteDataSource? dataSource;
  final VoidCallback? onTap;

  const UpcomingEventsWidget({super.key, this.dataSource, this.onTap});

  @override
  State<UpcomingEventsWidget> createState() => _UpcomingEventsWidgetState();
}

class _UpcomingEventsWidgetState extends State<UpcomingEventsWidget> {
  late final CalendarLeaveRemoteDataSource _dataSource =
      widget.dataSource ?? CalendarLeaveRemoteDataSourceImpl();

  bool _isLoading = true;
  bool _failed = false;
  List<CalendarEventModel> _upcoming = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final role = currentRoleAndUserId(context).role;
      final now = DateTime.now();
      final events = await _dataSource.getEvents(
        from: now,
        to: DateTime(now.year, now.month + 6, 0),
      );
      if (!mounted) return;
      setState(() {
        _upcoming = upcomingEvents(
          visibleEventsForRole(events, role),
          from: now,
          limit: 5,
        );
        _isLoading = false;
      });
    } catch (_) {
      // Phase 7 SQL not run yet, or offline: hide the card entirely.
      if (!mounted) return;
      setState(() {
        _failed = true;
        _isLoading = false;
      });
    }
  }

  void _handleTap() {
    if (widget.onTap != null) {
      widget.onTap!();
      return;
    }
    try {
      context.push('/calendar');
    } catch (_) {
      // No go_router above this widget (e.g. preview/test).
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 1.5,
      child: InkWell(
        onTap: _handleTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.calendar_month_rounded,
                      color: AppColors.primary),
                  const SizedBox(width: 8),
                  Text(
                    'Upcoming Events / آنے والے پروگرام',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const Spacer(),
                  const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                ],
              ),
              const SizedBox(height: 12),
              if (_isLoading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (_upcoming.isEmpty)
                const Text(
                  'No upcoming events. / کوئی آنے والا پروگرام نہیں۔',
                  style: TextStyle(color: Colors.grey),
                )
              else
                for (final event in _upcoming) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        margin: const EdgeInsets.only(top: 5),
                        decoration: BoxDecoration(
                          color: eventTypeColor(event.eventType),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              event.title,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              '${eventTypeLabel(event.eventType)} • '
                              '${isSameDay(event.startDate, event.endDate) ? displayDate(event.startDate) : '${displayDate(event.startDate)} – ${displayDate(event.endDate)}'}',
                              style: TextStyle(
                                  color: Colors.grey.shade600, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (event != _upcoming.last) const SizedBox(height: 10),
                ],
            ],
          ),
        ),
      ),
    );
  }
}
