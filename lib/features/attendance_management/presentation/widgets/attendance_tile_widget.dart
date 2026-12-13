import 'package:flutter/material.dart';
import 'package:faiz_ul_kitab/features/attendance_management/domain/entities/attendance_record.dart';

class AttendanceTileWidget extends StatelessWidget {
  final AttendanceRecord record;
  final ValueChanged<AttendanceStatus> onStatusChanged;

  const AttendanceTileWidget({
    super.key,
    required this.record,
    required this.onStatusChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    Color statusColor;
    switch (record.status) {
      case AttendanceStatus.present:
        statusColor = Colors.green.shade700;
        break;
      case AttendanceStatus.absent:
        statusColor = Colors.red.shade700;
        break;
      case AttendanceStatus.late:
        statusColor = Colors.amber.shade800;
        break;
      case AttendanceStatus.leave:
        statusColor = Colors.blue.shade700;
        break;
    }

    return Card(
      elevation: isDark ? 3 : 1.5,
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: statusColor.withOpacity(0.15),
                  child: Text(
                    record.name.isNotEmpty ? record.name[0].toUpperCase() : 'S',
                    style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 16),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        record.name,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'ID: ${record.rollOrEmployeeNumber} • ${record.departmentOrGrade}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.textTheme.bodySmall?.color
                              ?.withOpacity(0.75),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: statusColor.withOpacity(0.4)),
                  ),
                  child: Text(
                    record.status.name.toUpperCase(),
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildPillButton(
                        context,
                        label: 'Present',
                        status: AttendanceStatus.present,
                        activeColor: Colors.green.shade700,
                        icon: Icons.check_circle_rounded,
                      ),
                      const SizedBox(width: 6),
                      _buildPillButton(
                        context,
                        label: 'Absent',
                        status: AttendanceStatus.absent,
                        activeColor: Colors.red.shade700,
                        icon: Icons.cancel_rounded,
                      ),
                      const SizedBox(width: 6),
                      _buildPillButton(
                        context,
                        label: 'Late',
                        status: AttendanceStatus.late,
                        activeColor: Colors.amber.shade800,
                        icon: Icons.access_time_rounded,
                      ),
                      const SizedBox(width: 6),
                      _buildPillButton(
                        context,
                        label: 'Leave',
                        status: AttendanceStatus.leave,
                        activeColor: Colors.blue.shade700,
                        icon: Icons.event_note_rounded,
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPillButton(
    BuildContext context, {
    required String label,
    required AttendanceStatus status,
    required Color activeColor,
    required IconData icon,
  }) {
    final isSelected = record.status == status;

    return InkWell(
      onTap: () => onStatusChanged(status),
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? activeColor : activeColor.withOpacity(0.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? activeColor : activeColor.withOpacity(0.2),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? Colors.white : activeColor,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : activeColor,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
