import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/i18n/i18n.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/core/utils/money_format.dart';
import 'package:faiz_ul_kitab/core/utils/phone_utils.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/parent_portal/domain/portal_home_logic.dart';
import 'package:faiz_ul_kitab/features/parent_portal/presentation/widgets/portal_home_sections.dart';
import 'package:faiz_ul_kitab/features/reminders/data/reminders_datasource.dart';
import 'package:faiz_ul_kitab/features/reminders/domain/reminder_logic.dart';

/// Phase 8E Reminder Center (admin/principal, route /reminders):
/// today's absentees, fee defaulters due/overdue, pending leave,
/// library books overdue, and upcoming events — each item with a
/// WhatsApp click-to-chat action (guardian phone, existing wa.me
/// pattern) and a "queue push" action inserting into the Phase 8
/// notifications table.
///
/// Pre-SQL graceful degradation: before supabase/phase8_daily.sql
/// runs, the library section and queue-push show the Urdu setup
/// message naming that file; the other sections keep working.
class ReminderCenterPage extends StatefulWidget {
  final RemindersDataSource? dataSource;

  const ReminderCenterPage({super.key, this.dataSource});

  @override
  State<ReminderCenterPage> createState() => _ReminderCenterPageState();
}

class _ReminderCenterPageState extends State<ReminderCenterPage> {
  late final RemindersDataSource _dataSource =
      widget.dataSource ?? RemindersDataSourceImpl();

  bool _isLoading = true;
  String? _errorMessage;
  ReminderCenterData _data = const ReminderCenterData();
  final Set<String> _queuedIds = {};
  final Set<String> _queueingIds = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  bool get _isAdminOrPrincipal {
    final state = context.read<AuthBloc>().state;
    return state is AuthenticatedState &&
        (state.user.role == UserRole.admin ||
            state.user.role == UserRole.principal);
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final data = await _dataSource.loadReminderCenter();
      if (!mounted) return;
      setState(() {
        _data = data;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage =
            friendlyErrorMessage(e, action: 'load the reminder center');
        _isLoading = false;
      });
    }
  }

  Future<void> _sendWhatsApp(ReminderItem item) async {
    final messenger = ScaffoldMessenger.of(context);
    final uri = buildWhatsAppUri(
      phone: item.guardianPhone,
      message: item.whatsappMessage,
    );
    if (uri == null) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('${context.tr('guardian_phone_missing')} '
              'Guardian mobile number is missing or invalid.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    try {
      final launched =
          await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched && mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('${context.tr('whatsapp_open_failed')} '
                'WhatsApp could not be opened.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
                friendlyErrorMessage(e, action: 'open the WhatsApp reminder')),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _queuePush(ReminderItem item) async {
    if (_queuedIds.contains(item.id) || _queueingIds.contains(item.id)) {
      return;
    }
    setState(() => _queueingIds.add(item.id));
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _dataSource.queuePush(item);
      if (!mounted) return;
      setState(() {
        _queueingIds.remove(item.id);
        _queuedIds.add(item.id);
      });
      messenger.showSnackBar(
        SnackBar(
          content: Text(
              '${context.tr('push_queued')} / Push queued for ${item.title}.'),
          backgroundColor: AppColors.primary,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _queueingIds.remove(item.id));
      // Phase8SetupException carries the Urdu "push not configured /
      // run phase8_daily.sql" wording through friendlyErrorMessage.
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            e is Phase8SetupException
                ? '${e.urduMessage}\n${e.englishMessage}'
                : friendlyErrorMessage(e, action: 'queue the push'),
          ),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 6),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('reminder_center')),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: context.tr('refresh'),
            onPressed: _load,
          ),
        ],
      ),
      body: !_isAdminOrPrincipal
          ? _buildDenied(context)
          : _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _errorMessage != null
                  ? _buildError(context)
                  : _buildCenter(context),
    );
  }

  Widget _buildCenter(BuildContext context) {
    final sections = <({
      String key,
      String title,
      IconData icon,
      Color color,
      List<ReminderItem> items,
    })>[
      (
        key: 'absentees',
        title: context.tr('todays_absentees'),
        icon: Icons.person_off_rounded,
        color: Colors.red,
        items: _data.absentees,
      ),
      (
        key: 'fees',
        title: context.tr('fee_defaulters'),
        icon: Icons.receipt_long_rounded,
        color: AppColors.accent,
        items: _data.feeDefaulters,
      ),
      (
        key: 'leave',
        title: context.tr('pending_leave'),
        icon: Icons.event_busy_rounded,
        color: Colors.deepPurple,
        items: _data.pendingLeave,
      ),
      (
        key: 'library',
        title: context.tr('library_overdue_books'),
        icon: Icons.library_books_rounded,
        color: Colors.brown,
        items: _data.libraryOverdue,
      ),
      (
        key: 'events',
        title: context.tr('upcoming_events'),
        icon: Icons.event_rounded,
        color: Colors.teal,
        items: _data.upcomingEvents,
      ),
    ];

    return RefreshIndicator(
      onRefresh: _load,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsetsDirectional.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Summary strip.
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _SummaryChip(
                  icon: Icons.notifications_active_rounded,
                  label: '${_data.totalCount} ${context.tr('reminders')}',
                  color: AppColors.primary,
                ),
                _SummaryChip(
                  icon: Icons.person_off_rounded,
                  label: '${_data.absentees.length} '
                      '${context.tr('absent')}',
                  color: Colors.red,
                ),
                _SummaryChip(
                  icon: Icons.receipt_long_rounded,
                  label: formatPkr(_data.totalFeeDue),
                  color: Colors.orange.shade800,
                ),
                _SummaryChip(
                  icon: Icons.event_busy_rounded,
                  label: '${_data.pendingLeave.length} '
                      '${context.tr('leave')}',
                  color: Colors.deepPurple,
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_data.totalCount == 0 && _data.sectionErrors.isEmpty)
              Card(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsetsDirectional.all(24),
                  child: Row(
                    children: [
                      const Icon(Icons.check_circle_rounded,
                          color: Colors.green, size: 28),
                      const SizedBox(width: 12),
                      Expanded(child: Text(context.tr('no_reminders'))),
                    ],
                  ),
                ),
              ),
            for (final section in sections) ...[
              const SizedBox(height: 16),
              PortalSectionCard(
                title: '${section.title} (${section.items.length})',
                icon: section.icon,
                color: section.color,
                child: _data.sectionErrors[section.key] != null
                    ? PortalSectionError(
                        message: _data.sectionErrors[section.key]!)
                    : section.items.isEmpty
                        ? PortalEmptyText(text: context.tr('no_data'))
                        : Column(
                            children: [
                              for (final item in section.items)
                                _ReminderTile(
                                  item: item,
                                  isQueued: _queuedIds.contains(item.id),
                                  isQueueing: _queueingIds.contains(item.id),
                                  onWhatsApp: () => _sendWhatsApp(item),
                                  onQueuePush: () => _queuePush(item),
                                ),
                            ],
                          ),
              ),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildDenied(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsetsDirectional.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.lock_rounded, size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              'Admin / Principal Only\nصرف منتظم / پرنسپل کے لیے',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'The Reminder Center is available to the administrator '
              'and principal only.\n'
              'یاددہانی مرکز صرف منتظم اور پرنسپل کے لیے ہے۔',
              style: TextStyle(color: Colors.grey.shade600),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsetsDirectional.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline_rounded,
                size: 64, color: Colors.redAccent),
            const SizedBox(height: 16),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade700),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(context.tr('retry')),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _SummaryChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: Icon(icon, size: 16, color: color),
      label: Text(label,
          style: TextStyle(fontWeight: FontWeight.bold, color: color)),
      backgroundColor: color.withOpacity(0.10),
      side: BorderSide(color: color.withOpacity(0.35)),
    );
  }
}

class _ReminderTile extends StatelessWidget {
  final ReminderItem item;
  final bool isQueued;
  final bool isQueueing;
  final VoidCallback onWhatsApp;
  final VoidCallback onQueuePush;

  const _ReminderTile({
    required this.item,
    required this.isQueued,
    required this.isQueueing,
    required this.onWhatsApp,
    required this.onQueuePush,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 14),
                ),
                Text(
                  item.subtitle,
                  style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
                ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(
              Icons.chat_rounded,
              color: item.hasPhone ? const Color(0xFF25D366) : Colors.grey,
            ),
            tooltip: context.tr('whatsapp_reminder'),
            onPressed: onWhatsApp,
          ),
          isQueueing
              ? const Padding(
                  padding: EdgeInsetsDirectional.all(12),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : IconButton(
                  icon: Icon(
                    isQueued
                        ? Icons.check_circle_rounded
                        : Icons.notifications_rounded,
                    color: isQueued ? Colors.green : AppColors.primary,
                  ),
                  tooltip: isQueued
                      ? context.tr('push_queued')
                      : context.tr('queue_push'),
                  onPressed: isQueued ? null : onQueuePush,
                ),
        ],
      ),
    );
  }
}
