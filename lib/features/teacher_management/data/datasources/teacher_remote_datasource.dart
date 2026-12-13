import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/models/teacher_model.dart';

abstract class TeacherRemoteDataSource {
  Future<List<TeacherModel>> getTeachers();
  Future<TeacherModel?> getTeacherByUserId(String userId);
  Future<TeacherModel?> getTeacherByEmail(String email);
  Future<void> addTeacher(TeacherModel teacher);
  Future<List<TeacherModel>> searchTeachers(String query);
}

class TeacherRemoteDataSourceImpl implements TeacherRemoteDataSource {
  final SupabaseClientService? supabaseService;

  TeacherRemoteDataSourceImpl({this.supabaseService});

  SupabaseClient? get _client {
    if (supabaseService != null && supabaseService!.isInitialized) {
      return supabaseService!.client;
    }
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  final List<TeacherModel> _teachers = [
    TeacherModel(
      id: 'tch_rem_1',
      name: 'Qari Abdul Majid',
      employeeId: 'TCH-2026-01',
      designation: 'Head of Hifz Department',
      department: 'Hifz-ul-Quran',
      phone: '+92 300 1112233',
      qualification: 'Hafiz, Qari, M.A. Islamic Studies',
      joiningDate: DateTime(2020, 1, 15),
      status: 'Active',
    ),
    TeacherModel(
      id: 'tch_rem_2',
      name: 'Maulana Shafiq-ur-Rahman',
      employeeId: 'TCH-2026-02',
      designation: 'Senior Lecturer',
      department: 'Dars-e-Nizami',
      phone: '+92 301 4445566',
      qualification: 'Shahadat-ul-Alamiya',
      joiningDate: DateTime(2021, 3, 10),
      status: 'Active',
    ),
  ];

  @override
  Future<List<TeacherModel>> getTeachers() async {
    final client = _client;
    if (client != null) {
      try {
        final data = await client
            .from('teachers')
            .select()
            .order('joining_date', ascending: false);
        return (data as List).map((item) {
          final map = item is Map<String, dynamic>
              ? item
              : Map<String, dynamic>.from(item as Map);
          return TeacherModel.fromJson(map);
        }).toList();
      } catch (e) {
        debugPrint('Error fetching teachers from Supabase: $e');
      }
    }
    await Future.delayed(const Duration(milliseconds: 150));
    return List.from(_teachers);
  }

  @override
  Future<TeacherModel?> getTeacherByUserId(String userId) async {
    final client = _client;
    if (client != null) {
      try {
        final data = await client
            .from('teachers')
            .select()
            .or('id.eq.$userId,employee_id.eq.$userId,user_id.eq.$userId')
            .maybeSingle();
        if (data != null) {
          return TeacherModel.fromJson(data);
        }
      } catch (e) {
        debugPrint('Error fetching teacher by userId from Supabase: $e');
      }
    }
    await Future.delayed(const Duration(milliseconds: 100));
    try {
      return _teachers.firstWhere((t) => t.id == userId || t.employeeId == userId);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<TeacherModel?> getTeacherByEmail(String email) async {
    final client = _client;
    if (client != null) {
      try {
        final profile = await client
            .from('profiles')
            .select('id')
            .eq('email', email.toLowerCase().trim())
            .maybeSingle();
        if (profile != null) {
          final userId = profile['id'] as String;
          final teacher = await getTeacherByUserId(userId);
          if (teacher != null) return teacher;
        }
      } catch (e) {
        debugPrint('Error fetching teacher by email from Supabase: $e');
      }
    }
    await Future.delayed(const Duration(milliseconds: 100));
    final normalized = email.toLowerCase();
    try {
      if (normalized.contains('shafiq') || normalized.contains('dars')) {
        return _teachers.firstWhere((t) => t.employeeId == 'TCH-2026-02');
      }
      return _teachers.first; // Default to Qari Abdul Majid for teacher role
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> addTeacher(TeacherModel teacher) async {
    final client = _client;
    if (client != null) {
      // Real database write: PostgREST insert must throw on failure and never be silently swallowed!
      await client.from('teachers').insert(teacher.toSupabaseJson());
      return;
    }
    await Future.delayed(const Duration(milliseconds: 150));
    _teachers.add(teacher);
  }

  @override
  Future<List<TeacherModel>> searchTeachers(String query) async {
    final client = _client;
    if (client != null) {
      try {
        final q = query.trim();
        var request = client.from('teachers').select();
        if (q.isNotEmpty) {
          request = request.or('name.ilike.%$q%,employee_id.ilike.%$q%,department.ilike.%$q%,designation.ilike.%$q%');
        }
        final data = await request.order('joining_date', ascending: false);
        return (data as List).map((item) {
          final map = item is Map<String, dynamic>
              ? item
              : Map<String, dynamic>.from(item as Map);
          return TeacherModel.fromJson(map);
        }).toList();
      } catch (e) {
        debugPrint('Error searching teachers from Supabase: $e');
      }
    }
    await Future.delayed(const Duration(milliseconds: 100));
    if (query.isEmpty) return List.from(_teachers);
    return _teachers
        .where((t) =>
            t.name.toLowerCase().contains(query.toLowerCase()) ||
            t.employeeId.toLowerCase().contains(query.toLowerCase()) ||
            t.department.toLowerCase().contains(query.toLowerCase()))
        .toList();
  }
}
