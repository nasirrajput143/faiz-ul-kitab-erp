import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:faiz_ul_kitab/core/photos/photo_service.dart';

/// Avatar for a student/teacher: their uploaded photo (private
/// 'photos' bucket, signed URL) when one exists, initials otherwise.
/// Any failure — no photo, bucket not set up yet, offline — quietly
/// falls back to initials so lists/profiles never break.
class PersonAvatar extends StatelessWidget {
  final String name;
  final String? photoPath;
  final double radius;
  final Color? backgroundColor;
  final Color? foregroundColor;

  /// Injectable for tests; defaults to the real storage service.
  final PhotoService? photoService;

  const PersonAvatar({
    super.key,
    required this.name,
    this.photoPath,
    this.radius = 24,
    this.backgroundColor,
    this.foregroundColor,
    this.photoService,
  });

  String get _initial =>
      name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : '?';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bg = backgroundColor ?? theme.primaryColor.withValues(alpha: 0.15);
    final fg = foregroundColor ?? theme.primaryColor;

    Widget initials() {
      return CircleAvatar(
        radius: radius,
        backgroundColor: bg,
        child: Text(
          _initial,
          style: TextStyle(
            color: fg,
            fontWeight: FontWeight.bold,
            fontSize: radius * 0.75,
          ),
        ),
      );
    }

    final path = photoPath?.trim() ?? '';
    if (path.isEmpty) return initials();

    return FutureBuilder<String?>(
      future: (photoService ?? PhotoService()).signedUrl(path),
      builder: (context, snapshot) {
        final url = snapshot.data;
        if (url == null || url.isEmpty) return initials();
        return CircleAvatar(
          radius: radius,
          backgroundColor: bg,
          child: ClipOval(
            child: Image.network(
              url,
              width: radius * 2,
              height: radius * 2,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Text(
                _initial,
                style: TextStyle(
                  color: fg,
                  fontWeight: FontWeight.bold,
                  fontSize: radius * 0.75,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Bottom sheet to choose camera or gallery for a profile photo.
/// Returns null when dismissed. The picked image is shrunk by
/// image_picker (max 800px, quality 80) so uploads stay small.
Future<XFile?> pickProfilePhoto(BuildContext context) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_rounded),
            title: const Text('Take Photo / تصویر لیں'),
            onTap: () => Navigator.of(sheetContext).pop(ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_rounded),
            title: const Text('Choose from Gallery / گیلری سے منتخب کریں'),
            onTap: () => Navigator.of(sheetContext).pop(ImageSource.gallery),
          ),
        ],
      ),
    ),
  );
  if (source == null) return null;
  return ImagePicker().pickImage(
    source: source,
    maxWidth: 800,
    maxHeight: 800,
    imageQuality: 80,
  );
}
