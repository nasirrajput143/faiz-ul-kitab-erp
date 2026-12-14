import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/i18n/i18n.dart';
import 'package:faiz_ul_kitab/features/documents/data/documents_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/documents/domain/document_logic.dart';

/// Phase 8B documents section embedded in the student/teacher profile
/// pages (admin/principal only — the profile pages gate visibility).
///
/// Students also get the required-documents checklist (B-Form,
/// guardian CNIC, previous result, photo ID) with present/missing
/// states. Before the Phase 8 SQL runs, the section degrades to a
/// quiet Urdu setup card instead of an error, so profiles keep
/// working exactly as before.
class DocumentsSection extends StatefulWidget {
  final String ownerType; // 'student' | 'teacher'
  final String ownerId;
  final String ownerName;

  /// Upload/delete allowed (admin/principal). Viewing/sharing a
  /// signed link is available whenever the section is shown.
  final bool canManage;

  const DocumentsSection({
    super.key,
    required this.ownerType,
    required this.ownerId,
    required this.ownerName,
    this.canManage = false,
  });

  @override
  State<DocumentsSection> createState() => _DocumentsSectionState();
}

class _DocumentsSectionState extends State<DocumentsSection> {
  final DocumentsRemoteDataSource _dataSource = DocumentsRemoteDataSource();

  bool _loading = true;
  bool _setupMissing = false;
  String? _errorMessage;
  List<DocumentRecord> _documents = const [];
  String? _busyDocumentId;

  bool get _isStudent => widget.ownerType != 'teacher';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    try {
      final documents = await _dataSource.listDocuments(
        ownerType: widget.ownerType,
        ownerId: widget.ownerId,
      );
      if (!mounted) return;
      setState(() {
        _documents = documents;
        _setupMissing = false;
        _loading = false;
      });
    } on Phase8DocumentsSetupException {
      if (!mounted) return;
      setState(() {
        _setupMissing = true;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = friendlyErrorMessage(e, action: 'load documents');
        _loading = false;
      });
    }
  }

  void _snack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: isError ? Colors.red : null,
    ));
  }

  Future<void> _view(DocumentRecord document) async {
    setState(() => _busyDocumentId = document.id);
    try {
      final url = await _dataSource.signedUrl(document);
      if (url == null) {
        _snack(
          'دستاویز اس وقت نہیں کھل سکی۔ انٹرنیٹ چیک کر کے دوبارہ کوشش کریں۔\n'
          'The document could not be opened right now. Check your '
          'connection and try again.',
          isError: true,
        );
        return;
      }
      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) {
        _snack(
          'دستاویز کھولنے کے لیے کوئی ایپ نہیں ملی۔\n'
          'No app was found to open this document.',
          isError: true,
        );
      }
    } catch (e) {
      _snack(friendlyErrorMessage(e, action: 'open the document'),
          isError: true);
    } finally {
      if (mounted) setState(() => _busyDocumentId = null);
    }
  }

  /// Shares a short-lived (1 hour) signed link — the bucket itself
  /// stays private and the link stops working after it expires.
  Future<void> _share(DocumentRecord document) async {
    setState(() => _busyDocumentId = document.id);
    try {
      final url = await _dataSource.signedUrl(document);
      if (url == null) {
        _snack(
          'لنک اس وقت نہیں بن سکا۔ دوبارہ کوشش کریں۔\n'
          'The link could not be created right now. Please try again.',
          isError: true,
        );
        return;
      }
      await SharePlus.instance.share(ShareParams(
        text: '${document.displayTitle} — ${widget.ownerName}\n$url\n'
            '(یہ لنک ایک گھنٹے کے لیے ہے / This link works for one hour)',
        subject: document.displayTitle,
      ));
    } catch (e) {
      _snack(friendlyErrorMessage(e, action: 'share the document'),
          isError: true);
    } finally {
      if (mounted) setState(() => _busyDocumentId = null);
    }
  }

  Future<void> _delete(DocumentRecord document) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Document / دستاویز حذف کریں'),
        content: Text(
          'کیا آپ واقعی "${document.displayTitle}" حذف کرنا چاہتے ہیں؟ '
          'یہ عمل واپس نہیں ہوگا۔\n'
          'Delete "${document.displayTitle}"? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel / منسوخ'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete / حذف کریں'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _busyDocumentId = document.id);
    try {
      await _dataSource.deleteDocument(document);
      _snack('دستاویز حذف ہو گئی۔\nDocument deleted.');
      await _load();
    } catch (e) {
      _snack(friendlyErrorMessage(e, action: 'delete the document'),
          isError: true);
    } finally {
      if (mounted) setState(() => _busyDocumentId = null);
    }
  }

  Future<void> _upload() async {
    final uploaded = await showDialog<bool>(
      context: context,
      builder: (_) => _UploadDocumentDialog(
        ownerType: widget.ownerType,
        ownerId: widget.ownerId,
        dataSource: _dataSource,
      ),
    );
    if (uploaded == true) {
      _snack('دستاویز اپ لوڈ ہو گئی۔\nDocument uploaded.');
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                context.tr('documents'),
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            if (widget.canManage && !_setupMissing)
              TextButton.icon(
                icon: const Icon(Icons.upload_file_rounded, size: 18),
                label: Text(context.tr('upload_document')),
                onPressed: _loading ? null : _upload,
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (_loading)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
          )
        else if (_setupMissing)
          Card(
            color: theme.colorScheme.surfaceContainerHighest,
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded, size: 20),
                  SizedBox(width: 10),
                  Expanded(child: Text(phase8DocumentsSetupUrdu)),
                ],
              ),
            ),
          )
        else if (_errorMessage != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_errorMessage!),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(context.tr('retry')),
                    onPressed: _load,
                  ),
                ],
              ),
            ),
          )
        else ...[
          if (_isStudent) ...[
            _buildChecklist(context, theme),
            const SizedBox(height: 12),
          ],
          if (_documents.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: Text(
                    context.tr('no_documents'),
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                ),
              ),
            )
          else
            ..._documents.map((doc) => _buildDocumentTile(context, doc)),
        ],
      ],
    );
  }

  Widget _buildChecklist(BuildContext context, ThemeData theme) {
    final checklist = buildStudentChecklist(_documents);
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      elevation: 1.5,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('document_checklist'),
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                Chip(
                  label: Text(checklist.progressLabel),
                  backgroundColor: checklist.isComplete
                      ? Colors.green.shade100
                      : Colors.orange.shade100,
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final item in checklist.items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Icon(
                      item.isPresent
                          ? Icons.check_circle_rounded
                          : Icons.cancel_rounded,
                      size: 20,
                      color: item.isPresent
                          ? Colors.green.shade700
                          : Colors.red.shade400,
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(item.type.bilingualLabel)),
                    Text(
                      item.isPresent
                          ? context.tr('document_present')
                          : context.tr('document_missing'),
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: item.isPresent
                            ? Colors.green.shade700
                            : Colors.red.shade400,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildDocumentTile(BuildContext context, DocumentRecord document) {
    final busy = _busyDocumentId == document.id;
    final size = formatFileSize(document.sizeBytes);
    final date = document.createdAt;
    final subtitleParts = [
      documentTypeLabel(document.docType, ownerType: widget.ownerType),
      if (size.isNotEmpty) size,
      if (date != null) '${date.day}/${date.month}/${date.year}',
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Theme.of(context).primaryColor.withAlpha(25),
          child: Icon(
            document.isPdf ? Icons.picture_as_pdf_rounded : Icons.image_rounded,
            color: Theme.of(context).primaryColor,
          ),
        ),
        title: Text(document.displayTitle,
            style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitleParts.join(' • ')),
        trailing: busy
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : PopupMenuButton<String>(
                tooltip: context.tr('documents'),
                onSelected: (value) {
                  if (value == 'view') _view(document);
                  if (value == 'share') _share(document);
                  if (value == 'delete') _delete(document);
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'view',
                    child: ListTile(
                      leading: const Icon(Icons.visibility_rounded),
                      title: Text(context.tr('view')),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  PopupMenuItem(
                    value: 'share',
                    child: ListTile(
                      leading: const Icon(Icons.share_rounded),
                      title: Text(context.tr('share')),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  if (widget.canManage)
                    PopupMenuItem(
                      value: 'delete',
                      child: ListTile(
                        leading:
                            const Icon(Icons.delete_rounded, color: Colors.red),
                        title: Text(context.tr('delete')),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                ],
              ),
        onTap: busy ? null : () => _view(document),
      ),
    );
  }
}

/// Upload dialog: document type + optional title, then pick a PDF /
/// image file, a gallery photo, or take a camera photo of the paper.
class _UploadDocumentDialog extends StatefulWidget {
  final String ownerType;
  final String ownerId;
  final DocumentsRemoteDataSource dataSource;

  const _UploadDocumentDialog({
    required this.ownerType,
    required this.ownerId,
    required this.dataSource,
  });

  @override
  State<_UploadDocumentDialog> createState() => _UploadDocumentDialogState();
}

class _UploadDocumentDialogState extends State<_UploadDocumentDialog> {
  final TextEditingController _titleController = TextEditingController();
  late String _docType = documentTypesFor(widget.ownerType).first.value;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _pickAndUpload(String source) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      String? fileName;
      Uint8List? bytes;
      if (source == 'file') {
        final files = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: documentFileExtensions,
        );
        if (files.isEmpty) return; // Cancelled.
        fileName = files.first.name;
        bytes = await files.first.readAsBytes();
      } else {
        final picked = await ImagePicker().pickImage(
          source: source == 'camera' ? ImageSource.camera : ImageSource.gallery,
          maxWidth: 2000,
          imageQuality: 85,
        );
        if (picked == null) return; // Cancelled.
        fileName = picked.name;
        bytes = await picked.readAsBytes();
      }
      await widget.dataSource.uploadDocument(
        ownerType: widget.ownerType,
        ownerId: widget.ownerId,
        docType: _docType,
        title: _titleController.text,
        fileName: fileName,
        bytes: bytes,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() =>
            _error = friendlyErrorMessage(e, action: 'upload the document'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.tr('upload_document')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _docType,
              decoration: InputDecoration(
                labelText: context.tr('document_type'),
                border: const OutlineInputBorder(),
              ),
              items: [
                for (final option in documentTypesFor(widget.ownerType))
                  DropdownMenuItem(
                    value: option.value,
                    child: Text(option.bilingualLabel),
                  ),
              ],
              onChanged: _busy
                  ? null
                  : (value) {
                      if (value != null) setState(() => _docType = value);
                    },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _titleController,
              enabled: !_busy,
              decoration: InputDecoration(
                labelText: context.tr('document_title_optional'),
                border: const OutlineInputBorder(),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
            const SizedBox(height: 16),
            if (_busy)
              const Center(child: CircularProgressIndicator())
            else ...[
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: const Icon(Icons.attach_file_rounded),
                  label: Text(context.tr('choose_file')),
                  onPressed: () => _pickAndUpload('file'),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.photo_library_rounded),
                      label: Text(context.tr('gallery')),
                      onPressed: () => _pickAndUpload('gallery'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.photo_camera_rounded),
                      label: Text(context.tr('camera')),
                      onPressed: () => _pickAndUpload('camera'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: Text(context.tr('cancel')),
        ),
      ],
    );
  }
}
