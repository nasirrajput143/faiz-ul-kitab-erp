import 'package:flutter/material.dart';
import 'package:faiz_ul_kitab/core/theme/app_colors.dart';
import 'package:faiz_ul_kitab/features/notices/data/datasources/notices_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/notices/data/models/notice_model.dart';

class NoticeCreationPage extends StatefulWidget {
  const NoticeCreationPage({super.key});

  @override
  State<NoticeCreationPage> createState() => _NoticeCreationPageState();
}

class _NoticeCreationPageState extends State<NoticeCreationPage> {
  final NoticesRemoteDataSource _noticesDataSource =
      NoticesRemoteDataSourceImpl();

  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();
  final _departmentController = TextEditingController();

  String _category = 'General';
  String _priority = 'Normal';
  String _targetAudience = 'All';

  bool _isSubmitting = false;

  final List<String> _categories = [
    'General',
    'Academic',
    'Attendance',
    'Hifz',
    'Finance',
    'Event'
  ];
  final List<String> _priorities = ['Normal', 'Important', 'Urgent'];
  final List<String> _audiences = [
    'All',
    'Students',
    'Teachers',
    'Parents',
    'Accountant'
  ];

  Future<void> _submitNotice() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSubmitting = true);

    try {
      final newNotice = NoticeModel(
        id: 'nt-${DateTime.now().millisecondsSinceEpoch}',
        title: _titleController.text.trim(),
        content: _contentController.text.trim(),
        category: _category,
        priority: _priority,
        targetAudience: _targetAudience,
        targetDepartment: _departmentController.text.trim().isEmpty
            ? null
            : _departmentController.text.trim(),
        authorName: 'Administrator',
        createdAt: DateTime.now(),
      );

      await _noticesDataSource.createNotice(newNotice);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Notice broadcast published: ${newNotice.title}'),
            backgroundColor: AppColors.primary,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Publish Failed: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Broadcast Studio / نیا اعلان شائع کریں'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Card(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                elevation: 1.5,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Announcement Details / اعلانی تفصیلات',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _titleController,
                        decoration: const InputDecoration(
                          labelText: 'Title / عنوان',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.title_rounded),
                        ),
                        validator: (v) =>
                            v == null || v.isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _contentController,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          labelText: 'Notice Content / اعلان کا متن',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.description_rounded),
                        ),
                        validator: (v) =>
                            v == null || v.isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _category,
                              items: _categories
                                  .map((c) => DropdownMenuItem(
                                      value: c, child: Text(c)))
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _category = v ?? 'General'),
                              decoration: const InputDecoration(
                                labelText: 'Category',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _priority,
                              items: _priorities
                                  .map((p) => DropdownMenuItem(
                                      value: p, child: Text(p)))
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _priority = v ?? 'Normal'),
                              decoration: const InputDecoration(
                                labelText: 'Priority',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        value: _targetAudience,
                        items: _audiences
                            .map((a) =>
                                DropdownMenuItem(value: a, child: Text(a)))
                            .toList(),
                        onChanged: (v) =>
                            setState(() => _targetAudience = v ?? 'All'),
                        decoration: const InputDecoration(
                          labelText: 'Target Audience / ہدف سامعین',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.group_rounded),
                        ),
                      ),
                      if (_targetAudience == 'Students' ||
                          _targetAudience == 'Teachers') ...[
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _departmentController,
                          decoration: const InputDecoration(
                            labelText:
                                'Department Filter (Optional, e.g. Hifz-ul-Quran)',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.account_tree_rounded),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: _isSubmitting ? null : _submitNotice,
                  icon: _isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2))
                      : const Icon(Icons.send_rounded),
                  label: Text(_isSubmitting
                      ? 'Publishing...'
                      : 'Publish Announcement / اعلان نشر کریں'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
