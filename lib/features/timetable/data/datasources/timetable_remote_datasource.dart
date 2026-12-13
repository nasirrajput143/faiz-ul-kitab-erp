import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/timetable/data/models/timetable_model.dart';

abstract class TimetableRemoteDataSource {
  Future<List<TimetableModel>> getTimetableForDepartment(String department);
  Future<List<TimetableModel>> getTimetableForTeacher(String teacherName);
  Future<List<TimetableModel>> getAllTimetableEntries();
  Future<void> addTimetableEntry(TimetableModel entry);
}

class TimetableRemoteDataSourceImpl implements TimetableRemoteDataSource {
  final SupabaseClientService? supabaseService;

  final List<TimetableModel> _localMockTimetable = const [
    TimetableModel(
      id: 'tt-1',
      department: 'Hifz-ul-Quran (Class 5A)',
      dayOfWeek: 'Monday',
      periodName: 'Period 1',
      startTime: '08:00 AM',
      endTime: '09:30 AM',
      subject: 'Sabaq Daur (New Lesson)',
      teacherName: 'Qari Tariq Ali',
      roomNumber: 'Hifz Hall A',
    ),
    TimetableModel(
      id: 'tt-2',
      department: 'Hifz-ul-Quran (Class 5A)',
      dayOfWeek: 'Monday',
      periodName: 'Period 2',
      startTime: '09:45 AM',
      endTime: '11:00 AM',
      subject: 'Sabqi Revision',
      teacherName: 'Qari Tariq Ali',
      roomNumber: 'Hifz Hall A',
    ),
    TimetableModel(
      id: 'tt-3',
      department: 'Hifz-ul-Quran (Class 5A)',
      dayOfWeek: 'Monday',
      periodName: 'Period 3',
      startTime: '11:30 AM',
      endTime: '01:00 PM',
      subject: 'Manzil & Tajweed Practice',
      teacherName: 'Qari Tariq Ali',
      roomNumber: 'Hifz Hall A',
    ),
    TimetableModel(
      id: 'tt-4',
      department: 'Dars-e-Nizami (Class 6B)',
      dayOfWeek: 'Monday',
      periodName: 'Period 1',
      startTime: '08:00 AM',
      endTime: '09:00 AM',
      subject: 'Arabic Grammar (Nahw)',
      teacherName: 'Maulana Ghani Ahmad',
      roomNumber: 'Room 201',
    ),
  ];

  TimetableRemoteDataSourceImpl({this.supabaseService});

  @override
  Future<List<TimetableModel>> getTimetableForDepartment(String department) async {
    if (supabaseService != null && supabaseService!.isInitialized) {
      try {
        final data = await supabaseService!.client
            .from('timetable_entries')
            .select()
            .ilike('department', '%$department%');

        final list = (data as List).map((json) => TimetableModel.fromJson(json)).toList();
        if (list.isNotEmpty) return list;
      } catch (_) {}
    }

    return _localMockTimetable.where((t) => t.department.toLowerCase().contains(department.toLowerCase())).toList();
  }

  @override
  Future<List<TimetableModel>> getTimetableForTeacher(String teacherName) async {
    if (supabaseService != null && supabaseService!.isInitialized) {
      try {
        final data = await supabaseService!.client
            .from('timetable_entries')
            .select()
            .ilike('teacher_name', '%$teacherName%');

        final list = (data as List).map((json) => TimetableModel.fromJson(json)).toList();
        if (list.isNotEmpty) return list;
      } catch (_) {}
    }

    return _localMockTimetable.where((t) => t.teacherName.toLowerCase().contains(teacherName.toLowerCase())).toList();
  }

  @override
  Future<List<TimetableModel>> getAllTimetableEntries() async {
    if (supabaseService != null && supabaseService!.isInitialized) {
      try {
        final data = await supabaseService!.client.from('timetable_entries').select();
        final list = (data as List).map((json) => TimetableModel.fromJson(json)).toList();
        if (list.isNotEmpty) return list;
      } catch (_) {}
    }

    return List.from(_localMockTimetable);
  }

  @override
  Future<void> addTimetableEntry(TimetableModel entry) async {
    if (supabaseService != null && supabaseService!.isInitialized) {
      try {
        await supabaseService!.client.from('timetable_entries').insert(entry.toJson());
        return;
      } catch (_) {}
    }

    _localMockTimetable.add(entry);
  }
}
