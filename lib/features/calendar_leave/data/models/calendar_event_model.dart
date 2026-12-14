import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';

/// One row of `public.calendar_events`
/// (supabase/phase7_parts/a_calendar_leave.sql, shipped to the user as
/// part of supabase/phase7_operations.sql).
///
/// [eventType] is 'holiday' | 'event' | 'exam'. [audience] follows the
/// notices convention: 'All' | 'Students' | 'Teachers' | 'Parents'.
/// [startDate] / [endDate] are date-only (time stripped on parse).
class CalendarEventModel {
  final String id;
  final String title;
  final String? description;
  final String eventType;
  final DateTime startDate;
  final DateTime endDate;
  final String audience;
  final String? createdBy;
  final DateTime? createdAt;

  const CalendarEventModel({
    required this.id,
    required this.title,
    this.description,
    required this.eventType,
    required this.startDate,
    required this.endDate,
    this.audience = 'All',
    this.createdBy,
    this.createdAt,
  });

  static const List<String> eventTypes = ['holiday', 'event', 'exam'];
  static const List<String> audiences = [
    'All',
    'Students',
    'Teachers',
    'Parents',
  ];

  bool get isHoliday => eventType.toLowerCase() == 'holiday';

  CalendarEventModel copyWith({
    String? id,
    String? title,
    String? description,
    String? eventType,
    DateTime? startDate,
    DateTime? endDate,
    String? audience,
    String? createdBy,
    DateTime? createdAt,
  }) {
    return CalendarEventModel(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      eventType: eventType ?? this.eventType,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      audience: audience ?? this.audience,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory CalendarEventModel.fromJson(Map<String, dynamic> json) {
    final start = _parseDate(json['start_date']) ?? DateTime.now();
    final end = _parseDate(json['end_date']) ?? start;
    return CalendarEventModel(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString(),
      eventType: (json['event_type']?.toString() ?? 'event').toLowerCase(),
      startDate: start,
      endDate: end.isBefore(start) ? start : end,
      audience: json['audience']?.toString() ?? 'All',
      createdBy: json['created_by']?.toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }

  static DateTime? _parseDate(Object? value) {
    if (value == null) return null;
    final parsed = DateTime.tryParse(value.toString());
    if (parsed == null) return null;
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  static String formatDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'event_type': eventType.toLowerCase(),
      'start_date': formatDate(startDate),
      'end_date': formatDate(endDate),
      'audience': audience,
      if (createdBy != null) 'created_by': createdBy,
    };
  }

  /// Payload for Supabase. Non-uuid UI ids are omitted so Postgres
  /// generates the uuid (same rule as NoticeModel.toSupabaseJson).
  Map<String, dynamic> toSupabaseJson() {
    final map = toJson();
    if (!isUuidValue(id)) map.remove('id');
    if (createdBy != null && !isUuidValue(createdBy!)) {
      map.remove('created_by');
    }
    return map;
  }
}
