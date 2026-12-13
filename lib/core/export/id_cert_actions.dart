import 'package:flutter/material.dart';
import 'package:faiz_ul_kitab/core/export/certificate_pdf.dart';
import 'package:faiz_ul_kitab/core/export/export_helpers.dart';
import 'package:faiz_ul_kitab/core/export/id_card_pdf.dart';
import 'package:faiz_ul_kitab/core/export/sanad_pdf.dart';
import 'package:faiz_ul_kitab/core/photos/photo_service.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/student_management/data/models/student_model.dart';
import 'package:faiz_ul_kitab/features/student_management/domain/entities/student.dart';
import 'package:faiz_ul_kitab/features/structure_management/data/datasources/structure_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/structure_management/domain/entities/structure.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/datasources/teacher_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/teacher_management/domain/entities/teacher.dart';

/// Phase 6c ID-card + certificate UI actions/dialogs, shared by the
/// students/teachers lists, profiles and the drawer. PDFs work with
/// no new SQL; photos are embedded when photo_path exists and the
/// download succeeds, otherwise initials are drawn.

final PhotoService _photoService = PhotoService();

Future<IdCardData> _studentCard(Student student, {String? sectionName}) async {
  final classLine = [
    if (student.gradeOrDepartment.trim().isNotEmpty)
      student.gradeOrDepartment.trim(),
    if (sectionName != null && sectionName.trim().isNotEmpty)
      'Section ${sectionName.trim()}',
  ].join(' • ');
  return IdCardData(
    name: student.fullName,
    idNumber: student.rollNumber,
    idLabel: 'Roll No',
    line1: classLine,
    line2: student.fatherName.trim().isEmpty
        ? ''
        : 'Father: ${student.fatherName.trim()}',
    phone: student.guardianPhone,
    phoneLabel: 'Guardian',
    badge: 'STUDENT',
    photoBytes: await _photoService.downloadPhotoBytes(student.photoPath),
  );
}

Future<IdCardData> _teacherCard(Teacher teacher) async {
  return IdCardData(
    name: teacher.name,
    idNumber: teacher.employeeId,
    idLabel: 'Employee ID',
    line1: teacher.designation,
    line2: teacher.department,
    phone: teacher.phone,
    phoneLabel: 'Phone',
    badge: 'TEACHER',
    photoBytes: await _photoService.downloadPhotoBytes(teacher.photoPath),
  );
}

Future<void> _printOrShareCards(
  BuildContext context,
  List<IdCardData> cards, {
  required bool share,
  required String label,
}) async {
  if (cards.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No cards to print / کوئی کارڈ نہیں')),
    );
    return;
  }
  try {
    final institution = await loadInstitutionSettingsForExport();
    final bytes = await buildIdCardsPdf(cards, institution);
    if (!context.mounted) return;
    if (share) {
      await sharePdf(bytes, 'id_cards.pdf');
    } else {
      await printPdf(bytes, label);
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('ID cards failed: $e'), backgroundColor: Colors.red),
      );
    }
  }
}

/// Single student ID card (profile entry point).
Future<void> printStudentIdCard(BuildContext context, Student student,
    {bool share = false, String? sectionName}) async {
  final card = await _studentCard(student, sectionName: sectionName);
  if (!context.mounted) return;
  await _printOrShareCards(context, [card],
      share: share, label: 'ID Card ${student.rollNumber}');
}

/// Single teacher ID card (profile entry point).
Future<void> printTeacherIdCard(BuildContext context, Teacher teacher,
    {bool share = false}) async {
  final card = await _teacherCard(teacher);
  if (!context.mounted) return;
  await _printOrShareCards(context, [card],
      share: share, label: 'ID Card ${teacher.employeeId}');
}

/// Bulk student ID cards dialog: pick class (and section when
/// structure data exists), then print/share the sheet.
Future<void> showBulkStudentIdCardsDialog(BuildContext context) async {
  await showDialog<void>(
    context: context,
    builder: (_) => const _BulkStudentIdCardsDialog(),
  );
}

/// Bulk teacher ID cards: all active teachers.
Future<void> printAllTeacherIdCards(BuildContext context,
    {bool share = false}) async {
  try {
    final teachers = await TeacherRemoteDataSourceImpl().getTeachers();
    final active = teachers
        .where((t) => t.status.toLowerCase().trim() == 'active')
        .toList();
    final cards = [for (final t in active) await _teacherCard(t)];
    if (!context.mounted) return;
    await _printOrShareCards(context, cards,
        share: share, label: 'Teacher ID Cards');
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('ID cards failed: $e'), backgroundColor: Colors.red),
      );
    }
  }
}

/// Certificate dialog (leaving/character/merit) with editable fields.
/// [initialStudent] preselects the student (profile entry point).
Future<void> showCertificateDialog(BuildContext context,
    {Student? initialStudent}) async {
  await showDialog<void>(
    context: context,
    builder: (_) => _CertificateDialog(initialStudent: initialStudent),
  );
}

/// Print/share a Hifz sanad.
Future<void> printSanad(BuildContext context, SanadData data,
    {bool share = false}) async {
  try {
    final institution = await loadInstitutionSettingsForExport();
    final bytes = await buildSanadPdf(data, institution);
    if (!context.mounted) return;
    if (share) {
      await sharePdf(bytes, 'sanad_${data.rollNumber}.pdf');
    } else {
      await printPdf(bytes, 'Hifz Sanad ${data.rollNumber}');
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Sanad failed: $e'), backgroundColor: Colors.red),
      );
    }
  }
}

// ---------------------------------------------------------------------------

class _BulkStudentIdCardsDialog extends StatefulWidget {
  const _BulkStudentIdCardsDialog();

  @override
  State<_BulkStudentIdCardsDialog> createState() =>
      _BulkStudentIdCardsDialogState();
}

class _BulkStudentIdCardsDialogState extends State<_BulkStudentIdCardsDialog> {
  bool _isLoading = true;
  bool _isPrinting = false;
  String? _error;
  List<StudentModel> _students = const [];
  StructureSnapshot? _structure;
  String _selectedClass = 'ALL';
  String _selectedSection = 'ALL';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final students = await StudentRemoteDataSourceImpl().getStudents();
      StructureSnapshot? structure;
      try {
        structure = await StructureRemoteDataSourceImpl().loadStructure();
      } catch (_) {
        structure = null; // pre-6a: grade-text classes only
      }
      if (!mounted) return;
      setState(() {
        _students = students.where((s) => s.isActive).toList();
        _structure = structure;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  List<String> get _classNames {
    final names = <String>{};
    for (final c in _structure?.classes ?? const <SchoolClass>[]) {
      names.add(c.name);
    }
    for (final s in _students) {
      if (s.gradeOrDepartment.trim().isNotEmpty) {
        names.add(s.gradeOrDepartment.trim());
      }
    }
    return names.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  }

  List<ClassSection> get _sectionsForClass {
    final structure = _structure;
    if (structure == null || _selectedClass == 'ALL') return const [];
    SchoolClass? schoolClass;
    for (final c in structure.classes) {
      if (c.name == _selectedClass) schoolClass = c;
    }
    if (schoolClass == null) return const [];
    return structure.sectionsForClass(schoolClass.id);
  }

  List<StudentModel> get _filtered {
    return _students.where((s) {
      if (_selectedClass != 'ALL') {
        final className = _structure?.classById(s.classId)?.name ??
            s.gradeOrDepartment.trim();
        if (className != _selectedClass) return false;
      }
      if (_selectedSection != 'ALL') {
        final sectionName = _structure?.sectionById(s.sectionId)?.name;
        if (sectionName != _selectedSection) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) =>
          a.rollNumber.toLowerCase().compareTo(b.rollNumber.toLowerCase()));
  }

  Future<void> _print(bool share) async {
    setState(() => _isPrinting = true);
    try {
      final cards = [
        for (final s in _filtered)
          await _studentCard(s,
              sectionName: _structure?.sectionById(s.sectionId)?.name),
      ];
      if (!mounted) return;
      await _printOrShareCards(context, cards,
          share: share, label: 'Student ID Cards');
    } finally {
      if (mounted) setState(() => _isPrinting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sections = _sectionsForClass;
    return AlertDialog(
      title: const Text('Student ID Cards / شناختی کارڈ'),
      content: _isLoading
          ? const SizedBox(
              height: 80,
              child: Center(child: CircularProgressIndicator()),
            )
          : _error != null
              ? Text(_error!, style: const TextStyle(color: Colors.red))
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DropdownButtonFormField<String>(
                      value: _selectedClass,
                      decoration:
                          const InputDecoration(labelText: 'Class / کلاس'),
                      items: [
                        const DropdownMenuItem(
                            value: 'ALL', child: Text('All Classes')),
                        for (final name in _classNames)
                          DropdownMenuItem(value: name, child: Text(name)),
                      ],
                      onChanged: (value) {
                        setState(() {
                          _selectedClass = value ?? 'ALL';
                          _selectedSection = 'ALL';
                        });
                      },
                    ),
                    if (sections.isNotEmpty)
                      DropdownButtonFormField<String>(
                        value: _selectedSection,
                        decoration:
                            const InputDecoration(labelText: 'Section / سیکشن'),
                        items: [
                          const DropdownMenuItem(
                              value: 'ALL', child: Text('All Sections')),
                          for (final section in sections)
                            DropdownMenuItem(
                                value: section.name, child: Text(section.name)),
                        ],
                        onChanged: (value) =>
                            setState(() => _selectedSection = value ?? 'ALL'),
                      ),
                    const SizedBox(height: 12),
                    Text('${_filtered.length} students / طلباء',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        OutlinedButton.icon(
          onPressed: _isLoading || _isPrinting ? null : () => _print(true),
          icon: const Icon(Icons.share_rounded),
          label: const Text('Share'),
        ),
        ElevatedButton.icon(
          onPressed: _isLoading || _isPrinting ? null : () => _print(false),
          icon: const Icon(Icons.print_rounded),
          label: const Text('Print'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------

class _CertificateDialog extends StatefulWidget {
  final Student? initialStudent;

  const _CertificateDialog({this.initialStudent});

  @override
  State<_CertificateDialog> createState() => _CertificateDialogState();
}

class _CertificateDialogState extends State<_CertificateDialog> {
  bool _isLoading = true;
  bool _isPrinting = false;
  List<StudentModel> _students = const [];
  Student? _selected;
  CertificateType _type = CertificateType.leaving;
  DateTime _issueDate = DateTime.now();
  final TextEditingController _certNumber = TextEditingController();
  final TextEditingController _body = TextEditingController();
  final TextEditingController _detail1 = TextEditingController();
  final TextEditingController _detail2 = TextEditingController();
  bool _bodyEdited = false;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialStudent;
    _load();
  }

  @override
  void dispose() {
    _certNumber.dispose();
    _body.dispose();
    _detail1.dispose();
    _detail2.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final students = await StudentRemoteDataSourceImpl().getStudents();
      if (!mounted) return;
      setState(() {
        _students = students;
        _selected ??= students.isEmpty ? null : students.first;
        _isLoading = false;
        _refreshDefaults();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _refreshDefaults();
      });
    }
  }

  CertificateData _data() {
    final student = _selected;
    final details = <String, String>{};
    switch (_type) {
      case CertificateType.leaving:
        if (_detail1.text.trim().isNotEmpty) {
          details['Admission Date'] = _detail1.text.trim();
        }
        if (_detail2.text.trim().isNotEmpty) {
          details['Leaving Date'] = _detail2.text.trim();
        }
      case CertificateType.character:
        if (_detail1.text.trim().isNotEmpty) {
          details['Conduct'] = _detail1.text.trim();
        }
      case CertificateType.merit:
        if (_detail1.text.trim().isNotEmpty) {
          details['Examination'] = _detail1.text.trim();
        }
        if (_detail2.text.trim().isNotEmpty) {
          details['Position'] = _detail2.text.trim();
        }
    }
    return CertificateData(
      type: _type,
      studentName: student?.fullName ?? '',
      fatherName: student?.fatherName ?? '',
      rollNumber: student?.rollNumber ?? '',
      className: student?.gradeOrDepartment ?? '',
      certificateNumber: _certNumber.text.trim(),
      issueDate: _issueDate,
      bodyText: _body.text.trim(),
      details: details,
    );
  }

  void _refreshDefaults() {
    final student = _selected;
    _certNumber.text = suggestCertificateNumber(
      type: _type,
      rollNumber: student?.rollNumber ?? '',
      issueDate: _issueDate,
    );
    if (!_bodyEdited) {
      _body.text = defaultCertificateBody(_type, _data());
    }
    if (_type == CertificateType.leaving && student != null) {
      _detail1.text =
          '${student.admissionDate.year}-${student.admissionDate.month.toString().padLeft(2, '0')}-${student.admissionDate.day.toString().padLeft(2, '0')}';
    }
  }

  Future<void> _print(bool share) async {
    if (_selected == null) return;
    setState(() => _isPrinting = true);
    try {
      final institution = await loadInstitutionSettingsForExport();
      final bytes = await buildCertificatePdf(_data(), institution);
      if (!mounted) return;
      if (share) {
        await sharePdf(bytes, 'certificate_${_selected!.rollNumber}.pdf');
      } else {
        await printPdf(bytes, _type.title);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Certificate failed: $e'),
              backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isPrinting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Certificates / اسناد'),
      content: _isLoading
          ? const SizedBox(
              height: 80,
              child: Center(child: CircularProgressIndicator()),
            )
          : SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<CertificateType>(
                    value: _type,
                    decoration: const InputDecoration(
                        labelText: 'Certificate Type / قسم'),
                    items: const [
                      DropdownMenuItem(
                        value: CertificateType.leaving,
                        child: Text('Leaving / رخصت'),
                      ),
                      DropdownMenuItem(
                        value: CertificateType.character,
                        child: Text('Character / حسن اخلاق'),
                      ),
                      DropdownMenuItem(
                        value: CertificateType.merit,
                        child: Text('Merit / امتیاز'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() {
                        _type = value;
                        _bodyEdited = false;
                        _detail1.clear();
                        _detail2.clear();
                        _refreshDefaults();
                      });
                    },
                  ),
                  if (_students.isNotEmpty)
                    DropdownButtonFormField<StudentModel>(
                      value: _students
                          .where((s) => s.id == _selected?.id)
                          .firstOrNull,
                      decoration: const InputDecoration(
                          labelText: 'Student / طالب علم'),
                      items: [
                        for (final s in _students)
                          DropdownMenuItem(
                            value: s,
                            child: Text('${s.fullName} (${s.rollNumber})'),
                          ),
                      ],
                      onChanged: (value) {
                        setState(() {
                          _selected = value;
                          _bodyEdited = false;
                          _refreshDefaults();
                        });
                      },
                    )
                  else if (_selected != null)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(_selected!.fullName),
                      subtitle: Text('Roll ${_selected!.rollNumber}'),
                    ),
                  TextFormField(
                    controller: _certNumber,
                    decoration: const InputDecoration(
                        labelText: 'Certificate Number / سند نمبر'),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                            'Issue Date: ${_issueDate.year}-${_issueDate.month.toString().padLeft(2, '0')}-${_issueDate.day.toString().padLeft(2, '0')}'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _issueDate,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2100),
                          );
                          if (picked != null) {
                            setState(() {
                              _issueDate = picked;
                              _refreshDefaults();
                            });
                          }
                        },
                        icon:
                            const Icon(Icons.calendar_today_rounded, size: 16),
                        label: const Text('Change'),
                      ),
                    ],
                  ),
                  TextFormField(
                    controller: _detail1,
                    decoration: InputDecoration(
                      labelText: switch (_type) {
                        CertificateType.leaving => 'Admission Date',
                        CertificateType.character =>
                          'Conduct / اخلاق (e.g. Excellent)',
                        CertificateType.merit =>
                          'Examination / امتحان (e.g. Annual 1447)',
                      },
                    ),
                  ),
                  if (_type != CertificateType.character)
                    TextFormField(
                      controller: _detail2,
                      decoration: InputDecoration(
                        labelText: _type == CertificateType.leaving
                            ? 'Leaving Date'
                            : 'Position / پوزیشن (e.g. 1st, 95%)',
                      ),
                    ),
                  TextFormField(
                    controller: _body,
                    maxLines: 4,
                    decoration: const InputDecoration(
                        labelText: 'Certificate Text / متن'),
                    onChanged: (_) => _bodyEdited = true,
                  ),
                ],
              ),
            ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        OutlinedButton.icon(
          onPressed: _isLoading || _isPrinting || _selected == null
              ? null
              : () => _print(true),
          icon: const Icon(Icons.share_rounded),
          label: const Text('Share'),
        ),
        ElevatedButton.icon(
          onPressed: _isLoading || _isPrinting || _selected == null
              ? null
              : () => _print(false),
          icon: const Icon(Icons.print_rounded),
          label: const Text('Print'),
        ),
      ],
    );
  }
}
