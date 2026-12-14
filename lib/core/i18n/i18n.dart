/// Phase 7E i18n barrel.
///
/// Coordinator usage on other screens:
///   import 'package:faiz_ul_kitab/core/i18n/i18n.dart';
///   Text(context.tr('students'))            // طلباء / Students
///   Text(context.tr('collect_fee'))         // فیس وصول کریں / Collect Fee
/// Add missing vocabulary to app_strings.dart (both languages) first.
/// RTL flips automatically when Urdu is selected (Directionality is set
/// in main.dart); prefer EdgeInsetsDirectional / AlignmentDirectional in
/// new layout code so padding mirrors correctly.
library;

export 'app_language.dart';
export 'app_preferences.dart';
export 'app_strings.dart';
