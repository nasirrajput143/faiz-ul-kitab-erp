import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/core/audit/audit_logger.dart';
import 'package:faiz_ul_kitab/core/audit/audit_setup.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/features/audit_log/data/audit_log_datasource.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';

/// Phase 7c audit log viewer (route: /settings/audit — wired by the
/// coordinator). Admin/principal only: other roles see a no-access
/// message, and RLS returns nothing to them anyway.
///
/// Search text + action filter + date range (last 7 / 30 days / all),
/// newest first, server pagination with a load-more button. Before
/// the Phase 7 SQL runs, shows the Urdu setup message.
class AuditLogPage extends StatefulWidget {
  final AuditLogDataSource? dataSource;

  const AuditLogPage({super.key, this.dataSource});

  @override
  State<AuditLogPage> createState() => _AuditLogPageState();
}

enum _DateRange { last7Days, last30Days, all }

class _AuditLogPageState extends State<AuditLogPage> {
  late final AuditLogDataSource _dataSource =
      widget.dataSource ?? AuditLogDataSource();
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;

  String? _selectedAction; // null = all actions
  _DateRange _dateRange = _DateRange.last30Days;

  final List<AuditLogEntry> _entries = [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = false;
  bool _setupMissing = false;
  String? _errorMessage;

  bool get _canView {
    final state = context.read<AuthBloc>().state;
    if (state is! AuthenticatedState) return false;
    final role = state.user.role.name;
    return role == 'admin' || role == 'principal';
  }

  @override
  void initState() {
    super.initState();
    _loadFirstPage();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  DateTime? get _since => switch (_dateRange) {
        _DateRange.last7Days =>
          DateTime.now().subtract(const Duration(days: 7)),
        _DateRange.last30Days =>
          DateTime.now().subtract(const Duration(days: 30)),
        _DateRange.all => null,
      };

  Future<void> _loadFirstPage() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _setupMissing = false;
    });
    try {
      final page = await _dataSource.fetchPage(
        action: _selectedAction,
        search: _searchController.text,
        since: _since,
        offset: 0,
      );
      if (!mounted) return;
      setState(() {
        _entries
          ..clear()
          ..addAll(page);
        _hasMore = page.length >= AuditLogDataSource.pageSize;
        _isLoading = false;
      });
    } on Phase7AuditSetupException {
      if (!mounted) return;
      setState(() {
        _setupMissing = true;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = friendlyErrorMessage(e, action: 'load the audit log');
        _isLoading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore || !_hasMore) return;
    setState(() => _isLoadingMore = true);
    try {
      final page = await _dataSource.fetchPage(
        action: _selectedAction,
        search: _searchController.text,
        since: _since,
        offset: _entries.length,
      );
      if (!mounted) return;
      setState(() {
        _entries.addAll(page);
        _hasMore = page.length >= AuditLogDataSource.pageSize;
        _isLoadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingMore = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(e, action: 'load more audit entries'),
          ),
        ),
      );
    }
  }

  void _onSearchChanged(String _) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) _loadFirstPage();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('آڈٹ لاگ / Audit Log'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'تازہ کریں / Refresh',
            onPressed: _canView ? _loadFirstPage : null,
          ),
        ],
      ),
      body: !_canView
          ? const _MessageView(
              icon: Icons.lock_outline,
              urdu: 'یہ صفحہ صرف منتظم اور پرنسپل کے لیے ہے۔',
              english: 'This page is for admin and principal only.',
            )
          : Column(
              children: [
                _buildFilters(context),
                Expanded(child: _buildBody(context)),
              ],
            ),
    );
  }

  Widget _buildFilters(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _searchController,
            onChanged: _onSearchChanged,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              labelText: 'تلاش / Search',
              hintText: 'نام، ای میل یا تفصیل لکھیں',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String?>(
            initialValue: _selectedAction,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'عمل / Action',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('تمام اعمال / All actions'),
              ),
              for (final action in AuditActions.all)
                DropdownMenuItem<String?>(
                  value: action,
                  child: Text(
                    '${AuditActions.labelUrdu(action)} / '
                    '${AuditActions.labelEnglish(action)}',
                  ),
                ),
            ],
            onChanged: (value) {
              setState(() => _selectedAction = value);
              _loadFirstPage();
            },
          ),
          const SizedBox(height: 10),
          SegmentedButton<_DateRange>(
            segments: const [
              ButtonSegment(
                value: _DateRange.last7Days,
                label: Text('7 دن'),
              ),
              ButtonSegment(
                value: _DateRange.last30Days,
                label: Text('30 دن'),
              ),
              ButtonSegment(
                value: _DateRange.all,
                label: Text('تمام / All'),
              ),
            ],
            selected: {_dateRange},
            onSelectionChanged: (selection) {
              setState(() => _dateRange = selection.first);
              _loadFirstPage();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_setupMissing) {
      return const _MessageView(
        icon: Icons.settings_outlined,
        urdu: phase7AuditSetupUrdu,
        english: phase7AuditSetupEnglish,
      );
    }
    if (_errorMessage != null) {
      return _MessageView(
        icon: Icons.error_outline,
        urdu: _errorMessage!,
        english: '',
        actionLabel: 'دوبارہ کوشش / Retry',
        onAction: _loadFirstPage,
      );
    }
    if (_entries.isEmpty) {
      return const _MessageView(
        icon: Icons.fact_check_outlined,
        urdu: 'اس تلاش کے مطابق کوئی ریکارڈ نہیں ملا۔',
        english: 'No audit entries match this filter yet.',
      );
    }
    return RefreshIndicator(
      onRefresh: _loadFirstPage,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: _entries.length + (_hasMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= _entries.length) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: OutlinedButton(
                onPressed: _isLoadingMore ? null : _loadMore,
                child: _isLoadingMore
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('مزید دکھائیں / Load more'),
              ),
            );
          }
          return _AuditEntryTile(entry: _entries[index]);
        },
      ),
    );
  }
}

class _AuditEntryTile extends StatelessWidget {
  final AuditLogEntry entry;

  const _AuditEntryTile({required this.entry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final actor = [
      if (entry.actorEmail != null && entry.actorEmail!.isNotEmpty)
        entry.actorEmail!,
      if (entry.actorRole != null && entry.actorRole!.isNotEmpty)
        '(${entry.actorRole})',
    ].join(' ');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: const Icon(Icons.history),
        title: Text(
          '${AuditActions.labelUrdu(entry.action)} / '
          '${AuditActions.labelEnglish(entry.action)}',
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (entry.summary != null && entry.summary!.isNotEmpty)
              Text(entry.summary!),
            if (actor.isNotEmpty) Text(actor),
            Text(
              '${entry.entity}'
              '${entry.entityId == null ? '' : ' • ${entry.entityId}'}',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
        trailing: entry.createdAt == null
            ? null
            : Text(
                _formatDateTime(entry.createdAt!.toLocal()),
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.end,
              ),
        isThreeLine: true,
      ),
    );
  }

  static String _formatDateTime(DateTime date) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${date.year}-${two(date.month)}-${two(date.day)}\n'
        '${two(date.hour)}:${two(date.minute)}';
  }
}

class _MessageView extends StatelessWidget {
  final IconData icon;
  final String urdu;
  final String english;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _MessageView({
    required this.icon,
    required this.urdu,
    required this.english,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48),
            const SizedBox(height: 16),
            Text(urdu, textAlign: TextAlign.center),
            if (english.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                english,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}
