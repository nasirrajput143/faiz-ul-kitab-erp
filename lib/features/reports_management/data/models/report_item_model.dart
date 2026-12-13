import 'package:faiz_ul_kitab/features/reports_management/domain/entities/report_item.dart';

class ReportItemModel extends ReportItem {
  const ReportItemModel({
    required super.id,
    required super.title,
    required super.description,
    required super.category,
    required super.generatedDate,
    required super.summaryMetrics,
  });

  factory ReportItemModel.fromJson(Map<String, dynamic> json) {
    return ReportItemModel(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      category: ReportCategory.values.firstWhere(
        (e) => e.name == json['category'],
        orElse: () => ReportCategory.financial,
      ),
      generatedDate: json['generated_date'] != null
          ? DateTime.parse(json['generated_date'] as String)
          : DateTime.now(),
      summaryMetrics: (json['summary_metrics'] as Map<String, dynamic>?)?.map(
            (k, v) => MapEntry(k, v.toString()),
          ) ??
          {},
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'category': category.name,
      'generated_date': generatedDate.toIso8601String(),
      'summary_metrics': summaryMetrics,
    };
  }
}
