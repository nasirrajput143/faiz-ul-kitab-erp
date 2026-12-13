import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:faiz_ul_kitab/core/errors/setup_errors.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';

/// Phase 6a photos: student/teacher pictures in the PRIVATE Supabase
/// Storage bucket 'photos' (created by supabase/phase6a_structure.sql).
/// Paths are students/<student-id>.jpg and teachers/<teacher-id>.jpg;
/// the path is stored in students.photo_path / teachers.photo_path and
/// displayed through short-lived signed URLs — never public links.
///
/// Before the SQL runs (no bucket / no photo_path column) upload
/// throws [Phase6SetupException.photo] with the Urdu setup message;
/// signed-URL failures simply return null so avatars fall back to
/// initials.
class PhotoService {
  final SupabaseClientService? supabaseService;

  PhotoService({this.supabaseService});

  static const String bucket = 'photos';

  /// Signed URLs are cached per path until shortly before expiry so
  /// long lists do not re-request a URL for every rebuild.
  static final Map<String, ({String url, DateTime expiresAt})> _urlCache = {};

  SupabaseClient get _client => resolveSupabaseClient(supabaseService);

  static String studentPhotoPath(String studentId) => 'students/$studentId.jpg';

  static String teacherPhotoPath(String teacherId) => 'teachers/$teacherId.jpg';

  /// Uploads [bytes] (already shrunk by image_picker) and records the
  /// path on the student/teacher row. [table] is 'students' or
  /// 'teachers'. Returns the stored path.
  ///
  /// Throws [Phase6SetupException.photo] when the bucket or the
  /// photo_path column does not exist yet.
  Future<String> uploadPhoto({
    required String table,
    required String recordId,
    required Uint8List bytes,
  }) async {
    final path = table == 'teachers'
        ? teacherPhotoPath(recordId)
        : studentPhotoPath(recordId);
    try {
      await _client.storage.from(bucket).uploadBinary(
            path,
            bytes,
            fileOptions: const FileOptions(
              upsert: true,
              contentType: 'image/jpeg',
            ),
          );
    } catch (e) {
      if (isPhotosBucketMissing(e) || isPhase6SetupMissing(e)) {
        throw const Phase6SetupException.photo();
      }
      rethrow;
    }
    try {
      final updated = await _client
          .from(table)
          .update({'photo_path': path})
          .eq('id', recordId)
          .select('id');
      if ((updated as List).isEmpty) {
        throw StateError(
          'The photo was uploaded but could not be linked to the '
          'record. You may not have permission to edit it.',
        );
      }
    } catch (e) {
      if (isPhase6SetupMissing(e)) {
        throw const Phase6SetupException.photo();
      }
      rethrow;
    }
    // A replaced photo must not keep showing the cached old URL.
    _urlCache.remove(path);
    return path;
  }

  /// Raw photo bytes for embedding in PDFs (ID cards), downloaded
  /// through the private bucket with the signed-in session. Returns
  /// null on any failure (no photo, bucket missing, offline) so the
  /// caller falls back to initials — printing never blocks on photos.
  Future<Uint8List?> downloadPhotoBytes(String? photoPath) async {
    final path = photoPath?.trim() ?? '';
    if (path.isEmpty) return null;
    try {
      return await _client.storage.from(bucket).download(path);
    } catch (_) {
      return null;
    }
  }

  /// A signed URL for [photoPath], or null when there is no photo or
  /// it cannot be loaded right now (bucket missing, offline, RLS) —
  /// callers fall back to initials.
  Future<String?> signedUrl(String? photoPath) async {
    final path = photoPath?.trim() ?? '';
    if (path.isEmpty) return null;
    final cached = _urlCache[path];
    if (cached != null && cached.expiresAt.isAfter(DateTime.now())) {
      return cached.url;
    }
    try {
      final url =
          await _client.storage.from(bucket).createSignedUrl(path, 3600);
      _urlCache[path] = (
        url: url,
        expiresAt: DateTime.now().add(const Duration(minutes: 50)),
      );
      return url;
    } catch (_) {
      return null;
    }
  }
}
