import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/portal_hero_header.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/confirm_delete_dialog.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';
import 'package:faiz_ul_kitab/features/notices/data/datasources/notices_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/notices/data/models/notice_model.dart';
import 'package:faiz_ul_kitab/features/student_management/data/datasources/student_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/teacher_management/data/datasources/teacher_remote_datasource.dart';

import 'package:faiz_ul_kitab/core/ui/molecules/portal_shortcut_grid.dart';

class NoticesListPage extends StatefulWidget {
  const NoticesListPage({super.key});

  @override
  State<NoticesListPage> createState() => _NoticesListPageState();
}

class _NoticesListPageState extends State<NoticesListPage> {
  final NoticesRemoteDataSource _noticesDataSource =
      NoticesRemoteDataSourceImpl();
  final StudentRemoteDataSource _studentDataSource =
      StudentRemoteDataSourceImpl();
  final TeacherRemoteDataSource _teacherDataSource =
      TeacherRemoteDataSourceImpl();

  bool _isLoading = true;
  String? _errorMessage;
  List<NoticeModel> _notices = [];
  String _selectedCategory = 'All';
  bool _canCreateNotice = false;

  @override
  void initState() {
    super.initState();
    _loadNotices();
  }

  Future<void> _loadNotices() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authState = context.read<AuthBloc>().state;
      String role = 'student';
      String email = '';
      if (authState is AuthenticatedState) {
        role = authState.user.role.name;
        email = authState.user.email;
      }

      _canCreateNotice = (role == 'admin' || role == 'principal');

      String? dept;
      if (role == 'student') {
        final student = await _studentDataSource.getStudentByEmail(email);
        dept = student?.gradeOrDepartment;
      } else if (role == 'teacher') {
        final teacher = await _teacherDataSource.getTeacherByEmail(email);
        dept = teacher?.department;
      }

      final list = await _noticesDataSource.getNoticesForRole(
          role: role, department: dept);

      if (mounted) {
        setState(() {
          _notices = list;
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

  // _canCreateNotice is admin/principal, which is also who RLS allows
  // to delete notices.
  Future<void> _deleteNotice(NoticeModel notice) async {
    final confirmed = await showConfirmDeleteDialog(
      context,
      title: 'Delete Notice?',
      message: '"${notice.title}" will be permanently deleted.',
    );
    if (!confirmed || !mounted) return;
    try {
      await _noticesDataSource.deleteNotice(notice.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Notice deleted.'),
          backgroundColor: Colors.green,
        ),
      );
      await _loadNotices();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
        );
      }
    }
  }

  Color _getPriorityColor(String priority) {
    switch (priority.toLowerCase()) {
      case 'urgent':
        return Colors.red.shade700;
      case 'important':
        return Colors.amber.shade900;
      case 'normal':
      default:
        return AppColors.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filteredNotices = _selectedCategory == 'All'
        ? _notices
        : _notices
            .where((n) =>
                n.category.toLowerCase() == _selectedCategory.toLowerCase())
            .toList();

    final academicCount =
        _notices.where((n) => n.category.toLowerCase() == 'academic').length;
    final hifzCount =
        _notices.where((n) => n.category.toLowerCase() == 'hifz').length;
    final financeCount =
        _notices.where((n) => n.category.toLowerCase() == 'finance').length;
    final generalCount =
        _notices.where((n) => n.category.toLowerCase() == 'general').length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notices & Broadcasts / اعلانات'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadNotices,
          ),
        ],
      ),
      floatingActionButton: _canCreateNotice
          ? FloatingActionButton.extended(
              onPressed: () async {
                await context.pushNamed(RouteNames.noticeManage);
                _loadNotices();
              },
              icon: const Icon(Icons.campaign_rounded),
              label: const Text('Publish Notice / نیا اعلان'),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            )
          : null,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? AppErrorWidget(message: _errorMessage!, onRetry: _loadNotices)
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const PortalHeroHeader(
                        title: 'Announcements & Broadcasts',
                        subtitle:
                            'Official Madrasa Communications & Notifications',
                        roleBadge: 'COMMUNICATION / نوٹس بورڈ',
                        icon: Icons.notifications_active_rounded,
                      ),
                      const SizedBox(height: 20),

                      // 6-Tile Shortcut Grid
                      Text(
                        'Notice Categories & Actions / اعلانات کے شعبہ جات',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      PortalShortcutGrid(
                        items: [
                          ShortcutItem(
                            label: 'All Notices',
                            urduLabel: 'تمام اعلانات',
                            icon: Icons.campaign_rounded,
                            color: _selectedCategory == 'All'
                                ? AppColors.primary
                                : Colors.teal.shade700,
                            badgeText: '${_notices.length}',
                            onTap: () =>
                                setState(() => _selectedCategory = 'All'),
                          ),
                          ShortcutItem(
                            label: 'Academic Notices',
                            urduLabel: 'تعلیمی اعلانات',
                            icon: Icons.menu_book_rounded,
                            color: _selectedCategory == 'Academic'
                                ? Colors.indigo
                                : Colors.indigo.shade600,
                            badgeText: '$academicCount',
                            onTap: () =>
                                setState(() => _selectedCategory = 'Academic'),
                          ),
                          ShortcutItem(
                            label: 'Hifz Dept Notices',
                            urduLabel: 'شعبہ حفظ',
                            icon: Icons.auto_stories_rounded,
                            color: _selectedCategory == 'Hifz'
                                ? AppColors.accent
                                : const Color(0xFFD4AF37),
                            badgeText: '$hifzCount',
                            onTap: () =>
                                setState(() => _selectedCategory = 'Hifz'),
                          ),
                          ShortcutItem(
                            label: 'Finance & Fees',
                            urduLabel: 'فیس و مالیات',
                            icon: Icons.receipt_long_rounded,
                            color: _selectedCategory == 'Finance'
                                ? Colors.green.shade800
                                : Colors.green.shade600,
                            badgeText: '$financeCount',
                            onTap: () =>
                                setState(() => _selectedCategory = 'Finance'),
                          ),
                          ShortcutItem(
                            label: 'General & Admin',
                            urduLabel: 'عمومی و انتظامی',
                            icon: Icons.info_outline_rounded,
                            color: _selectedCategory == 'General'
                                ? Colors.purple
                                : Colors.purple.shade700,
                            badgeText: '$generalCount',
                            onTap: () =>
                                setState(() => _selectedCategory = 'General'),
                          ),
                          if (_canCreateNotice)
                            ShortcutItem(
                              label: 'Create Notice',
                              urduLabel: 'نیا اعلان',
                              icon: Icons.add_alert_rounded,
                              color: AppColors.primary,
                              onTap: () async {
                                await context
                                    .pushNamed(RouteNames.noticeManage);
                                _loadNotices();
                              },
                            )
                          else
                            ShortcutItem(
                              label: 'Notifications',
                              urduLabel: 'اطلاعات',
                              icon: Icons.notifications_none_rounded,
                              color: Colors.blueGrey,
                              onTap: () =>
                                  setState(() => _selectedCategory = 'All'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Active Category Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Active Section: $_selectedCategory Notices',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (_selectedCategory != 'All')
                            TextButton.icon(
                              icon: const Icon(Icons.filter_alt_off_rounded,
                                  size: 16),
                              label: const Text('Show All'),
                              onPressed: () =>
                                  setState(() => _selectedCategory = 'All'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      if (filteredNotices.isEmpty)
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32.0),
                            child: Column(
                              children: [
                                Icon(Icons.mark_email_read_rounded,
                                    size: 50, color: Colors.grey.shade400),
                                const SizedBox(height: 12),
                                Text(
                                  'No Notices Found for $_selectedCategory',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'All caught up! No recent notifications in this category.',
                                  style: TextStyle(
                                      color: Colors.grey, fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: filteredNotices.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 14),
                          itemBuilder: (context, index) {
                            final item = filteredNotices[index];
                            final priorityColor =
                                _getPriorityColor(item.priority);

                            return Card(
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16)),
                              elevation: 1.5,
                              child: Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 4),
                                          decoration: BoxDecoration(
                                            color:
                                                priorityColor.withOpacity(0.12),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            item.priority.toUpperCase(),
                                            style: TextStyle(
                                              color: priorityColor,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: Colors.grey.shade200,
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            item.category,
                                            style: TextStyle(
                                              color: Colors.grey.shade800,
                                              fontWeight: FontWeight.w600,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ),
                                        if (_canCreateNotice)
                                          IconButton(
                                            icon: const Icon(
                                              Icons.delete_outline_rounded,
                                              color: Colors.red,
                                            ),
                                            tooltip: 'Delete notice',
                                            visualDensity:
                                                VisualDensity.compact,
                                            onPressed: () =>
                                                _deleteNotice(item),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      item.title,
                                      style:
                                          theme.textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      item.content,
                                      style:
                                          theme.textTheme.bodyMedium?.copyWith(
                                        color: theme.textTheme.bodyMedium?.color
                                            ?.withOpacity(0.85),
                                        height: 1.4,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    const Divider(height: 1),
                                    const SizedBox(height: 8),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'By: ${item.authorName}',
                                          style: TextStyle(
                                              color: Colors.grey.shade600,
                                              fontSize: 12),
                                        ),
                                        Text(
                                          '${item.createdAt.day}/${item.createdAt.month}/${item.createdAt.year}',
                                          style: TextStyle(
                                              color: Colors.grey.shade600,
                                              fontSize: 12),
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
}
