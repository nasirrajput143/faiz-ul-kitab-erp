import 'package:equatable/equatable.dart';

enum ReportCategory { financial, academic, attendance, faculty }

class ReportItem extends Equatable {
  final String id;
  final String title;
  final String description;
  final ReportCategory category;
  final DateTime generatedDate;
  final Map<String, String> summaryMetrics;

  const ReportItem({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.generatedDate,
    required this.summaryMetrics,
  });

  @override
  List<Object?> get props => [
        id,
        title,
        description,
        category,
        generatedDate,
        summaryMetrics,
      ];
}
