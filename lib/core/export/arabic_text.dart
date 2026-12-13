/// Arabic-script shaping for PDF output.
///
/// Why this exists: the `pdf` package does not shape Arabic script. With
/// its default build flags (`use_bidi=true`, `use_arabic=false`, see
/// pdf's `options.dart`) it only reorders RTL text from logical to visual
/// order via `bidi.logicalToVisual`; every letter is still drawn with its
/// isolated base glyph, so Urdu words come out as disconnected letters.
/// Its alternative `arabic.convert` presentation-form substitution only
/// runs when the whole app is built with
/// `--dart-define=use_bidi=false --dart-define=use_arabic=true`, and its
/// table does not cover Urdu-specific letters (ٹ ڈ ڑ پ چ ژ گ ں ھ ہ ے).
/// No maintained pub.dev reshaper is compatible with this project's SDK
/// constraint (arabic_reshaper 0.0.1 needs Dart ^3.10.4, pdf_text_shaper
/// needs ^3.13.0 plus native HarfBuzz FFI), so the small reshaper below
/// does the job in-house:
///
///  * each Arabic letter is replaced by its contextual presentation form
///    (isolated / final / initial / medial, Arabic Presentation Forms-A/B),
///    including the lam-alef ligatures;
///  * the result is returned in *visual* order, ready to be drawn
///    left-to-right. Callers must therefore NOT also set
///    `pw.TextDirection.rtl` on shaped text: the pdf package would apply
///    its bidi reordering on top and reverse the text a second time.
///
/// The bundled Amiri font (assets/fonts) contains every presentation form
/// used here; that is why Amiri was chosen over e.g. Scheherazade New,
/// which ships almost no presentation forms.
///
/// Limitations (honest): this is a presentation-form reshaper, not a full
/// OpenType/HarfBuzz shaper. Nastaliq-style stacking, kashida
/// justification and complex mixed-direction paragraphs are out of scope.
/// Mixed text uses a simple heuristic: if the first strong character is
/// Arabic the string is treated as an RTL paragraph (word order reversed,
/// Latin/digit words kept internally left-to-right); otherwise word order
/// is kept and only Arabic words are shaped. That covers the institution
/// / student names, subjects and remarks these PDFs print. Diacritics
/// (harakat) are kept attached to their letter; the pdf package gives
/// them zero advance width.
library;

/// True when [text] contains Arabic-script characters (including Urdu
/// letters and Arabic-Indic digits).
bool containsArabicScript(String text) {
  for (final rune in text.runes) {
    if (_isArabicScriptRune(rune)) return true;
  }
  return false;
}

bool _isArabicScriptRune(int rune) =>
    (rune >= 0x0600 && rune <= 0x06FF) ||
    (rune >= 0x0750 && rune <= 0x077F) ||
    (rune >= 0x08A0 && rune <= 0x08FF) ||
    (rune >= 0xFB50 && rune <= 0xFDFF) ||
    (rune >= 0xFE70 && rune <= 0xFEFF);

/// Shapes [input] for PDF rendering and returns it in visual order.
/// Strings without Arabic script are returned unchanged.
String shapeArabicForPdf(String input) {
  if (!containsArabicScript(input)) return input;

  final rtlParagraph = _firstStrongIsArabic(input);
  // Split into words, keeping the whitespace separators so spacing is
  // preserved (String.split would drop them). In an RTL paragraph the
  // word order is reversed for visual display; separators are single
  // spaces after sanitizing, so reversing the whole token list is
  // equivalent and simpler.
  final tokens = <String>[];
  var index = 0;
  for (final match in RegExp(r'\s+').allMatches(input)) {
    if (match.start > index) tokens.add(input.substring(index, match.start));
    tokens.add(match.group(0)!);
    index = match.end;
  }
  if (index < input.length) tokens.add(input.substring(index));
  final shaped = [for (final token in tokens) _shapeWord(token)];
  return (rtlParagraph ? shaped.reversed : shaped).join();
}

bool _firstStrongIsArabic(String input) {
  for (final rune in input.runes) {
    if (_isArabicLetter(rune)) return true;
    if ((rune >= 0x41 && rune <= 0x5A) || (rune >= 0x61 && rune <= 0x7A)) {
      return false;
    }
  }
  return false;
}

/// Shapes one whitespace-free word. Arabic runs inside the word are
/// shaped and reversed; Latin/digit runs keep their internal order. When
/// a word mixes both, run order is reversed (RTL word) so e.g. an Urdu
/// word with a trailing Latin suffix displays correctly.
String _shapeWord(String word) {
  if (word.isEmpty || !containsArabicScript(word)) return word;

  // Split into runs of Arabic-script vs. other characters. Eastern
  // Arabic digits (۰۱۲۳ / ٠١٢٣) count as "other": numbers are written
  // left-to-right even inside RTL text.
  final runs = <(bool, String)>[];
  final buffer = StringBuffer();
  bool? bufferIsArabic;
  void flush() {
    if (buffer.isNotEmpty) {
      runs.add((bufferIsArabic!, buffer.toString()));
      buffer.clear();
    }
  }

  for (final rune in word.runes) {
    final isArabic = _isArabicScriptRune(rune) && !_isEasternDigit(rune);
    if (bufferIsArabic != null && isArabic != bufferIsArabic) flush();
    bufferIsArabic = isArabic;
    buffer.writeCharCode(rune);
  }
  flush();

  final visualRuns = [
    for (final (isArabic, run) in runs.reversed)
      isArabic ? _shapeArabicRun(run) : run,
  ];
  return visualRuns.join();
}

bool _isEasternDigit(int rune) =>
    (rune >= 0x0660 && rune <= 0x0669) || (rune >= 0x06F0 && rune <= 0x06F9);

bool _isDiacritic(int rune) =>
    (rune >= 0x064B && rune <= 0x065F) ||
    rune == 0x0670 ||
    (rune >= 0x06D6 && rune <= 0x06DC) ||
    (rune >= 0x06DF && rune <= 0x06E4) ||
    (rune >= 0x06E7 && rune <= 0x06E8) ||
    (rune >= 0x06EA && rune <= 0x06ED);

enum _Join { dual, right, none }

class _Unit {
  _Unit(this.base, this.join, {this.ligatureForms});

  /// Base code point (or the lam of a lam-alef ligature).
  final int base;
  final _Join join;

  /// [isolated, final] forms for a lam-alef ligature, else null.
  final List<int>? ligatureForms;

  /// Combining marks that follow the base letter.
  final List<int> marks = [];

  bool blockJoinPrev = false;
  bool blockJoinNext = false;
  bool forceJoinPrev = false;
  bool forceJoinNext = false;
}

/// Shapes a run of Arabic-script characters and returns visual order.
String _shapeArabicRun(String run) {
  final units = <_Unit>[];
  final runes = run.runes.toList();

  for (var i = 0; i < runes.length; i++) {
    final rune = runes[i];
    if (_isDiacritic(rune)) {
      if (units.isNotEmpty) {
        units.last.marks.add(rune);
      } else {
        units.add(_Unit(rune, _Join.none));
      }
      continue;
    }
    if (rune == 0x200C) {
      // ZWNJ: breaks joining on both sides, itself invisible.
      if (units.isNotEmpty) units.last.blockJoinNext = true;
      units.add(_Unit(-1, _Join.none)..blockJoinPrev = true);
      continue;
    }
    if (rune == 0x200D) {
      // ZWJ: forces joining on both sides, itself invisible.
      if (units.isNotEmpty) units.last.forceJoinNext = true;
      units.add(_Unit(-2, _Join.none)..forceJoinPrev = true);
      continue;
    }
    // Lam-alef ligature: ل followed by an alef variant.
    if (rune == 0x0644 && i + 1 < runes.length) {
      final ligature = _lamAlefForms[runes[i + 1]];
      if (ligature != null) {
        units.add(_Unit(rune, _Join.right, ligatureForms: ligature));
        i++;
        continue;
      }
    }
    units.add(_Unit(rune, _joinType(rune)));
  }

  bool joinsPrev(int index) {
    final unit = units[index];
    if (unit.blockJoinPrev || unit.join == _Join.none) return false;
    if (unit.forceJoinPrev) return true;
    if (index == 0) return false;
    final prev = units[index - 1];
    if (prev.blockJoinNext) return false;
    if (prev.forceJoinNext) return true;
    return prev.join == _Join.dual;
  }

  bool joinsNext(int index) {
    final unit = units[index];
    if (unit.blockJoinNext || unit.join != _Join.dual) return false;
    if (unit.forceJoinNext) return true;
    if (index + 1 >= units.length) return false;
    final next = units[index + 1];
    if (next.blockJoinPrev || next.join == _Join.none) return false;
    return true;
  }

  final visual = StringBuffer();
  for (var i = units.length - 1; i >= 0; i--) {
    final unit = units[i];
    if (unit.base < 0) continue; // ZWJ/ZWNJ marker
    final prev = joinsPrev(i);
    final next = joinsNext(i);
    final int form;
    if (unit.ligatureForms != null) {
      form = prev ? unit.ligatureForms![1] : unit.ligatureForms![0];
    } else {
      final forms = _presentationForms[unit.base];
      if (forms == null) {
        form = unit.base; // unknown letter: draw its base glyph
      } else if (prev && next) {
        form = forms[3] ?? forms[1] ?? forms[0]!;
      } else if (prev) {
        form = forms[1] ?? forms[0]!;
      } else if (next) {
        form = forms[2] ?? forms[0]!;
      } else {
        form = forms[0]!;
      }
    }
    visual.writeCharCode(form);
    for (final mark in unit.marks) {
      visual.writeCharCode(mark);
    }
  }
  return visual.toString();
}

bool _isArabicLetter(int rune) => _presentationForms.containsKey(rune);

_Join _joinType(int rune) {
  if (rune == 0x0640) return _Join.dual; // tatweel
  if (_dualJoining.contains(rune)) return _Join.dual;
  if (_rightJoining.contains(rune)) return _Join.right;
  return _Join.none;
}

/// Letters that join on both sides.
const _dualJoining = <int>{
  0x0626, // ئ
  0x0628, 0x062A, 0x062B, 0x062C, 0x062D, 0x062E, // ب ت ث ج ح خ
  0x0633, 0x0634, 0x0635, 0x0636, 0x0637, 0x0638, // س ش ص ض ط ظ
  0x0639, 0x063A, // ع غ
  0x0641, 0x0642, 0x0643, 0x0644, 0x0645, 0x0646, 0x0647, 0x064A,
  // ف ق ك ل م ن ه ي
  0x067E, // پ
  0x0686, // چ
  0x06A9, // ک (keheh, Urdu kaf)
  0x06AF, // گ
  0x06BE, // ھ (heh doachashmee)
  0x06C1, // ہ (heh goal)
  0x06CC, // ی (Farsi yeh, Urdu yeh)
};

/// Letters that join to the preceding letter only.
const _rightJoining = <int>{
  0x0622, 0x0623, 0x0624, 0x0625, 0x0627, // آ أ ؤ إ ا
  0x0629, // ة
  0x062F, 0x0630, 0x0631, 0x0632, // د ذ ر ز
  0x0648, 0x0649, // و ى
  0x0671, // ٱ
  0x0679, // ٹ
  0x0688, // ڈ
  0x0691, // ڑ
  0x0698, // ژ
  0x06BA, // ں
  0x06C0, // ۀ
  0x06D2, // ے
  0x06D3, // ۓ
};

/// Lam + alef variant -> [isolated, final] ligature forms.
const _lamAlefForms = <int, List<int>>{
  0x0622: [0xFEF5, 0xFEF6], // لآ
  0x0623: [0xFEF7, 0xFEF8], // لأ
  0x0625: [0xFEF9, 0xFEFA], // لإ
  0x0627: [0xFEFB, 0xFEFC], // لا
};

/// Base letter -> [isolated, final, initial, medial] presentation forms
/// (null where the form does not exist). All forms are present in the
/// bundled Amiri Regular/Bold fonts (verified against their cmap).
const _presentationForms = <int, List<int?>>{
  0x0621: [0xFE80, null, null, null], // ء
  0x0622: [0xFE81, 0xFE82, null, null], // آ
  0x0623: [0xFE83, 0xFE84, null, null], // أ
  0x0624: [0xFE85, 0xFE86, null, null], // ؤ
  0x0625: [0xFE87, 0xFE88, null, null], // إ
  0x0626: [0xFE89, 0xFE8A, 0xFE8B, 0xFE8C], // ئ
  0x0627: [0xFE8D, 0xFE8E, null, null], // ا
  0x0628: [0xFE8F, 0xFE90, 0xFE91, 0xFE92], // ب
  0x0629: [0xFE93, 0xFE94, null, null], // ة
  0x062A: [0xFE95, 0xFE96, 0xFE97, 0xFE98], // ت
  0x062B: [0xFE99, 0xFE9A, 0xFE9B, 0xFE9C], // ث
  0x062C: [0xFE9D, 0xFE9E, 0xFE9F, 0xFEA0], // ج
  0x062D: [0xFEA1, 0xFEA2, 0xFEA3, 0xFEA4], // ح
  0x062E: [0xFEA5, 0xFEA6, 0xFEA7, 0xFEA8], // خ
  0x062F: [0xFEA9, 0xFEAA, null, null], // د
  0x0630: [0xFEAB, 0xFEAC, null, null], // ذ
  0x0631: [0xFEAD, 0xFEAE, null, null], // ر
  0x0632: [0xFEAF, 0xFEB0, null, null], // ز
  0x0633: [0xFEB1, 0xFEB2, 0xFEB3, 0xFEB4], // س
  0x0634: [0xFEB5, 0xFEB6, 0xFEB7, 0xFEB8], // ش
  0x0635: [0xFEB9, 0xFEBA, 0xFEBB, 0xFEBC], // ص
  0x0636: [0xFEBD, 0xFEBE, 0xFEBF, 0xFEC0], // ض
  0x0637: [0xFEC1, 0xFEC2, 0xFEC3, 0xFEC4], // ط
  0x0638: [0xFEC5, 0xFEC6, 0xFEC7, 0xFEC8], // ظ
  0x0639: [0xFEC9, 0xFECA, 0xFECB, 0xFECC], // ع
  0x063A: [0xFECD, 0xFECE, 0xFECF, 0xFED0], // غ
  0x0641: [0xFED1, 0xFED2, 0xFED3, 0xFED4], // ف
  0x0642: [0xFED5, 0xFED6, 0xFED7, 0xFED8], // ق
  0x0643: [0xFED9, 0xFEDA, 0xFEDB, 0xFEDC], // ك
  0x0644: [0xFEDD, 0xFEDE, 0xFEDF, 0xFEE0], // ل
  0x0645: [0xFEE1, 0xFEE2, 0xFEE3, 0xFEE4], // م
  0x0646: [0xFEE5, 0xFEE6, 0xFEE7, 0xFEE8], // ن
  0x0647: [0xFEE9, 0xFEEA, 0xFEEB, 0xFEEC], // ه
  0x0648: [0xFEED, 0xFEEE, null, null], // و
  0x0649: [0xFEEF, 0xFEF0, null, null], // ى
  0x064A: [0xFEF1, 0xFEF2, 0xFEF3, 0xFEF4], // ي
  0x0671: [0xFB50, 0xFB51, null, null], // ٱ
  0x0679: [0xFB66, 0xFB67, 0xFB68, 0xFB69], // ٹ
  0x067E: [0xFB56, 0xFB57, 0xFB58, 0xFB59], // پ
  0x0686: [0xFB7A, 0xFB7B, 0xFB7C, 0xFB7D], // چ
  0x0688: [0xFB88, 0xFB89, null, null], // ڈ
  0x0691: [0xFB8C, 0xFB8D, null, null], // ڑ
  0x0698: [0xFB8A, 0xFB8B, null, null], // ژ
  0x06A9: [0xFB8E, 0xFB8F, 0xFB90, 0xFB91], // ک
  0x06AF: [0xFB92, 0xFB93, 0xFB94, 0xFB95], // گ
  0x06BA: [0xFB9E, 0xFB9F, null, null], // ں
  0x06BE: [0xFBAA, 0xFBAB, 0xFBAC, 0xFBAD], // ھ
  0x06C0: [0xFBA4, 0xFBA5, null, null], // ۀ
  0x06C1: [0xFBA6, 0xFBA7, 0xFBA8, 0xFBA9], // ہ
  0x06CC: [0xFBFC, 0xFBFD, 0xFBFE, 0xFBFF], // ی
  0x06D2: [0xFBAE, 0xFBAF, null, null], // ے
};
