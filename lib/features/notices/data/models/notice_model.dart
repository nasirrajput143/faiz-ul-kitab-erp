import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';

class NoticeModel {
  final String id;
  final String title;
  final String content;
  final String
      category; // 'General', 'Academic', 'Attendance', 'Hifz', 'Finance', 'Event'
  final String priority; // 'Normal', 'Important', 'Urgent'
  final String
      targetAudience; // 'All', 'Students', 'Teachers', 'Parents', 'Accountant'
  final String? targetDepartment;
  final String authorName;
  final DateTime createdAt;
  final bool isRead;

  const NoticeModel({
    required this.id,
    required this.title,
    required this.content,
    required this.category,
    required this.priority,
    required this.targetAudience,
    this.targetDepartment,
    required this.authorName,
    required this.createdAt,
    this.isRead = false,
  });

  NoticeModel copyWith({
    String? id,
    String? title,
    String? content,
    String? category,
    String? priority,
    String? targetAudience,
    String? targetDepartment,
    String? authorName,
    DateTime? createdAt,
    bool? isRead,
  }) {
    return NoticeModel(
      id: id ?? this.id,
      title: title ?? this.title,
      content: content ?? this.content,
      category: category ?? this.category,
      priority: priority ?? this.priority,
      targetAudience: targetAudience ?? this.targetAudience,
      targetDepartment: targetDepartment ?? this.targetDepartment,
      authorName: authorName ?? this.authorName,
      createdAt: createdAt ?? this.createdAt,
      isRead: isRead ?? this.isRead,
    );
  }

  factory NoticeModel.fromJson(Map<String, dynamic> json) {
    return NoticeModel(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      category: json['category']?.toString() ?? 'General',
      priority: json['priority']?.toString() ?? 'Normal',
      targetAudience: json['target_audience']?.toString() ?? 'All',
      targetDepartment: json['target_department']?.toString(),
      authorName: json['author_name']?.toString() ?? 'Administrator',
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      isRead: json['is_read'] == true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'content': content,
      'category': category,
      'priority': priority,
      'target_audience': targetAudience,
      if (targetDepartment != null) 'target_department': targetDepartment,
      'author_name': authorName,
      'created_at': createdAt.toIso8601String(),
    };
  }

  /// Payload for inserting into Supabase. The UI generates text ids like
  /// 'nt-<timestamp>'; those are omitted so Postgres generates a uuid.
  Map<String, dynamic> toSupabaseJson() {
    final map = toJson();
    if (!isUuidValue(id)) map.remove('id');
    return map;
  }
}
