import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/errors/setup_errors.dart';

/// Phase 8B documents: scanned paperwork (B-Form, guardian CNIC,
/// previous result, photo ID, teacher CNIC/qualification, ...) kept in
/// the PRIVATE Supabase Storage bucket 'documents', with one metadata
/// row per file in the unified `documents` table:
///
///   id, owner_type ('student'|'teacher'), owner_id, doc_type, title,
///   storage_path, file_name, mime_type, size_bytes, uploaded_by,
///   created_at
///
/// Files are only ever reached through short-lived signed URLs — the
/// same model as Phase 6a photos (lib/core/photos/photo_service.dart).
/// Before the Phase 8 SQL runs (no table / no bucket) every operation
/// throws [Phase8DocumentsSetupException] with the Urdu setup message
/// and the profile screens show that as a quiet card, not a crash.

/// SQL file the coordinator ships for Phase 8; named in setup messages.
const String phase8SqlFile = 'supabase/phase8_daily.sql';

const String phase8DocumentsSetupUrdu =
    'دستاویزات کی سہولت ابھی ڈیٹا بیس میں موجود نہیں ہے۔ '
    'براہ کرم منتظم سے کہیں کہ Supabase SQL Editor میں '
    '$phase8SqlFile فائل چلائیں '
    '(اس سے private "documents" bucket بھی بن جاتا ہے)، پھر دوبارہ کوشش کریں۔';

const String phase8DocumentsSetupEnglish =
    'Documents are not set up in the database yet. Please ask the '
    'administrator to run $phase8SqlFile in the Supabase SQL Editor '
    '(it also creates the private "documents" bucket), then try again.';

/// Thrown when documents are used before the Phase 8 SQL has run.
class Phase8DocumentsSetupException extends UserFacingException {
  const Phase8DocumentsSetupException({
    super.urduMessage = phase8DocumentsSetupUrdu,
    super.englishMessage = phase8DocumentsSetupEnglish,
  });
}

/// Object names created by the Phase 8 documents SQL. Strict like
/// isPhase6bSetupMissing: the error must mention one of these, so a
/// missing Phase 6/7 object keeps naming its own SQL file. Note the
/// bare word 'documents' also matches the bucket name in storage
/// errors, which is what we want here.
const List<String> phase8DocumentObjectNames = [
  'documents',
  'owner_type',
  'owner_id',
  'doc_type',
  'storage_path',
  'uploaded_by',
];

/// True when [error] means the documents table/bucket does not exist
/// yet (Phase 8 SQL not run), as opposed to an RLS denial (42501).
bool isPhase8DocumentsSetupMissing(Object? error) {
  if (error == null) return false;
  if (error is Phase8DocumentsSetupException) return true;
  // Storage bucket missing (same shape as the photos bucket check).
  if (isPhotosBucketMissing(error)) return true;
  String? code;
  final text = StringBuffer(error.toString());
  if (error is PostgrestException) {
    code = error.code;
    text
      ..write(' ${error.message}')
      ..write(' ${error.details ?? ''}')
      ..write(' ${error.hint ?? ''}');
  }
  final lower = text.toString().toLowerCase();
  final mentions = phase8DocumentObjectNames.any(lower.contains);
  if (!mentions) return false;
  if (code == '42P01' ||
      code == '42703' ||
      code == 'PGRST205' ||
      code == 'PGRST204') {
    return true;
  }
  return lower.contains('42p01') ||
      lower.contains('42703') ||
      lower.contains('pgrst205') ||
      lower.contains('pgrst204') ||
      lower.contains('does not exist') ||
      lower.contains('schema cache') ||
      lower.contains('could not find') ||
      (lower.contains('column') && lower.contains('not found')) ||
      (lower.contains('relation') && lower.contains('not found'));
}

// ---------------------------------------------------------------------------
// Document types
// ---------------------------------------------------------------------------

/// One selectable document type. [value] is what is stored in
/// documents.doc_type; labels are bilingual for the picker/chips.
class DocumentTypeOption {
  final String value;
  final String englishLabel;
  final String urduLabel;

  const DocumentTypeOption(this.value, this.englishLabel, this.urduLabel);

  String get bilingualLabel => '$englishLabel / $urduLabel';
}

/// Student document types. The first four are the required checklist.
const List<DocumentTypeOption> studentDocumentTypes = [
  DocumentTypeOption('b_form', 'B-Form', 'بے فارم'),
  DocumentTypeOption('guardian_cnic', 'Guardian CNIC', 'سرپرست کا شناختی کارڈ'),
  DocumentTypeOption('previous_result', 'Previous Result', 'پچھلا نتیجہ'),
  DocumentTypeOption('photo_id', 'Photo ID', 'تصویری شناخت'),
  DocumentTypeOption(
      'birth_certificate', 'Birth Certificate', 'پیدائش کا سرٹیفکیٹ'),
  DocumentTypeOption('school_leaving', 'School Leaving Certificate',
      'اسکول چھوڑنے کا سرٹیفکیٹ'),
  DocumentTypeOption('other', 'Other', 'دیگر'),
];

/// Teacher document types (no required checklist, just a file list).
const List<DocumentTypeOption> teacherDocumentTypes = [
  DocumentTypeOption('cnic', 'CNIC', 'شناختی کارڈ'),
  DocumentTypeOption('qualification', 'Qualification', 'تعلیمی اسناد'),
  DocumentTypeOption(
      'experience', 'Experience Certificate', 'تجربے کا سرٹیفکیٹ'),
  DocumentTypeOption('photo_id', 'Photo ID', 'تصویری شناخت'),
  DocumentTypeOption('other', 'Other', 'دیگر'),
];

List<DocumentTypeOption> documentTypesFor(String ownerType) =>
    ownerType == 'teacher' ? teacherDocumentTypes : studentDocumentTypes;

/// Bilingual label for a stored doc_type; unknown values (older rows,
/// hand-entered SQL) display as-is instead of disappearing.
String documentTypeLabel(String docType, {String ownerType = 'student'}) {
  final normalized = normalizeDocType(docType);
  for (final option in [
    ...studentDocumentTypes,
    ...teacherDocumentTypes,
  ]) {
    if (option.value == normalized) return option.bilingualLabel;
  }
  return docType.trim().isEmpty ? 'Other / دیگر' : docType.trim();
}

/// Canonical doc_type: lowercase, spaces/hyphens become underscores,
/// and the common spellings of the required types fold together so the
/// checklist does not miss a document filed as "B Form" or "bform".
String normalizeDocType(String docType) {
  var value = docType.trim().toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_');
  const aliases = {
    'bform': 'b_form',
    'b_form_number': 'b_form',
    'guardian_id': 'guardian_cnic',
    'parent_cnic': 'guardian_cnic',
    'father_cnic': 'guardian_cnic',
    'result': 'previous_result',
    'previous_result_card': 'previous_result',
    'result_card': 'previous_result',
    'photo': 'photo_id',
    'photograph': 'photo_id',
    'id_photo': 'photo_id',
  };
  value = aliases[value] ?? value;
  return value;
}

// ---------------------------------------------------------------------------
// Record
// ---------------------------------------------------------------------------

/// One row of the `documents` table.
class DocumentRecord {
  final String id;
  final String ownerType; // 'student' | 'teacher'
  final String ownerId;
  final String docType;
  final String title;
  final String storagePath;
  final String fileName;
  final String? mimeType;
  final int? sizeBytes;
  final String? uploadedBy;
  final DateTime? createdAt;

  const DocumentRecord({
    required this.id,
    required this.ownerType,
    required this.ownerId,
    required this.docType,
    required this.title,
    required this.storagePath,
    required this.fileName,
    this.mimeType,
    this.sizeBytes,
    this.uploadedBy,
    this.createdAt,
  });

  factory DocumentRecord.fromJson(Map<String, dynamic> json) {
    String text(String key) => json[key]?.toString().trim() ?? '';
    String? nullableText(String key) {
      final value = text(key);
      return value.isEmpty ? null : value;
    }

    return DocumentRecord(
      id: text('id'),
      ownerType: text('owner_type').isEmpty ? 'student' : text('owner_type'),
      ownerId: text('owner_id'),
      docType: normalizeDocType(text('doc_type')),
      title: text('title'),
      storagePath: text('storage_path'),
      fileName: text('file_name'),
      mimeType: nullableText('mime_type'),
      sizeBytes: (json['size_bytes'] as num?)?.toInt(),
      uploadedBy: nullableText('uploaded_by'),
      createdAt: json['created_at'] == null
          ? null
          : DateTime.tryParse(json['created_at'].toString()),
    );
  }

  bool get isPdf =>
      (mimeType?.toLowerCase().contains('pdf') ?? false) ||
      fileName.toLowerCase().endsWith('.pdf') ||
      storagePath.toLowerCase().endsWith('.pdf');

  bool get isImage =>
      (mimeType?.toLowerCase().startsWith('image/') ?? false) ||
      RegExp(r'\.(jpe?g|png|webp|gif)$', caseSensitive: false)
          .hasMatch(fileName);

  /// Display title: the entered title, else the type label.
  String get displayTitle => title.isNotEmpty
      ? title
      : documentTypeLabel(docType, ownerType: ownerType);
}

// ---------------------------------------------------------------------------
// Checklist (students)
// ---------------------------------------------------------------------------

/// Required student documents, in checklist order.
const List<String> requiredStudentDocTypes = [
  'b_form',
  'guardian_cnic',
  'previous_result',
  'photo_id',
];

/// One checklist row: a required type and whether it is on file.
class DocumentChecklistItem {
  final DocumentTypeOption type;
  final List<DocumentRecord> documents;

  const DocumentChecklistItem({required this.type, required this.documents});

  bool get isPresent => documents.isNotEmpty;
  bool get isMissing => documents.isEmpty;
}

/// The required-documents checklist for one student.
class DocumentChecklist {
  final List<DocumentChecklistItem> items;

  const DocumentChecklist(this.items);

  int get presentCount => items.where((i) => i.isPresent).length;
  int get totalCount => items.length;
  bool get isComplete => items.every((i) => i.isPresent);

  List<DocumentTypeOption> get missingTypes =>
      items.where((i) => i.isMissing).map((i) => i.type).toList();

  /// e.g. "3/4" for a compact badge.
  String get progressLabel => '$presentCount/$totalCount';
}

/// Builds the checklist from a student's documents. Matching is by
/// normalized doc_type, so aliases ("B Form", "result_card") count.
DocumentChecklist buildStudentChecklist(List<DocumentRecord> documents) {
  final byType = <String, List<DocumentRecord>>{};
  for (final doc in documents) {
    byType.putIfAbsent(normalizeDocType(doc.docType), () => []).add(doc);
  }
  return DocumentChecklist([
    for (final value in requiredStudentDocTypes)
      DocumentChecklistItem(
        type: studentDocumentTypes.firstWhere((o) => o.value == value),
        documents: byType[value] ?? const [],
      ),
  ]);
}

// ---------------------------------------------------------------------------
// Upload helpers
// ---------------------------------------------------------------------------

/// Extensions accepted for document uploads (scans/photos + PDF).
const List<String> documentFileExtensions = [
  'pdf',
  'jpg',
  'jpeg',
  'png',
  'webp',
];

/// 10 MB cap — scans from a phone camera are far below this; it stops
/// an accidental huge video/zip eating the storage quota.
const int maxDocumentSizeBytes = 10 * 1024 * 1024;

bool isSupportedDocumentFile(String fileName) {
  final ext = fileExtension(fileName);
  return documentFileExtensions.contains(ext);
}

String fileExtension(String fileName) {
  final name = fileName.trim().toLowerCase();
  final dot = name.lastIndexOf('.');
  if (dot < 0 || dot == name.length - 1) return '';
  return name.substring(dot + 1);
}

/// MIME type for a supported extension (storage contentType + row).
String mimeTypeForFile(String fileName) {
  switch (fileExtension(fileName)) {
    case 'pdf':
      return 'application/pdf';
    case 'jpg':
    case 'jpeg':
      return 'image/jpeg';
    case 'png':
      return 'image/png';
    case 'webp':
      return 'image/webp';
    default:
      return 'application/octet-stream';
  }
}

/// Human size, e.g. "248 KB" / "1.4 MB". Null/unknown → ''.
String formatFileSize(int? bytes) {
  if (bytes == null || bytes < 0) return '';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// Storage path inside the private 'documents' bucket:
/// students/<owner-id>/<doc-type>-<millis>-<safe-name>. The timestamp
/// makes every upload unique (re-uploading a corrected B-Form keeps
/// both copies until the old one is deleted). Non-ASCII file names
/// (Urdu) are reduced to the extension so storage keys stay safe; the
/// original name is preserved in the metadata row.
String documentStoragePath({
  required String ownerType,
  required String ownerId,
  required String docType,
  required String fileName,
  required DateTime now,
}) {
  final folder = ownerType == 'teacher' ? 'teachers' : 'students';
  final ext = fileExtension(fileName);
  var safe = fileName
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9._-]+'), '-')
      .replaceAll(RegExp(r'-+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  if (safe.isEmpty || safe == '.$ext') {
    safe = ext.isEmpty ? 'document' : 'document.$ext';
  }
  if (safe.length > 80) {
    safe = ext.isEmpty
        ? safe.substring(0, 80)
        : '${safe.substring(0, 79 - ext.length)}.$ext';
  }
  return '$folder/$ownerId/${normalizeDocType(docType)}-'
      '${now.millisecondsSinceEpoch}-$safe';
}
