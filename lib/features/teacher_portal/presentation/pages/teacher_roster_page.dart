import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/datasources/teacher_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/models/teacher_model.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/datasources/hifz_remote_datasource.dart';

class TeacherRosterPage extends StatefulWidget {
  const TeacherRosterPage({super.key});

  @override
  State<TeacherRosterPage> createState() => _TeacherRosterPageState();
}

class _TeacherRosterPageState extends State<TeacherRosterPage> {
  final TeacherRemoteDataSource _teacherDataSource =
      TeacherRemoteDataSourceImpl();
  final StudentRemoteDataSource _studentDataSource =
      StudentRemoteDataSourceImpl();
  final HifzRemoteDataSource _hifzDataSource = HifzRemoteDataSourceImpl();

  bool _isLoading = true;
  TeacherModel? _teacher;
  List<StudentModel> _assignedStudents = [];
  Map<String, int?> _studentParas = {};
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadDynamicRoster();
  }

  Future<void> _loadDynamicRoster() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authState = context.read<AuthBloc>().state;
      String teacherEmail = '';

      if (authState is AuthenticatedState) {
        teacherEmail = authState.user.email;
      }

      // 1. Resolve Teacher Identity
      final teacher = await _teacherDataSource.getTeacherByEmail(teacherEmail);

      if (teacher != null) {
        // 2. Fetch scoped students
        final allStudents = await _studentDataSource.getStudents();
        final scopedStudents = allStudents.where((s) {
          if (teacher.department.contains('Hifz')) {
            return s.isHifzStudent || s.gradeOrDepartment.contains('Hifz');
          } else {
            return !s.isHifzStudent ||
                s.gradeOrDepartment.contains(teacher.department);
          }
        }).toList();

        final activeStudents = scopedStudents;

        // 3. Fetch Para progress for each assigned student
        final Map<String, int?> parasMap = {};
        for (final student in activeStudents) {
          final hifzRecords = await _hifzDataSource
              .getHifzRecordsForStudent(student.rollNumber);
          parasMap[student.rollNumber] =
              hifzRecords.isNotEmpty ? hifzRecords.first.currentPara : null;
        }

        if (mounted) {
          setState(() {
            _teacher = teacher;
            _assignedStudents = activeStudents;
            _studentParas = parasMap;
            _isLoading = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _teacher = null;
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primaryColor = theme.primaryColor;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Assigned Roster / میری طالب علم روسٹر'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh / تروتازہ کریں',
            onPressed: _loadDynamicRoster,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? _buildErrorState(context, _errorMessage!)
              : _teacher == null
                  ? _buildUnlinkedState(context)
                  : _buildDynamicRosterView(context, primaryColor, theme),
    );
  }

  Widget _buildDynamicRosterView(
      BuildContext context, Color primaryColor, ThemeData theme) {
    final teacher = _teacher!;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Roster Summary Header Card
          Card(
            elevation: 1.5,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${teacher.department} — Ustad Class Roster',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Total Assigned: ${_assignedStudents.length} Students (Supervisor: ${teacher.name})',
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.check_circle_outline_rounded,
                        size: 18),
                    label: const Text('Mark All'),
                    onPressed: () =>
                        context.pushNamed(RouteNames.markAttendance),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          Text(
            'Assigned Students Roster / طالب علم کی فہرست',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),

          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _assignedStudents.length,
            separatorBuilder: (context, index) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final student = _assignedStudents[index];
              final currentPara = _studentParas[student.rollNumber];

              return Card(
                elevation: 1,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: primaryColor.withOpacity(0.12),
                        child: Text(
                          student.fullName.isNotEmpty
                              ? student.fullName[0].toUpperCase()
                              : 'S',
                          style: TextStyle(
                            color: primaryColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  student.fullName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade200,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    student.rollNumber,
                                    style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Father: ${student.fatherName} • ${student.gradeOrDepartment}',
                              style: TextStyle(
                                  fontSize: 12, color: Colors.grey.shade600),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Chip(
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  label: Text(currentPara != null
                                      ? 'Para $currentPara'
                                      : 'No Hifz Record'),
                                  backgroundColor:
                                      const Color(0xFFD4AF37).withOpacity(0.2),
                                  labelStyle: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.green.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    'Present',
                                    style: TextStyle(
                                      color: Colors.green,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit_note_rounded,
                            color: Color(0xFFD4AF37)),
                        tooltip: 'Record Sabaq',
                        onPressed: () =>
                            context.pushNamed(RouteNames.hifzRecord),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildUnlinkedState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.person_off_rounded,
                size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              'Teacher Profile Not Linked',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Your staff login is active, but teacher profile linking is pending.',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: Colors.grey.shade600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _loadDynamicRoster,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(BuildContext context, String error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline_rounded,
                size: 64, color: Colors.red),
            const SizedBox(height: 16),
            Text(
              'Failed to Load Roster Data',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              error,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: Colors.grey.shade600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _loadDynamicRoster,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
