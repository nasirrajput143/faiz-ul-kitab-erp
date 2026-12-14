import 'package:flutter/material.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/models/attendance_record_model.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/core/validation.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_hero_header.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/academic_diary/data/datasources/diary_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/academic_diary/data/models/student_diary_model.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/datasources/results_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/academic_results/data/models/exam_result_model.dart';
import 'package:faiz_ul_kitab/features/attendance_management/data/datasources/attendance_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/datasources/finance_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/finance_management/data/models/fee_voucher_model.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/datasources/hifz_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/hifz_management/data/models/hifz_record_model.dart';
import 'package:faiz_ul_kitab/features/notices/data/datasources/notices_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/notices/data/models/notice_model.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';
import 'package:faiz_ul_kitab/features/timetable/data/datasources/timetable_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/timetable/data/models/timetable_model.dart';
import 'package:faiz_ul_kitab/core/photos/photo_service.dart';
import 'package:faiz_ul_kitab/core/export/id_cert_actions.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/person_avatar.dart';
import 'package:faiz_ul_kitab/features/structure_management/data/datasources/structure_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/structure_management/domain/entities/structure.dart';
import 'package:faiz_ul_kitab/features/structure_management/presentation/widgets/class_section_picker.dart';
import 'package:faiz_ul_kitab/features/documents/presentation/widgets/documents_section.dart';

class StudentProfilePage extends StatefulWidget {
  final String studentId;
  final StudentModel? initialStudent;
  final StudentRemoteDataSource? studentDataSource;

  const StudentProfilePage({
    super.key,
    required this.studentId,
    this.initialStudent,
    this.studentDataSource,
  });

  @override
  State<StudentProfilePage> createState() => _StudentProfilePageState();
}

class _StudentProfilePageState extends State<StudentProfilePage> {
  late final StudentRemoteDataSource _studentDataSource =
      widget.studentDataSource ?? StudentRemoteDataSourceImpl();
  final ResultsRemoteDataSource _resultsDataSource =
      ResultsRemoteDataSourceImpl();
  final AttendanceRemoteDataSource _attendanceDataSource =
      AttendanceRemoteDataSourceImpl();
  final HifzRemoteDataSource _hifzDataSource = HifzRemoteDataSourceImpl();
  final DiaryRemoteDataSource _diaryDataSource = DiaryRemoteDataSourceImpl();
  final TimetableRemoteDataSource _timetableDataSource =
      TimetableRemoteDataSourceImpl();
  final FinanceRemoteDataSource _financeDataSource =
      FinanceRemoteDataSourceImpl();
  final NoticesRemoteDataSource _noticesDataSource =
      NoticesRemoteDataSourceImpl();
  final StructureRemoteDataSource _structureDataSource =
      StructureRemoteDataSourceImpl();
  final PhotoService _photoService = PhotoService();

  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;

  StudentModel? _student;
  List<ExamResultModel> _examResults = [];
  HifzRecordModel? _latestHifz;
  List<StudentDiaryModel> _diaryEntries = [];
  List<TimetableModel> _classSchedule = [];
  FeeVoucherModel? _latestFeeVoucher;
  List<NoticeModel> _relevantNotices = [];

  // Phase 6a structure (null until loaded / when SQL not run yet):
  // used to show class/section names instead of raw ids.
  StructureSnapshot? _structure;
  bool _isUploadingPhoto = false;

  @override
  void initState() {
    super.initState();
    _loadAllStudentData();
  }

  Future<void> _loadAllStudentData({bool forceRefresh = false}) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      StudentModel? student =
          forceRefresh ? null : (_student ?? widget.initialStudent);
      if (student == null) {
        student = await _studentDataSource.getStudentById(widget.studentId);
        if (student == null) {
          final all = await _studentDataSource.getStudents();
          try {
            student = all.firstWhere(
              (s) =>
                  s.id == widget.studentId || s.rollNumber == widget.studentId,
            );
          } catch (_) {
            student = null;
          }
        }
      }

      if (student == null) {
        if (mounted) {
          setState(() {
            _errorMessage = 'Student not found / طالب علم نہیں ملا';
            _isLoading = false;
          });
        }
        return;
      }

      _student = student;
      final rollNumber = student.rollNumber;
      final dept = student.gradeOrDepartment;

      // Section-safe aggregation: one failing section (e.g. a table that
      // has not been created yet) must not kill the whole profile or leak
      // unhandled async errors. Failures are collected and surfaced in a
      // snackbar; the affected section simply shows its empty state.
      final sectionErrors = <String>[];
      Future<T> section<T>(String name, Future<T> future, T fallback) async {
        try {
          return await future;
        } catch (e) {
          sectionErrors.add('$name: $e');
          return fallback;
        }
      }

      final results = await section(
          'Exam results',
          _resultsDataSource.getResultsForStudent(rollNumber),
          <ExamResultModel>[]);
      await section(
          'Attendance',
          _attendanceDataSource.getDailyRoster(DateTime.now()),
          <AttendanceRecordModel>[]);
      final hifzList = await section(
          'Hifz', _hifzDataSource.getHifzRecords(), <HifzRecordModel>[]);
      final diary = await section(
          'Diary',
          _diaryDataSource.getDiaryForStudent(rollNumber),
          <StudentDiaryModel>[]);
      final timetable = await section(
          'Timetable',
          _timetableDataSource.getTimetableForDepartment(dept),
          <TimetableModel>[]);
      final vouchers = await section(
          'Fees', _financeDataSource.getFeeVouchers(), <FeeVoucherModel>[]);
      final notices = await section(
          'Notices', _noticesDataSource.getAllNotices(), <NoticeModel>[]);
      // Structure is optional (Phase 6a SQL may not have run): load
      // quietly, never as a profile error.
      StructureSnapshot? structure;
      try {
        structure = await _structureDataSource.loadStructure();
      } catch (_) {
        structure = null;
      }

      // Strictly this student's records — never fall back to another
      // student's first record.
      HifzRecordModel? matchedHifz;
      for (final h in hifzList) {
        if (h.rollNumber == rollNumber) {
          matchedHifz = h;
          break;
        }
      }

      FeeVoucherModel? matchedVoucher;
      for (final v in vouchers) {
        if (v.rollNumber == rollNumber) {
          matchedVoucher = v;
          break;
        }
      }

      if (sectionErrors.isNotEmpty && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Some sections could not be loaded: ${sectionErrors.first}'),
            backgroundColor: Colors.red,
          ),
        );
      }

      if (mounted) {
        setState(() {
          _examResults = results;
          _latestHifz = matchedHifz;
          _diaryEntries = diary;
          _classSchedule = timetable;
          _latestFeeVoucher = matchedVoucher;
          _relevantNotices = notices;
          _structure = structure;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage =
              friendlyErrorMessage(e, action: 'load the student profile');
          _isLoading = false;
        });
      }
    }
  }

  bool _canEditStudent(BuildContext context) {
    try {
      final authState = context.read<AuthBloc>().state;
      if (authState is AuthenticatedState) {
        return authState.user.role == UserRole.admin ||
            authState.user.role == UserRole.principal;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> _saveUpdatedStudent(StudentModel updatedStudent) async {
    setState(() {
      _isSaving = true;
    });
    try {
      final saved = await _studentDataSource.updateStudent(updatedStudent);
      if (!mounted) return;
      setState(() {
        _student = saved;
        _isSaving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Student ${saved.fullName} updated successfully.'),
          backgroundColor: Colors.green.shade700,
        ),
      );
      await _loadAllStudentData(forceRefresh: true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyErrorMessage(e, action: 'update the student')),
          backgroundColor: e is StudentDetailsNotSavedException
              ? Colors.orange.shade800
              : Colors.red.shade700,
        ),
      );
      if (e is StudentDetailsNotSavedException) {
        // The core record did save; reload so the profile shows it.
        await _loadAllStudentData(forceRefresh: true);
      }
    }
  }

  Future<void> _confirmAndToggleStatus() async {
    final current = _student;
    if (current == null || _isSaving) return;

    final targetActive = !current.isActive;
    final targetLabel = targetActive ? 'ACTIVE' : 'INACTIVE';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Change Status to $targetLabel?'),
        content: Text(
          'Are you sure you want to mark ${current.fullName} (Roll #${current.rollNumber}) as $targetLabel?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  targetActive ? Colors.green.shade700 : Colors.red.shade700,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text('Mark $targetLabel'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final updated =
          StudentModel.fromStudent(current.copyWith(isActive: targetActive));
      await _saveUpdatedStudent(updated);
    }
  }

  Future<void> _showEditStudentDialog() async {
    final current = _student;
    if (current == null || _isSaving) return;

    final updated = await showDialog<StudentModel>(
      context: context,
      builder: (dialogContext) => _EditStudentDialog(student: current),
    );

    if (updated != null) {
      await _saveUpdatedStudent(updated);
    }
  }

  Future<void> _changePhoto() async {
    final current = _student;
    if (current == null || _isUploadingPhoto) return;
    final picked = await pickProfilePhoto(context);
    if (picked == null || !mounted) return;
    setState(() => _isUploadingPhoto = true);
    try {
      final bytes = await picked.readAsBytes();
      final path = await _photoService.uploadPhoto(
        table: 'students',
        recordId: current.id,
        bytes: bytes,
      );
      if (!mounted) return;
      setState(() {
        _student = StudentModel.fromStudent(current.copyWith(photoPath: path));
        _isUploadingPhoto = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Photo updated / تصویر اپ ڈیٹ ہو گئی'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isUploadingPhoto = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyErrorMessage(e, action: 'upload the photo')),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  String _classSectionLabel() {
    final student = _student!;
    final className = _structure?.classById(student.classId)?.name;
    final sectionName = _structure?.sectionById(student.sectionId)?.name;
    final base = (className != null && className.isNotEmpty)
        ? className
        : student.gradeOrDepartment;
    return sectionName == null || sectionName.isEmpty
        ? base
        : '$base • Section $sectionName';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final canEdit = _canEditStudent(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_student?.fullName ?? 'Student Profile / پروفائل'),
        actions: [
          if (_student != null)
            PopupMenuButton<String>(
              icon: const Icon(Icons.badge_rounded),
              tooltip: 'ID Card, Certificate, Hifz / کارڈ، سند، حفظ',
              onSelected: (value) {
                final student = _student!;
                if (value == 'id_print') {
                  printStudentIdCard(context, student);
                } else if (value == 'id_share') {
                  printStudentIdCard(context, student, share: true);
                } else if (value == 'certificate') {
                  showCertificateDialog(context, initialStudent: student);
                } else if (value == 'hifz') {
                  context.pushNamed(
                    RouteNames.hifzStudentProgress,
                    queryParameters: {
                      'studentId': student.id,
                      'roll': student.rollNumber,
                      'name': student.fullName,
                    },
                  );
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                    value: 'id_print', child: Text('Print ID Card')),
                PopupMenuItem(
                    value: 'id_share', child: Text('Share ID Card')),
                PopupMenuItem(
                    value: 'certificate',
                    child: Text('Certificate / سند')),
                PopupMenuItem(
                    value: 'hifz',
                    child: Text('Hifz Progress / حفظ پیش رفت')),
              ],
            ),
          if (canEdit && _student != null)
            IconButton(
              icon: const Icon(Icons.edit_rounded),
              tooltip: 'Edit Student / ترمیم',
              onPressed: _isSaving ? null : _showEditStudentDialog,
            ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh / تروتازہ کریں',
            onPressed: _isSaving
                ? null
                : () => _loadAllStudentData(forceRefresh: true),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? AppErrorWidget(
                  message: _errorMessage!, onRetry: _loadAllStudentData)
              : _student == null
                  ? const Center(child: Text('Student profile not found.'))
                  : RefreshIndicator(
                      onRefresh: () => _loadAllStudentData(forceRefresh: true),
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 1. Hero Header
                            PortalHeroHeader(
                              title: _student!.fullName,
                              subtitle:
                                  'Roll #: ${_student!.rollNumber} • ${_student!.gradeOrDepartment}',
                              roleBadge: _student!.isActive
                                  ? 'ACTIVE / فعال'
                                  : 'INACTIVE / غیرفعال',
                              icon: Icons.school_rounded,
                            ),
                            const SizedBox(height: 20),

                            // 2. Identity Card
                            _buildIdentityCard(context, theme, isDark, canEdit),
                            const SizedBox(height: 16),

                            // Phase 8B documents + required checklist
                            // (admin/principal only).
                            if (canEdit) ...[
                              DocumentsSection(
                                ownerType: 'student',
                                ownerId: _student!.id,
                                ownerName: _student!.fullName,
                                canManage: canEdit,
                              ),
                              const SizedBox(height: 16),
                            ],

                            // 3. Quick Stats Grid
                            _buildQuickStatsGrid(context, theme),
                            const SizedBox(height: 24),

                            // 4. Academic Performance Overview Section
                            _buildAcademicSection(context, theme),
                            const SizedBox(height: 20),

                            // 5. Attendance Overview Section
                            _buildAttendanceSection(context, theme),
                            const SizedBox(height: 20),

                            // 6. Hifz Memorization Progress Section
                            if (_student!.isHifzStudent ||
                                _latestHifz != null) ...[
                              _buildHifzSection(context, theme),
                              const SizedBox(height: 20),
                            ],

                            // 7. Daily Diary & Homework Section
                            _buildDiarySection(context, theme),
                            const SizedBox(height: 20),

                            // 8. Timetable Schedule Section
                            _buildTimetableSection(context, theme),
                            const SizedBox(height: 20),

                            // 9. Fee & Finance Status Section
                            _buildFinanceSection(context, theme),
                            const SizedBox(height: 20),

                            // 10. Notices & Broadcasts Section
                            _buildNoticesSection(context, theme),
                            const SizedBox(height: 32),
                          ],
                        ),
                      ),
                    ),
    );
  }

  // --- SECTION WIDGETS ---

  Widget _buildIdentityCard(
      BuildContext context, ThemeData theme, bool isDark, bool canEdit) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Row(
              children: [
                PersonAvatar(
                  name: _student!.fullName,
                  photoPath: _student!.photoPath,
                  radius: 32,
                  backgroundColor: AppColors.primary.withOpacity(0.12),
                  foregroundColor: AppColors.primary,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _student!.fullName,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Father: ${_student!.fatherName}',
                        style: TextStyle(
                            color: Colors.grey.shade700, fontSize: 13),
                      ),
                      Text(
                        'Phone: ${_student!.guardianPhone}',
                        style: TextStyle(
                            color: Colors.grey.shade600, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: _student!.isActive
                        ? Colors.green.shade50
                        : Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _student!.isActive
                          ? Colors.green.shade200
                          : Colors.red.shade200,
                    ),
                  ),
                  child: Text(
                    _student!.isActive ? 'Active' : 'Inactive',
                    style: TextStyle(
                      color: _student!.isActive
                          ? Colors.green.shade700
                          : Colors.red.shade700,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildInfoColumn('Roll Number', _student!.rollNumber),
                _buildInfoColumn('Class / Department', _classSectionLabel()),
                _buildInfoColumn(
                  'Admission',
                  '${_student!.admissionDate.day}/${_student!.admissionDate.month}/${_student!.admissionDate.year}',
                ),
              ],
            ),
            ..._buildProfileDetailRows(),
            if (canEdit) ...[
              const Divider(height: 24),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed:
                        (_isSaving || _isUploadingPhoto) ? null : _changePhoto,
                    icon: _isUploadingPhoto
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.photo_camera_rounded, size: 18),
                    label: const Text('Photo / تصویر'),
                  ),
                  ElevatedButton.icon(
                    onPressed: _isSaving ? null : _showEditStudentDialog,
                    icon: const Icon(Icons.edit_rounded, size: 18),
                    label: const Text('Edit Student'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _isSaving ? null : _confirmAndToggleStatus,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _student!.isActive
                          ? Colors.red.shade700
                          : Colors.green.shade700,
                      side: BorderSide(
                        color: _student!.isActive
                            ? Colors.red.shade300
                            : Colors.green.shade400,
                      ),
                    ),
                    icon: Icon(
                      _student!.isActive
                          ? Icons.pause_circle_outline_rounded
                          : Icons.check_circle_outline_rounded,
                      size: 18,
                    ),
                    label: Text(
                      _student!.isActive ? 'Set Inactive' : 'Set Active',
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Phase 6a profile details; only values that are actually set are
  /// shown, so pre-Phase-6 profiles look exactly as before.
  List<Widget> _buildProfileDetailRows() {
    final student = _student!;
    final rows = <(String, String)>[
      if (student.dateOfBirth != null)
        (
          'Date of Birth / تاریخ پیدائش',
          '${student.dateOfBirth!.day}/${student.dateOfBirth!.month}/${student.dateOfBirth!.year}'
        ),
      if ((student.gender?.trim().isNotEmpty ?? false))
        ('Gender / جنس', student.gender!.trim()),
      if ((student.guardianRelation?.trim().isNotEmpty ?? false))
        (
          'Guardian Relation / سرپرست کا رشتہ',
          student.guardianRelation!.trim()
        ),
      if ((student.guardianPhone2?.trim().isNotEmpty ?? false))
        ('Guardian Phone 2 / دوسرا نمبر', student.guardianPhone2!.trim()),
      if ((student.address?.trim().isNotEmpty ?? false))
        ('Address / پتہ', student.address!.trim()),
      if ((student.previousSchool?.trim().isNotEmpty ?? false))
        ('Previous School / سابقہ مدرسہ', student.previousSchool!.trim()),
      if ((student.bFormNumber?.trim().isNotEmpty ?? false))
        ('B-Form Number / ب فارم نمبر', student.bFormNumber!.trim()),
    ];
    if (rows.isEmpty) return const [];
    return [
      const Divider(height: 24),
      ...rows.map(
        (row) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: Text(row.$1,
                    style:
                        TextStyle(fontSize: 12, color: Colors.grey.shade600)),
              ),
              Expanded(
                flex: 3,
                child: Text(row.$2,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ),
      ),
    ];
  }

  Widget _buildInfoColumn(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
        const SizedBox(height: 2),
        Text(value,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
      ],
    );
  }

  Widget _buildQuickStatsGrid(BuildContext context, ThemeData theme) {
    double totalMarks = 0;
    double obtMarks = 0;
    for (final r in _examResults) {
      totalMarks += r.totalMarks;
      obtMarks += r.obtainedMarks;
    }
    final avgPct = totalMarks > 0 ? (obtMarks / totalMarks) * 100 : 92.5;

    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth > 600 ? 4 : 2;
        return GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: crossAxisCount,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 1.6,
          children: [
            _buildStatTile(
              title: 'Academic Avg',
              value: '${avgPct.toStringAsFixed(1)}%',
              icon: Icons.grade_rounded,
              color: Colors.purple,
            ),
            _buildStatTile(
              title: 'Attendance',
              value: '95.0%',
              icon: Icons.fact_check_rounded,
              color: Colors.teal,
            ),
            _buildStatTile(
              title: 'Hifz Status',
              value: _latestHifz != null
                  ? 'Para ${_latestHifz!.currentPara}'
                  : 'Active',
              icon: Icons.menu_book_rounded,
              color: AppColors.accent,
            ),
            _buildStatTile(
              title: 'Fee Status',
              value: _latestFeeVoucher?.status.name.toUpperCase() ?? 'PAID',
              icon: Icons.receipt_long_rounded,
              color: _latestFeeVoucher?.status.name == 'paid'
                  ? Colors.green.shade700
                  : Colors.amber.shade900,
            ),
          ],
        );
      },
    );
  }

  Widget _buildStatTile({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: color.withOpacity(0.12),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                  ),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: color),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAcademicSection(BuildContext context, ThemeData theme) {
    return Card(
      elevation: 1.5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.analytics_rounded, color: Colors.purple),
                    const SizedBox(width: 8),
                    Text(
                      'Academic & Exam Results',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                TextButton(
                  onPressed: () => context.pushNamed(RouteNames.academicResults,
                      extra: _student),
                  child: const Text('View All'),
                ),
              ],
            ),
            const Divider(height: 16),
            if (_examResults.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8.0),
                child: Text('No examination records logged for this student.'),
              )
            else
              ..._examResults.take(3).map((res) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          res.subject,
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                      ),
                      Text(
                        '${res.obtainedMarks.toInt()} / ${res.totalMarks.toInt()} (${res.grade})',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.purple,
                            fontSize: 13),
                      ),
                    ],
                  ),
                );
              }),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.insights_rounded, size: 16),
                label: const Text('Full Performance Report'),
                onPressed: () => context.pushNamed(
                  RouteNames.academicPerformance,
                  queryParameters: {'studentId': _student!.id},
                  extra: _student,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttendanceSection(BuildContext context, ThemeData theme) {
    return Card(
      elevation: 1.5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.fact_check_rounded, color: Colors.teal),
                    const SizedBox(width: 8),
                    Text(
                      'Attendance Overview / حاضری',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                TextButton(
                  onPressed: () =>
                      context.pushNamed(RouteNames.attendanceSummary),
                  child: const Text('Detailed Log'),
                ),
              ],
            ),
            const Divider(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildAttendanceMetric('Overall Rate', '95%', Colors.teal),
                _buildAttendanceMetric(
                    'Present Days', '22 Days', Colors.green.shade700),
                _buildAttendanceMetric(
                    'Absent Days', '1 Day', Colors.red.shade700),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttendanceMetric(String label, String value, Color color) {
    return Column(
      children: [
        Text(value,
            style: TextStyle(
                fontWeight: FontWeight.bold, fontSize: 16, color: color)),
        const SizedBox(height: 2),
        Text(label,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
      ],
    );
  }

  Widget _buildHifzSection(BuildContext context, ThemeData theme) {
    return Card(
      elevation: 1.5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.auto_stories_rounded,
                        color: AppColors.accent),
                    const SizedBox(width: 8),
                    Text(
                      'Hifz Memorization Tracker / حفظ',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                TextButton(
                  onPressed: () => context.pushNamed(RouteNames.hifzProgress),
                  child: const Text('Progress Log'),
                ),
              ],
            ),
            const Divider(height: 16),
            if (_latestHifz != null) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Sabaq: ${_latestHifz!.sabaq}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 13)),
                  Text('Para: ${_latestHifz!.currentPara}',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.accent)),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                  'Sabqi: ${_latestHifz!.sabqi} • Manzil: ${_latestHifz!.manzil}',
                  style: TextStyle(color: Colors.grey.shade700, fontSize: 12)),
              const SizedBox(height: 4),
              Text('Grade: ${_latestHifz!.grade.name.toUpperCase()}',
                  style: TextStyle(
                      color: Colors.green.shade700,
                      fontWeight: FontWeight.bold,
                      fontSize: 12)),
            ] else
              const Text(
                  'Hifz records will appear here as soon as logged by Ustad.'),
          ],
        ),
      ),
    );
  }

  Widget _buildDiarySection(BuildContext context, ThemeData theme) {
    return Card(
      elevation: 1.5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      const Icon(Icons.edit_note_rounded, color: Colors.indigo),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Daily Diary & Homework / روزنامچہ',
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => context.pushNamed(RouteNames.studentDiary,
                      extra: _student),
                  child: const Text('Open Diary'),
                ),
              ],
            ),
            const Divider(height: 16),
            if (_diaryEntries.isEmpty)
              const Text('No homework assigned for today. All caught up!')
            else
              ..._diaryEntries.take(2).map((d) {
                return Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.indigo.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.indigo.shade100),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${d.subject} (${d.teacherName})',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 12)),
                      const SizedBox(height: 2),
                      Text('HW: ${d.homework}',
                          style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _buildTimetableSection(BuildContext context, ThemeData theme) {
    return Card(
      elevation: 1.5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.schedule_rounded, color: Colors.blue),
                    const SizedBox(width: 8),
                    Text(
                      'Class Timetable / اوقات کار',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                TextButton(
                  onPressed: () =>
                      context.pushNamed(RouteNames.timetableSchedule),
                  child: const Text('Schedule'),
                ),
              ],
            ),
            const Divider(height: 16),
            if (_classSchedule.isEmpty)
              const Text('Timetable for this department will be posted here.')
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _classSchedule.take(3).map((item) {
                  return Chip(
                    avatar: const Icon(Icons.access_time_rounded, size: 14),
                    label: Text(
                        '${item.subject}: ${item.startTime}-${item.endTime}',
                        style: const TextStyle(fontSize: 11)),
                    backgroundColor: Colors.blue.shade50,
                  );
                }).toList(),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFinanceSection(BuildContext context, ThemeData theme) {
    return Card(
      elevation: 1.5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.receipt_long_rounded,
                        color: Colors.green.shade700),
                    const SizedBox(width: 8),
                    Text(
                      'Fee Status & Vouchers / فیس',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                TextButton(
                  onPressed: () => context.pushNamed(RouteNames.feeVouchers),
                  child: const Text('Vouchers'),
                ),
              ],
            ),
            const Divider(height: 16),
            if (_latestFeeVoucher != null) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Voucher #: ${_latestFeeVoucher!.id.toUpperCase()}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 13)),
                  Text(
                    'PKR ${_latestFeeVoucher!.totalAmount.toInt()}',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Colors.green.shade800),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Status: ${_latestFeeVoucher!.status.name.toUpperCase()} • Due: ${_latestFeeVoucher!.dueDate.day}/${_latestFeeVoucher!.dueDate.month}/${_latestFeeVoucher!.dueDate.year}',
                style: TextStyle(
                  color: _latestFeeVoucher!.status.name == 'paid'
                      ? Colors.green.shade700
                      : Colors.amber.shade900,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ] else
              const Text('No pending dues recorded.'),
          ],
        ),
      ),
    );
  }

  Widget _buildNoticesSection(BuildContext context, ThemeData theme) {
    return Card(
      elevation: 1.5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.campaign_rounded, color: Colors.orange),
                    const SizedBox(width: 8),
                    Text(
                      'Relevant Notices / اعلانات',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                TextButton(
                  onPressed: () => context.pushNamed(RouteNames.notices),
                  child: const Text('Notice Board'),
                ),
              ],
            ),
            const Divider(height: 16),
            if (_relevantNotices.isEmpty)
              const Text('No recent announcements.')
            else
              ..._relevantNotices.take(2).map((n) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6.0),
                  child: Row(
                    children: [
                      const Icon(Icons.fiber_manual_record,
                          size: 8, color: Colors.orange),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          n.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontWeight: FontWeight.w500, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _EditStudentDialog extends StatefulWidget {
  final StudentModel student;

  const _EditStudentDialog({required this.student});

  @override
  State<_EditStudentDialog> createState() => _EditStudentDialogState();
}

class _EditStudentDialogState extends State<_EditStudentDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _fatherCtrl;
  late final TextEditingController _rollCtrl;
  late final TextEditingController _deptCtrl;
  late final TextEditingController _phoneCtrl;
  // Phase 6a optional profile fields.
  late final TextEditingController _guardianRelationCtrl;
  late final TextEditingController _phone2Ctrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _previousSchoolCtrl;
  late final TextEditingController _bFormCtrl;
  late bool _isHifz;
  late bool _isActive;
  DateTime? _dateOfBirth;
  String? _gender;

  /// Null until the picker reports (see admission form).
  bool? _classesAvailable;
  ClassSectionSelection? _classSelection;

  @override
  void initState() {
    super.initState();
    final student = widget.student;
    _nameCtrl = TextEditingController(text: student.fullName);
    _fatherCtrl = TextEditingController(text: student.fatherName);
    _rollCtrl = TextEditingController(text: student.rollNumber);
    _deptCtrl = TextEditingController(text: student.gradeOrDepartment);
    _phoneCtrl = TextEditingController(text: student.guardianPhone);
    _guardianRelationCtrl =
        TextEditingController(text: student.guardianRelation ?? '');
    _phone2Ctrl = TextEditingController(text: student.guardianPhone2 ?? '');
    _addressCtrl = TextEditingController(text: student.address ?? '');
    _previousSchoolCtrl =
        TextEditingController(text: student.previousSchool ?? '');
    _bFormCtrl = TextEditingController(text: student.bFormNumber ?? '');
    _isHifz = student.isHifzStudent;
    _isActive = student.isActive;
    _dateOfBirth = student.dateOfBirth;
    _gender = student.gender;
    if (student.classId != null) {
      _classSelection = ClassSectionSelection(
        classId: student.classId,
        sectionId: student.sectionId,
        className: student.gradeOrDepartment,
      );
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _fatherCtrl.dispose();
    _rollCtrl.dispose();
    _deptCtrl.dispose();
    _phoneCtrl.dispose();
    _guardianRelationCtrl.dispose();
    _phone2Ctrl.dispose();
    _addressCtrl.dispose();
    _previousSchoolCtrl.dispose();
    _bFormCtrl.dispose();
    super.dispose();
  }

  String? _optionalText(TextEditingController controller) {
    final text = controller.text.trim();
    return text.isEmpty ? null : text;
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final className = _classSelection?.className?.trim() ?? '';
    final dept = className.isNotEmpty ? className : _deptCtrl.text.trim();
    if (dept.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please select a class or enter the department. / '
            'براہ کرم کلاس منتخب کریں یا شعبہ درج کریں۔',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    final resolvedHifz =
        _isHifz || dept.toLowerCase().contains('hifz') || dept.contains('حفظ');
    Navigator.of(context).pop(
      StudentModel(
        id: widget.student.id,
        rollNumber: _rollCtrl.text.trim(),
        fullName: _nameCtrl.text.trim(),
        fatherName: _fatherCtrl.text.trim(),
        gradeOrDepartment: dept,
        isHifzStudent: resolvedHifz,
        guardianPhone: _phoneCtrl.text.trim(),
        admissionDate: widget.student.admissionDate,
        isActive: _isActive,
        classId: _classSelection?.classId,
        sectionId: _classSelection?.sectionId,
        dateOfBirth: _dateOfBirth,
        gender: _gender,
        address: _optionalText(_addressCtrl),
        guardianRelation: _optionalText(_guardianRelationCtrl),
        guardianPhone2: _optionalText(_phone2Ctrl),
        previousSchool: _optionalText(_previousSchoolCtrl),
        bFormNumber: _optionalText(_bFormCtrl),
        photoPath: widget.student.photoPath,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit Student / طالب علم میں ترمیم'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(labelText: 'Full Name'),
                  validator: (v) =>
                      requiredFieldValidator(v, label: 'Full Name'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _fatherCtrl,
                  decoration: const InputDecoration(labelText: 'Father Name'),
                  validator: (v) =>
                      requiredFieldValidator(v, label: 'Father Name'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _rollCtrl,
                  decoration: const InputDecoration(labelText: 'Roll Number'),
                  validator: (v) =>
                      requiredFieldValidator(v, label: 'Roll Number'),
                ),
                const SizedBox(height: 12),
                // Phase 6a class/section pickers; free-text department
                // remains the fallback when structure is not set up.
                ClassSectionPicker(
                  initialClassId: widget.student.classId,
                  initialSectionId: widget.student.sectionId,
                  showSetupNote: true,
                  onAvailabilityChanged: (available) {
                    if (mounted && _classesAvailable != available) {
                      setState(() => _classesAvailable = available);
                    }
                  },
                  onChanged: (selection) {
                    setState(() {
                      _classSelection = selection;
                      final className = selection?.className ?? '';
                      if (className.toLowerCase().contains('hifz') ||
                          className.contains('حفظ')) {
                        _isHifz = true;
                      }
                    });
                  },
                ),
                if (_classesAvailable == false ||
                    (_classesAvailable == true &&
                        _classSelection?.classId == null)) ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _deptCtrl,
                    decoration: InputDecoration(
                      labelText: _classesAvailable == true
                          ? 'Department (optional if class selected)'
                          : 'Department / Grade',
                    ),
                    onChanged: (val) {
                      final lower = val.trim().toLowerCase();
                      if ((lower.contains('hifz') || val.contains('حفظ')) &&
                          !_isHifz) {
                        setState(() {
                          _isHifz = true;
                        });
                      }
                    },
                    validator: _classesAvailable == true
                        ? null
                        : (v) => requiredFieldValidator(v, label: 'Department'),
                  ),
                ],
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phoneCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Guardian Phone'),
                  validator: (v) => pakistaniPhoneValidator(v),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Enrolled in Hifz Department'),
                  value: _isHifz,
                  onChanged: (val) {
                    setState(() {
                      _isHifz = val;
                      if (val && _deptCtrl.text.trim().isEmpty) {
                        _deptCtrl.text = 'Hifz';
                      }
                    });
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Active Student Status'),
                  value: _isActive,
                  onChanged: (val) {
                    setState(() {
                      _isActive = val;
                    });
                  },
                ),
                const Divider(height: 24),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'More Details (optional) / مزید تفصیلات',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  value: _gender,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Gender / جنس',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Not set / مقرر نہیں'),
                    ),
                    DropdownMenuItem<String?>(
                      value: 'Male',
                      child: Text('Male / لڑکا'),
                    ),
                    DropdownMenuItem<String?>(
                      value: 'Female',
                      child: Text('Female / لڑکی'),
                    ),
                  ],
                  onChanged: (value) => setState(() => _gender = value),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.cake_rounded),
                    label: Text(
                      _dateOfBirth == null
                          ? 'Date of Birth / تاریخ پیدائش'
                          : '${_dateOfBirth!.day}/${_dateOfBirth!.month}/${_dateOfBirth!.year}',
                    ),
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _dateOfBirth ??
                            DateTime.now()
                                .subtract(const Duration(days: 365 * 8)),
                        firstDate: DateTime(1990),
                        lastDate: DateTime.now(),
                      );
                      if (picked != null) {
                        setState(() => _dateOfBirth = picked);
                      }
                    },
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _guardianRelationCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Guardian Relation / سرپرست کا رشتہ'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phone2Ctrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                      labelText: 'Guardian Phone 2 / دوسرا نمبر'),
                  validator: (v) => pakistaniPhoneValidator(v, required: false),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _addressCtrl,
                  decoration: const InputDecoration(labelText: 'Address / پتہ'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _previousSchoolCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Previous School / سابقہ مدرسہ'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _bFormCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'B-Form Number / ب فارم نمبر'),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: const Text('Cancel'),
        ),
        ElevatedButton.icon(
          icon: const Icon(Icons.save_rounded),
          label: const Text('Save Changes'),
          onPressed: _save,
        ),
      ],
    );
  }
}
