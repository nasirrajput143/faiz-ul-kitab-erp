import 'package:flutter/material.dart';
import 'package:faiz_ul_kitab/core/errors/setup_errors.dart';
import 'package:faiz_ul_kitab/features/structure_management/data/datasources/structure_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/structure_management/domain/entities/structure.dart';

/// The user's class/section choice. Null selection (or null ids)
/// means "no class chosen" / "all classes" depending on context.
class ClassSectionSelection {
  final String? classId;
  final String? sectionId;
  final String? className;
  final String? sectionName;

  const ClassSectionSelection({
    this.classId,
    this.sectionId,
    this.className,
    this.sectionName,
  });
}

/// Class + section dropdowns backed by the Phase 6a structure tables.
///
/// Graceful degradation: when supabase/phase6a_structure.sql has not
/// run yet, or no classes exist, the picker reports
/// `onAvailabilityChanged(false)` and renders nothing (plus an Urdu
/// setup note when [showSetupNote] is set) so the host can fall back
/// to the old free-text grade field / hide the filter. Existing flows
/// never break because structure is missing.
class ClassSectionPicker extends StatefulWidget {
  final String? initialClassId;
  final String? initialSectionId;
  final ValueChanged<ClassSectionSelection?> onChanged;

  /// Called once loading finishes: true when classes are available to
  /// pick from, false when setup is pending or no classes exist.
  final ValueChanged<bool>? onAvailabilityChanged;

  /// Label for the "none" choice, e.g. 'No Class / کلاس نہیں' on a
  /// form or 'All Classes / تمام کلاسز' on a filter. Null hides the
  /// none choice (a class must be chosen).
  final String? noneLabel;

  final bool showSetupNote;

  /// Injectable for tests; defaults to the real datasource.
  final StructureRemoteDataSource? dataSource;

  const ClassSectionPicker({
    super.key,
    this.initialClassId,
    this.initialSectionId,
    required this.onChanged,
    this.onAvailabilityChanged,
    this.noneLabel = 'No Class / کلاس نہیں',
    this.showSetupNote = false,
    this.dataSource,
  });

  @override
  State<ClassSectionPicker> createState() => _ClassSectionPickerState();
}

class _ClassSectionPickerState extends State<ClassSectionPicker> {
  late final StructureRemoteDataSource _dataSource =
      widget.dataSource ?? StructureRemoteDataSourceImpl();

  bool _loading = true;
  bool _setupMissing = false;
  StructureSnapshot _snapshot = const StructureSnapshot();
  String? _classId;
  String? _sectionId;

  @override
  void initState() {
    super.initState();
    _classId = widget.initialClassId;
    _sectionId = widget.initialSectionId;
    _load();
  }

  Future<void> _load() async {
    try {
      final snapshot = await _dataSource.loadStructure();
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        _loading = false;
        // Drop stale ids that no longer exist.
        if (_snapshot.classById(_classId) == null) {
          _classId = null;
          _sectionId = null;
        } else if (_snapshot.sectionById(_sectionId)?.classId != _classId) {
          _sectionId = null;
        }
      });
      widget.onAvailabilityChanged?.call(snapshot.classes.isNotEmpty);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _setupMissing = e is Phase6SetupException;
      });
      widget.onAvailabilityChanged?.call(false);
    }
  }

  void _emit() {
    if (_classId == null) {
      widget.onChanged(null);
      return;
    }
    widget.onChanged(ClassSectionSelection(
      classId: _classId,
      sectionId: _sectionId,
      className: _snapshot.classById(_classId)?.name,
      sectionName: _snapshot.sectionById(_sectionId)?.name,
    ));
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 10),
            Text('Loading classes... / کلاسز لوڈ ہو رہی ہیں'),
          ],
        ),
      );
    }

    if (_snapshot.classes.isEmpty) {
      if (widget.showSetupNote && _setupMissing) {
        return const Padding(
          padding: EdgeInsets.only(bottom: 4),
          child: Text(
            phase6aSetupUrdu,
            style: TextStyle(fontSize: 12, color: Colors.orange),
          ),
        );
      }
      return const SizedBox.shrink();
    }

    final sections = _snapshot.sectionsForClass(_classId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String?>(
          value: _classId,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Class / کلاس',
            border: OutlineInputBorder(),
          ),
          items: [
            if (widget.noneLabel != null)
              DropdownMenuItem<String?>(
                value: null,
                child: Text(widget.noneLabel!),
              ),
            ..._snapshot.classes.map(
              (c) => DropdownMenuItem<String?>(
                value: c.id,
                child: Text(c.name, overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
          onChanged: (value) {
            setState(() {
              _classId = value;
              _sectionId = null;
            });
            _emit();
          },
        ),
        if (_classId != null && sections.isNotEmpty) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<String?>(
            value: _sectionId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Section / سیکشن',
              border: OutlineInputBorder(),
            ),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('No Section / سیکشن نہیں'),
              ),
              ...sections.map(
                (s) => DropdownMenuItem<String?>(
                  value: s.id,
                  child: Text(s.name, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
            onChanged: (value) {
              setState(() => _sectionId = value);
              _emit();
            },
          ),
        ],
      ],
    );
  }
}
