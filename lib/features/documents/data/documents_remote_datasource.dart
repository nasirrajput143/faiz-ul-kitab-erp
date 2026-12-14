import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/features/documents/domain/document_logic.dart';

/// Phase 8B documents backed by the `documents` table + the PRIVATE
/// 'documents' storage bucket. Modelled on PhotoService: files go to
/// storage first, then the metadata row; viewing is through a
/// short-lived signed URL, never a public link. Missing table/bucket
/// (Phase 8 SQL not run yet) throws [Phase8DocumentsSetupException].
class DocumentsRemoteDataSource {
  final SupabaseClientService? supabaseService;

  DocumentsRemoteDataSource({this.supabaseService});

  static const String bucket = 'documents';
  static const String table = 'documents';

  SupabaseClient get _client => resolveSupabaseClient(supabaseService);

  String? get currentUserId => _client.auth.currentUser?.id;

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } catch (e) {
      if (isPhase8DocumentsSetupMissing(e)) {
        throw const Phase8DocumentsSetupException();
      }
      rethrow;
    }
  }

  /// All documents for one student/teacher, newest first.
  Future<List<DocumentRecord>> listDocuments({
    required String ownerType,
    required String ownerId,
  }) {
    return _guard(() async {
      final data = await _client
          .from(table)
          .select()
          .eq('owner_type', ownerType)
          .eq('owner_id', ownerId)
          .order('created_at', ascending: false);
      return (data as List)
          .map((item) =>
              DocumentRecord.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList();
    });
  }

  /// Uploads [bytes] to the private bucket and records the metadata
  /// row. If the row insert fails the just-uploaded object is removed
  /// again (best effort) so storage does not fill with orphans.
  Future<DocumentRecord> uploadDocument({
    required String ownerType,
    required String ownerId,
    required String docType,
    required String title,
    required String fileName,
    required Uint8List bytes,
  }) async {
    if (!isSupportedDocumentFile(fileName)) {
      throw const UserFacingException(
        urduMessage: 'صرف PDF یا تصویر (JPG/PNG) فائل اپ لوڈ کی جا سکتی ہے۔',
        englishMessage: 'Only a PDF or image (JPG/PNG) file can be uploaded.',
      );
    }
    if (bytes.length > maxDocumentSizeBytes) {
      throw const UserFacingException(
        urduMessage: 'فائل بہت بڑی ہے (زیادہ سے زیادہ 10 MB)۔ '
            'براہ کرم چھوٹی یا دبی ہوئی فائل منتخب کریں۔',
        englishMessage:
            'The file is too large (maximum 10 MB). Please choose a '
            'smaller or compressed file.',
      );
    }
    final path = documentStoragePath(
      ownerType: ownerType,
      ownerId: ownerId,
      docType: docType,
      fileName: fileName,
      now: DateTime.now(),
    );
    final mimeType = mimeTypeForFile(fileName);
    await _guard(() async {
      await _client.storage.from(bucket).uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(upsert: false, contentType: mimeType),
          );
    });
    try {
      final inserted = await _guard(() async {
        final row = await _client
            .from(table)
            .insert({
              'owner_type': ownerType,
              'owner_id': ownerId,
              'doc_type': normalizeDocType(docType),
              'title': title.trim(),
              'storage_path': path,
              'file_name': fileName.trim(),
              'mime_type': mimeType,
              'size_bytes': bytes.length,
              'uploaded_by': currentUserId,
            })
            .select()
            .single();
        return DocumentRecord.fromJson(Map<String, dynamic>.from(row));
      });
      return inserted;
    } catch (e) {
      // Roll the storage object back so a failed save leaves nothing.
      try {
        await _client.storage.from(bucket).remove([path]);
      } catch (_) {
        // Best effort only; the original error is what matters.
      }
      rethrow;
    }
  }

  /// Deletes the metadata row, then the storage object (best effort:
  /// a leftover object is invisible once its row is gone).
  Future<void> deleteDocument(DocumentRecord document) async {
    await _guard(() async {
      final deleted =
          await _client.from(table).delete().eq('id', document.id).select('id');
      if ((deleted as List).isEmpty) {
        throw StateError(
          'The document could not be deleted. You may not have '
          'permission to delete it.',
        );
      }
    });
    try {
      await _client.storage.from(bucket).remove([document.storagePath]);
    } catch (_) {
      // Row already gone; orphaned object is harmless.
    }
  }

  /// A signed URL (1 hour) for viewing/sharing [document], or null
  /// when it cannot be created right now (offline, RLS). A missing
  /// bucket throws the setup exception so the UI can explain it.
  Future<String?> signedUrl(DocumentRecord document) async {
    try {
      return await _client.storage
          .from(bucket)
          .createSignedUrl(document.storagePath, 3600);
    } catch (e) {
      if (isPhase8DocumentsSetupMissing(e)) {
        throw const Phase8DocumentsSetupException();
      }
      return null;
    }
  }
}
