import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_hero_header.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_shortcut_grid.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/confirm_delete_dialog.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/academic_diary/data/datasources/diary_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/academic_diary/data/models/student_diary_model.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';

class StudentDiaryPage extends StatefulWidget {
  final String? studentRollNumberOverride;
  final String? studentNameOverride;

  const StudentDiaryPage({
    super.key,
    this.studentRollNumberOverride,
    this.studentNameOverride,
  });

  @override
  State<StudentDiaryPage> createState() => _StudentDiaryPageState();
}

class _StudentDiaryPageState extends State<StudentDiaryPage> {
  final DiaryRemoteDataSource _diaryDataSource = DiaryRemoteDataSourceImpl();
  final StudentRemoteDataSource _studentDataSource =
      StudentRemoteDataSourceImpl();

  bool _isLoading = true;
  String? _errorMessage;
  List<StudentDiaryModel> _entries = [];
  String _displayName = 'Student Diary / ڈائری';
  bool _canDelete = false;
  bool _identityUnresolved = false;

  @override
  void initState() {
    super.initState();
    _loadDiary();
  }

  Future<void> _loadDiary() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _identityUnresolved = false;
    });

    try {
      // Delete is admin/principal only (matches the RLS delete policy).
      final roleState = context.read<AuthBloc>().state;
      _canDelete = roleState is AuthenticatedState &&
          (roleState.user.role.name == 'admin' ||
              roleState.user.role.name == 'principal');

      String rollNumber = widget.studentRollNumberOverride ?? '';

      if (rollNumber.isEmpty) {
        final authState = context.read<AuthBloc>().state;
        if (authState is AuthenticatedState) {
          var student =
              await _studentDataSource.getStudentByUserId(authState.user.id);
          student ??=
              await _studentDataSource.getStudentByEmail(authState.user.email);
          if (student != null) {
            rollNumber = student.rollNumber;
            _displayName = '${student.fullName} (${student.rollNumber})';
          }
        }
      } else {
        _displayName = widget.studentNameOverride ?? 'Roll # $rollNumber';
      }

      // Never substitute another student's roll number: if we cannot
      // tell whose diary this is, show an honest empty state instead.
      if (rollNumber.isEmpty) {
        if (mounted) {
          setState(() {
            _entries = [];
            _identityUnresolved = true;
            _isLoading = false;
          });
        }
        return;
      }

      final list = await _diaryDataSource.getDiaryForStudent(rollNumber);

      if (mounted) {
        setState(() {
          _entries = list;
          _isLoading = false;
        });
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

  Future<void> _deleteEntry(StudentDiaryModel entry) async {
    final confirmed = await showConfirmDeleteDialog(
      context,
      title: 'Delete Diary Entry?',
      message:
          'The ${entry.subject} diary entry for ${entry.studentName} will be permanently deleted.',
    );
    if (!confirmed || !mounted) return;
    try {
      await _diaryDataSource.deleteDiaryEntry(entry.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Diary entry deleted.'),
          backgroundColor: Colors.green,
        ),
      );
      await _loadDiary();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily Diary & Homework / روزنامچہ'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadDiary,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? AppErrorWidget(message: _errorMessage!, onRetry: _loadDiary)
              : _identityUnresolved
                  ? _buildIdentityUnresolvedState(context)
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          PortalHeroHeader(
                            title: _displayName,
                            subtitle: 'Classwork, Homework & Teacher Remarks',
                            roleBadge: 'DAILY DIARY / روزنامچہ',
                            icon: Icons.book_rounded,
                          ),
                          const SizedBox(height: 20),

                          // 4-Tile Shortcut Grid
                          Text(
                            'Diary Quick Actions / ڈائری خدمات',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          PortalShortcutGrid(
                            items: [
                              ShortcutItem(
                                label: 'Today\'s Homework',
                                urduLabel: 'آج کا ہوم ورک',
                                icon: Icons.edit_note_rounded,
                                color: AppColors.primary,
                                badgeText: '${_entries.length}',
                                onTap: _loadDiary,
                              ),
                              ShortcutItem(
                                label: 'Teacher Remarks',
                                urduLabel: 'استاد کے ریمارکس',
                                icon: Icons.comment_rounded,
                                color: AppColors.accent,
                                onTap: () {},
                              ),
                              ShortcutItem(
                                label: 'Class Timetable',
                                urduLabel: 'کلاس ٹائم ٹیبل',
                                icon: Icons.schedule_rounded,
                                color: Colors.indigo.shade600,
                                onTap: () => context
                                    .pushNamed(RouteNames.timetableSchedule),
                              ),
                              ShortcutItem(
                                label: 'Exam Results',
                                urduLabel: 'امتحانی نتائج',
                                icon: Icons.grade_rounded,
                                color: Colors.teal.shade700,
                                onTap: () => context
                                    .pushNamed(RouteNames.academicResults),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),

                          Text(
                            'Assigned Tasks & Notes / تفویض کردہ اسباق',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),

                          if (_entries.isEmpty)
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.all(32.0),
                                child: Column(
                                  children: [
                                    Icon(Icons.assignment_turned_in_rounded,
                                        size: 48, color: Colors.grey.shade400),
                                    const SizedBox(height: 12),
                                    const Text(
                                      'No Diary Entries Found',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16),
                                    ),
                                    const SizedBox(height: 4),
                                    const Text(
                                      'No homework or classwork recorded for today.',
                                      style: TextStyle(
                                          color: Colors.grey, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          else
                            ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: _entries.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 14),
                              itemBuilder: (context, index) {
                                final item = _entries[index];
                                return Card(
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16)),
                                  elevation: 1.5,
                                  child: Padding(
                                    padding: const EdgeInsets.all(16.0),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Row(
                                              children: [
                                                Container(
                                                  padding:
                                                      const EdgeInsets.all(8),
                                                  decoration: BoxDecoration(
                                                    color: AppColors.primary
                                                        .withOpacity(0.12),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            10),
                                                  ),
                                                  child: const Icon(
                                                      Icons.menu_book_rounded,
                                                      color: AppColors.primary,
                                                      size: 20),
                                                ),
                                                const SizedBox(width: 10),
                                                Text(
                                                  item.subject,
                                                  style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 16),
                                                ),
                                              ],
                                            ),
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 8,
                                                      vertical: 3),
                                                  decoration: BoxDecoration(
                                                    color: AppColors.accent
                                                        .withOpacity(0.2),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            8),
                                                  ),
                                                  child: Text(
                                                    '${item.date.day}/${item.date.month}/${item.date.year}',
                                                    style: const TextStyle(
                                                        color: AppColors
                                                            .primaryDark,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        fontSize: 11),
                                                  ),
                                                ),
                                                if (_canDelete)
                                                  IconButton(
                                                    icon: const Icon(
                                                      Icons
                                                          .delete_outline_rounded,
                                                      color: Colors.red,
                                                    ),
                                                    tooltip:
                                                        'Delete diary entry',
                                                    visualDensity:
                                                        VisualDensity.compact,
                                                    onPressed: () =>
                                                        _deleteEntry(item),
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 12),

                                        // Classwork Block
                                        Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: Colors.blue.shade50,
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Text(
                                                'Classwork / کلاس کا کام:',
                                                style: TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    color: Colors.blue,
                                                    fontSize: 12),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                item.classwork,
                                                style: const TextStyle(
                                                    fontSize: 13,
                                                    color: Colors.black87),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 10),

                                        // Homework Block
                                        Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: Colors.amber.shade50,
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Homework / گھر کا کام:',
                                                style: TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    color:
                                                        Colors.amber.shade900,
                                                    fontSize: 12),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                item.homework,
                                                style: const TextStyle(
                                                    fontSize: 13,
                                                    color: Colors.black87),
                                              ),
                                            ],
                                          ),
                                        ),

                                        if (item.teacherRemarks != null &&
                                            item.teacherRemarks!
                                                .isNotEmpty) ...[
                                          const SizedBox(height: 10),
                                          Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Icon(Icons.comment_rounded,
                                                  size: 16, color: Colors.teal),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  'Ustad Remarks: ${item.teacherRemarks}',
                                                  style: TextStyle(
                                                      color:
                                                          Colors.teal.shade800,
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w500),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                        const SizedBox(height: 8),
                                        const Divider(height: 1),
                                        const SizedBox(height: 6),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              'Teacher: ${item.teacherName}',
                                              style: TextStyle(
                                                  color: Colors.grey.shade600,
                                                  fontSize: 11),
                                            ),
                                            Text(
                                              item.department,
                                              style: TextStyle(
                                                  color: Colors.grey.shade600,
                                                  fontSize: 11),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
    );
  }

  Widget _buildIdentityUnresolvedState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.person_search_rounded,
                size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            const Text(
              'No Student Linked / کوئی طالب علم منسلک نہیں',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Your account is not linked to a student record, so no diary '
              'can be shown. Please contact the madrasa office. / '
              'آپ کا اکاؤنٹ کسی طالب علم کے ریکارڈ سے منسلک نہیں، اس لیے '
              'ڈائری نہیں دکھائی جا سکتی۔ براہ کرم دفتر سے رابطہ کریں۔',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _loadDiary,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Refresh / دوبارہ کوشش'),
            ),
          ],
        ),
      ),
    );
  }
}
