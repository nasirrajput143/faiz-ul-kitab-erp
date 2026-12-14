import 'package:flutter/widgets.dart';

import 'app_strings.dart';

/// Phase 7E: app UI language.
///
/// First-run default is [AppLanguage.en] (existing users see no surprise
/// change); the user switches to Urdu from Settings or the drawer and the
/// choice is persisted (see app_preferences.dart).
///
/// Numbers keep Western digits (0-9) in both languages — that is what
/// Pakistani madrasa/school apps and fee receipts normally show, and it
/// keeps amounts, phone numbers and roll numbers unambiguous.
enum AppLanguage {
  en,
  ur;

  String get code => name;

  Locale get locale => Locale(code);

  bool get isRtl => this == AppLanguage.ur;

  TextDirection get textDirection =>
      isRtl ? TextDirection.rtl : TextDirection.ltr;

  /// Name of the language in itself, for the language picker.
  String get nativeLabel => this == AppLanguage.ur ? 'اردو' : 'English';

  static AppLanguage fromCode(String? code) =>
      code == 'ur' ? AppLanguage.ur : AppLanguage.en;
}

/// Carries the current [AppLanguage] down the tree.
///
/// Provided in main.dart inside the AppBloc builder, above
/// MaterialApp.router, so every page (including dialogs, which are built
/// inside the Navigator) can read it. When no scope is present (widget
/// tests, isolated previews) lookups fall back to English instead of
/// crashing.
class LanguageScope extends InheritedWidget {
  final AppLanguage language;

  const LanguageScope({
    super.key,
    required this.language,
    required super.child,
  });

  static AppLanguage of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LanguageScope>()?.language ??
      AppLanguage.en;

  @override
  bool updateShouldNotify(LanguageScope oldWidget) =>
      oldWidget.language != language;
}

extension AppLanguageContext on BuildContext {
  /// Current UI language (English when no [LanguageScope] is present).
  AppLanguage get language => LanguageScope.of(this);

  bool get isUrdu => language == AppLanguage.ur;

  /// Translate [key] using the AppStrings table.
  ///
  /// Usage for other screens (coordinator applies these):
  ///   Text(context.tr('students'))
  ///   AppBar(title: Text(context.tr('attendance')))
  /// Unknown keys fall back to English, then to the key itself, so a
  /// missing entry is visible but never crashes.
  String tr(String key) => AppStrings.lookup(key, language);
}
