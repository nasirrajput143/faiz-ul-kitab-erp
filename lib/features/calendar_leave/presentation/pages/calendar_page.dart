import 'package:flutter/material.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/confirm_delete_dialog.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/data/datasources/calendar_leave_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/data/models/calendar_event_model.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/domain/calendar_leave_logic.dart';
import 'package:faiz_ul_kitab/features/calendar_leave/presentation/calendar_leave_ui.dart';

/// Madrasa calendar: own month-grid implementation (no calendar
/// package), prev/next month, today highlight, event dots, tap a day
/// for its events. Admin/principal add/edit/delete events; everyone
/// else sees the events for their audience (client filter + RLS).
///
/// Route suggestion for the coordinator: '/calendar', all roles.
/// Before supabase/phase7_operations.sql runs, shows the Urdu+EN
/// setup message instead of crashing.
class CalendarPage extends StatefulWidget {
  final CalendarLeaveRemoteDataSource? dataSource;

  const CalendarPage({super.key, this.dataSource});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  late final CalendarLeaveRemoteDataSource _dataSource =
      widget.dataSource ?? CalendarLeaveRemoteDataSourceImpl();

  bool _isLoading = true;
  String? _errorMessage;
  List<CalendarEventModel> _events = [];
  String _role = '';
  String? _userId;

  late DateTime _visibleMonth; // first of month
  late DateTime _selectedDay;

  bool get _canManage => isAdminOrPrincipal(_role);

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _visibleMonth = DateTime(now.year, now.month);
    _selectedDay = dateOnly(now);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final auth = currentRoleAndUserId(context);
      _role = auth.role;
      _userId = auth.userId;
      // Load a generous window around the visible month so month
      // navigation and multi-day events render without refetching.
      final from = DateTime(_visibleMonth.year, _visibleMonth.month - 2, 1);
      final to = DateTime(_visibleMonth.year, _visibleMonth.month + 3, 0);
      final events = await _dataSource.getEvents(from: from, to: to);
      if (!mounted) return;
      setState(() {
        _events = visibleEventsForRole(events, _role);
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = friendlyErrorMessage(e, action: 'load calendar');
        _isLoading = false;
      });
    }
  }

  void _changeMonth(int delta) {
    setState(() {
      _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month + delta);
    });
    _load();
  }

  Future<void> _openEventDialog({CalendarEventModel? existing}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _EventFormDialog(
        dataSource: _dataSource,
        existing: existing,
        initialDay: _selectedDay,
        createdBy: _userId ?? _dataSource.currentUserId,
      ),
    );
    if (saved == true && mounted) await _load();
  }

  Future<void> _deleteEvent(CalendarEventModel event) async {
    final confirmed = await showConfirmDeleteDialog(
      context,
      title: 'Delete Event? / حذف کریں؟',
      message: '"${event.title}" will be permanently deleted.',
    );
    if (!confirmed || !mounted) return;
    try {
      await _dataSource.deleteEvent(event.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Event deleted. / حذف ہو گیا۔'),
          backgroundColor: Colors.green,
        ),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyErrorMessage(e, action: 'delete event')),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Calendar / تقویم'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh / تازہ کاری',
            onPressed: _load,
          ),
        ],
      ),
      floatingActionButton: _canManage && _errorMessage == null
          ? FloatingActionButton.extended(
              onPressed: () => _openEventDialog(),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Event / نیا پروگرام'),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            )
          : null,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? AppErrorWidget(message: _errorMessage!, onRetry: _load)
              : _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    final theme = Theme.of(context);
    final weeks = monthGrid(_visibleMonth.year, _visibleMonth.month);
    final selectedEvents = eventsOnDate(_events, _selectedDay);
    final today = dateOnly(DateTime.now());

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 1.5,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.chevron_left_rounded),
                        tooltip: 'Previous month / پچھلا مہینہ',
                        onPressed: () => _changeMonth(-1),
                      ),
                      Text(
                        monthTitle(_visibleMonth.year, _visibleMonth.month),
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_right_rounded),
                        tooltip: 'Next month / اگلا مہینہ',
                        onPressed: () => _changeMonth(1),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      for (final label in weekdayLabels())
                        Expanded(
                          child: Center(
                            child: Text(
                              label,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  for (final week in weeks)
                    Row(
                      children: [
                        for (final cell in week)
                          Expanded(
                            child: _DayCell(
                              cell: cell,
                              isToday: isSameDay(cell.date, today),
                              isSelected: isSameDay(cell.date, _selectedDay),
                              dayEvents: eventsOnDate(_events, cell.date),
                              onTap: () =>
                                  setState(() => _selectedDay = cell.date),
                            ),
                          ),
                      ],
                    ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 14,
                    children: [
                      for (final type in CalendarEventModel.eventTypes)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 9,
                              height: 9,
                              decoration: BoxDecoration(
                                color: eventTypeColor(type),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(eventTypeLabel(type),
                                style: const TextStyle(fontSize: 12)),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Events on ${displayDate(_selectedDay)} / اس دن کے پروگرام',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          if (selectedEvents.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(Icons.event_available_rounded,
                        size: 44, color: Colors.grey.shade400),
                    const SizedBox(height: 10),
                    const Text(
                      'No events on this day. / اس دن کوئی پروگرام نہیں۔',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            )
          else
            for (final event in selectedEvents) ...[
              _EventCard(
                event: event,
                canManage: _canManage,
                onEdit: () => _openEventDialog(existing: event),
                onDelete: () => _deleteEvent(event),
              ),
              const SizedBox(height: 10),
            ],
          const SizedBox(height: 72),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  final MonthGridCell cell;
  final bool isToday;
  final bool isSelected;
  final List<CalendarEventModel> dayEvents;
  final VoidCallback onTap;

  const _DayCell({
    required this.cell,
    required this.isToday,
    required this.isSelected,
    required this.dayEvents,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dotTypes = <String>{
      for (final e in dayEvents) e.eventType.toLowerCase(),
    }.take(3).toList();
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 52,
        margin: const EdgeInsets.all(1.5),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withOpacity(0.14)
              : Colors.transparent,
          border: Border.all(
            color: isSelected
                ? AppColors.primary
                : isToday
                    ? AppColors.accent
                    : Colors.transparent,
            width: isSelected || isToday ? 1.6 : 1,
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: isToday
                  ? const BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                    )
                  : null,
              child: Text(
                '${cell.date.day}',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: isToday || isSelected
                      ? FontWeight.bold
                      : FontWeight.normal,
                  color: isToday
                      ? Colors.white
                      : cell.inMonth
                          ? null
                          : Colors.grey.shade400,
                ),
              ),
            ),
            const SizedBox(height: 3),
            SizedBox(
              height: 8,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final type in dotTypes)
                    Container(
                      width: 7,
                      height: 7,
                      margin: const EdgeInsets.symmetric(horizontal: 1.5),
                      decoration: BoxDecoration(
                        color: eventTypeColor(type),
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  final CalendarEventModel event;
  final bool canManage;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _EventCard({
    required this.event,
    required this.canManage,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = eventTypeColor(event.eventType);
    final range = isSameDay(event.startDate, event.endDate)
        ? displayDate(event.startDate)
        : '${displayDate(event.startDate)} – ${displayDate(event.endDate)}';
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 1.5,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    eventTypeLabel(event.eventType),
                    style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.bold,
                        fontSize: 11),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    event.audience,
                    style: TextStyle(
                        color: Colors.grey.shade800,
                        fontWeight: FontWeight.w600,
                        fontSize: 11),
                  ),
                ),
                const Spacer(),
                if (canManage) ...[
                  IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    tooltip: 'Edit / ترمیم',
                    visualDensity: VisualDensity.compact,
                    onPressed: onEdit,
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded,
                        color: Colors.red),
                    tooltip: 'Delete / حذف',
                    visualDensity: VisualDensity.compact,
                    onPressed: onDelete,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Text(
              event.title,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            if (event.description != null &&
                event.description!.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(event.description!, style: theme.textTheme.bodyMedium),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.event_rounded,
                    size: 15, color: Colors.grey.shade600),
                const SizedBox(width: 6),
                Text(range,
                    style:
                        TextStyle(color: Colors.grey.shade700, fontSize: 12)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Add/edit event dialog (admin/principal only; RLS is the backstop).
class _EventFormDialog extends StatefulWidget {
  final CalendarLeaveRemoteDataSource dataSource;
  final CalendarEventModel? existing;
  final DateTime initialDay;
  final String? createdBy;

  const _EventFormDialog({
    required this.dataSource,
    required this.existing,
    required this.initialDay,
    required this.createdBy,
  });

  @override
  State<_EventFormDialog> createState() => _EventFormDialogState();
}

class _EventFormDialogState extends State<_EventFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late String _eventType;
  late String _audience;
  late DateTime _startDate;
  late DateTime _endDate;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _descriptionController =
        TextEditingController(text: existing?.description ?? '');
    _eventType = existing?.eventType ?? 'event';
    _audience = existing?.audience ?? 'All';
    _startDate = existing?.startDate ?? widget.initialDay;
    _endDate = existing?.endDate ?? widget.initialDay;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isStart}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _startDate : _endDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _startDate = picked;
        if (_endDate.isBefore(_startDate)) _endDate = _startDate;
      } else {
        _endDate = picked;
        if (_endDate.isBefore(_startDate)) _startDate = _endDate;
      }
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final event = CalendarEventModel(
        id: widget.existing?.id ?? '',
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        eventType: _eventType,
        startDate: _startDate,
        endDate: _endDate,
        audience: _audience,
        createdBy: widget.existing?.createdBy ?? widget.createdBy,
      );
      if (widget.existing == null) {
        await widget.dataSource.createEvent(event);
      } else {
        await widget.dataSource.updateEvent(event);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyErrorMessage(e, action: 'save event')),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return AlertDialog(
      title: Text(isEdit ? 'Edit Event / ترمیم' : 'Add Event / نیا پروگرام'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Title / عنوان',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Title is required. / عنوان ضروری ہے۔'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Description (optional) / تفصیل',
                  border: OutlineInputBorder(),
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _eventType,
                decoration: const InputDecoration(
                  labelText: 'Type / قسم',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final type in CalendarEventModel.eventTypes)
                    DropdownMenuItem(
                        value: type, child: Text(eventTypeLabel(type))),
                ],
                onChanged: (v) => setState(() => _eventType = v ?? 'event'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _audience,
                decoration: const InputDecoration(
                  labelText: 'Audience / کس کے لیے',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final audience in CalendarEventModel.audiences)
                    DropdownMenuItem(value: audience, child: Text(audience)),
                ],
                onChanged: (v) => setState(() => _audience = v ?? 'All'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickDate(isStart: true),
                      icon: const Icon(Icons.event_rounded, size: 16),
                      label: Text('From ${displayDate(_startDate)}'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickDate(isStart: false),
                      icon: const Icon(Icons.event_rounded, size: 16),
                      label: Text('To ${displayDate(_endDate)}'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel / منسوخ'),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _save,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
          child: Text(_saving ? 'Saving...' : 'Save / محفوظ کریں'),
        ),
      ],
    );
  }
}
