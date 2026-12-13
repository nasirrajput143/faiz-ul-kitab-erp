import 'package:flutter/material.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/features/student_management/domain/entities/student.dart';

class StudentCardWidget extends StatelessWidget {
  final Student student;
  final VoidCallback? onTap;

  const StudentCardWidget({
    super.key,
    required this.student,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final initial =
        student.fullName.isNotEmpty ? student.fullName[0].toUpperCase() : 'S';
    final isHifz = student.isHifzStudent ||
        student.gradeOrDepartment.toLowerCase().contains('hifz') ||
        student.gradeOrDepartment.contains('حفظ');

    return Card(
      elevation: isDark ? 2 : 1.5,
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(14.0),
          child: Row(
            children: [
              // 1. Avatar with Status Dot
              Stack(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: isHifz
                        ? AppColors.accent.withOpacity(0.2)
                        : theme.primaryColor.withOpacity(0.15),
                    child: Text(
                      initial,
                      style: TextStyle(
                        color: isHifz ? AppColors.accent : theme.primaryColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: student.isActive ? Colors.green : Colors.red,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 14),

              // 2. Student Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            student.fullName,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            'Roll: ${student.rollNumber}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const Text(' • '),
                        Expanded(
                          child: Text(
                            student.gradeOrDepartment,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Father: ${student.fatherName}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color:
                            theme.textTheme.bodySmall?.color?.withOpacity(0.7),
                      ),
                    ),
                  ],
                ),
              ),

              // 3. Dept Tag & Status Pill
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isHifz
                          ? const Color(0xFFD4AF37).withOpacity(0.15)
                          : Colors.teal.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isHifz
                            ? const Color(0xFFD4AF37)
                            : Colors.teal.shade200,
                        width: 0.8,
                      ),
                    ),
                    child: Text(
                      isHifz ? 'Hifz Dept' : 'Academic',
                      style: TextStyle(
                        color: isHifz
                            ? const Color(0xFFB8860B)
                            : Colors.teal.shade800,
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        student.isActive
                            ? Icons.check_circle_rounded
                            : Icons.cancel_rounded,
                        size: 13,
                        color: student.isActive
                            ? Colors.green.shade600
                            : Colors.red.shade600,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        student.isActive ? 'Active' : 'Inactive',
                        style: TextStyle(
                          color: student.isActive
                              ? Colors.green.shade600
                              : Colors.red.shade600,
                          fontWeight: FontWeight.w600,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.chevron_right_rounded,
                          size: 16, color: Colors.grey.shade400),
                    ],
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
