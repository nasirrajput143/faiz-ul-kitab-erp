/// One catalog entry in `public.library_books` (Phase 8 SQL:
/// supabase/phase8_daily.sql). [totalCopies] is how many physical
/// copies the madrasa owns; how many are on the shelf right now is
/// computed from active issues (see library_logic.availableCopies).
class LibraryBookModel {
  final String id;
  final String title;
  final String? author;
  final String? category;
  final String? isbn;
  final int totalCopies;
  final String? shelf;
  final DateTime? createdAt;

  const LibraryBookModel({
    this.id = '',
    required this.title,
    this.author,
    this.category,
    this.isbn,
    this.totalCopies = 1,
    this.shelf,
    this.createdAt,
  });

  factory LibraryBookModel.fromJson(Map<String, dynamic> json) {
    return LibraryBookModel(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      author: _emptyToNull(json['author']),
      category: _emptyToNull(json['category']),
      isbn: _emptyToNull(json['isbn']),
      totalCopies: (json['total_copies'] as num?)?.toInt() ?? 1,
      shelf: _emptyToNull(json['shelf']),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
    );
  }

  static String? _emptyToNull(Object? value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }

  /// Payload for insert/update. `id` is only sent when it is a real
  /// uuid (update path removes it; insert lets the DB generate it).
  Map<String, dynamic> toSupabaseJson() {
    return {
      if (id.isNotEmpty) 'id': id,
      'title': title.trim(),
      'author': _emptyToNull(author),
      'category': _emptyToNull(category),
      'isbn': _emptyToNull(isbn),
      'total_copies': totalCopies < 0 ? 0 : totalCopies,
      'shelf': _emptyToNull(shelf),
    };
  }

  LibraryBookModel copyWith({
    String? id,
    String? title,
    String? author,
    String? category,
    String? isbn,
    int? totalCopies,
    String? shelf,
    DateTime? createdAt,
  }) {
    return LibraryBookModel(
      id: id ?? this.id,
      title: title ?? this.title,
      author: author ?? this.author,
      category: category ?? this.category,
      isbn: isbn ?? this.isbn,
      totalCopies: totalCopies ?? this.totalCopies,
      shelf: shelf ?? this.shelf,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
