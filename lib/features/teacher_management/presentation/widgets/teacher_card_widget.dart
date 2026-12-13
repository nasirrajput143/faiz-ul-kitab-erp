import 'package:flutter/material.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/person_avatar.dart';
import 'package:faiz_ul_kitab/features/teacher_management/domain/entities/teacher.dart';

class TeacherCardWidget extends StatelessWidget {
  final Teacher teacher;
  final VoidCallback? onTap;

  const TeacherCardWidget({
    super.key,
    required this.teacher,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 1,
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.all(16),
        leading: PersonAvatar(
          name: teacher.name,
          photoPath: teacher.photoPath,
          radius: 20,
          backgroundColor: theme.primaryColor.withAlpha(30),
          foregroundColor: theme.primaryColor,
        ),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                teacher.name,
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                teacher.status,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.green.shade800,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text('${teacher.designation} • ${teacher.department}',
                style: theme.textTheme.bodyMedium),
            const SizedBox(height: 2),
            Text('ID: ${teacher.employeeId} | ${teacher.phone}',
                style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
