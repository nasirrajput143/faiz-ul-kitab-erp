import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/notices/data/models/notice_model.dart';

abstract class NoticesRemoteDataSource {
  Future<List<NoticeModel>> getNoticesForRole({required String role, String? department});
  Future<List<NoticeModel>> getAllNotices();
  Future<void> createNotice(NoticeModel notice);
}

class NoticesRemoteDataSourceImpl implements NoticesRemoteDataSource {
  final SupabaseClientService? supabaseService;

  final List<NoticeModel> _localMockNotices = [
    NoticeModel(
      id: 'nt-1',
      title: 'Annual Mid-term Examinations Schedule / سالانہ ششماہی امتحانات',
      content: 'All departments are informed that mid-term examinations commence from the 1st of next month. Students must prepare syllabus accordingly.',
      category: 'Academic',
      priority: 'Important',
      targetAudience: 'All',
      authorName: 'Principal Office',
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
    ),
    NoticeModel(
      id: 'nt-2',
      title: 'Hifz Special Manzil Revision Test / منزل دور ٹیسٹ',
      content: 'Hifz Department students of Halqa A & B must complete their designated 3 Juz Daur revision by this Thursday.',
      category: 'Hifz',
      priority: 'Normal',
      targetAudience: 'Students',
      targetDepartment: 'Hifz-ul-Quran',
      authorName: 'Head of Hifz Dept',
      createdAt: DateTime.now().subtract(const Duration(days: 2)),
    ),
    NoticeModel(
      id: 'nt-3',
      title: 'Staff & Faculty Coordination Session / اساتذہ کا اجلاس',
      content: 'A mandatory teaching evaluation session will be held at 03:00 PM in the Executive Conference Room.',
      category: 'General',
      priority: 'Urgent',
      targetAudience: 'Teachers',
      authorName: 'Administrator',
      createdAt: DateTime.now().subtract(const Duration(hours: 5)),
    ),
    NoticeModel(
      id: 'nt-4',
      title: 'Monthly Fee Vouchers Notice / ماہانہ فیس کا اندراج',
      content: 'Respected parents are requested to submit the tuition fee vouchers before the 10th of the current month.',
      category: 'Finance',
      priority: 'Important',
      targetAudience: 'Parents',
      authorName: 'Accounts Office',
      createdAt: DateTime.now().subtract(const Duration(days: 3)),
    ),
  ];

  NoticesRemoteDataSourceImpl({this.supabaseService});

  @override
  Future<List<NoticeModel>> getNoticesForRole({required String role, String? department}) async {
    if (supabaseService != null && supabaseService!.isInitialized) {
      try {
        final data = await supabaseService!.client.from('notices').select().order('created_at', ascending: false);
        final all = (data as List).map((json) => NoticeModel.fromJson(json)).toList();
        return _filterNotices(all, role, department);
      } catch (_) {}
    }

    return _filterNotices(_localMockNotices, role, department);
  }

  List<NoticeModel> _filterNotices(List<NoticeModel> list, String role, String? department) {
    return list.where((n) {
      if (role == 'admin' || role == 'principal') return true;

      final aud = n.targetAudience.toLowerCase();
      if (aud == 'all') return true;

      if (role == 'student' && (aud == 'students' || aud == 'student')) {
        if (n.targetDepartment != null && department != null) {
          return n.targetDepartment!.toLowerCase().contains(department.toLowerCase()) ||
                 department.toLowerCase().contains(n.targetDepartment!.toLowerCase());
        }
        return true;
      }

      if (role == 'teacher' && (aud == 'teachers' || aud == 'teacher')) {
        if (n.targetDepartment != null && department != null) {
          return n.targetDepartment!.toLowerCase().contains(department.toLowerCase()) ||
                 department.toLowerCase().contains(n.targetDepartment!.toLowerCase());
        }
        return true;
      }

      if (role == 'parent' && (aud == 'parents' || aud == 'parent')) return true;
      if (role == 'accountant' && (aud == 'accountant' || aud == 'finance')) return true;

      return false;
    }).toList();
  }

  @override
  Future<List<NoticeModel>> getAllNotices() async {
    if (supabaseService != null && supabaseService!.isInitialized) {
      try {
        final data = await supabaseService!.client.from('notices').select().order('created_at', ascending: false);
        final list = (data as List).map((json) => NoticeModel.fromJson(json)).toList();
        if (list.isNotEmpty) return list;
      } catch (_) {}
    }

    return List.from(_localMockNotices);
  }

  @override
  Future<void> createNotice(NoticeModel notice) async {
    if (supabaseService != null && supabaseService!.isInitialized) {
      try {
        await supabaseService!.client.from('notices').insert(notice.toJson());
        return;
      } catch (_) {}
    }

    _localMockNotices.insert(0, notice);
  }
}
