import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:faiz_ul_kitab/core/i18n/i18n.dart';
import 'package:faiz_ul_kitab/core/utils/hijri_date.dart';
import 'package:faiz_ul_kitab/features/app/presentation/bloc/app_bloc.dart';
import 'package:faiz_ul_kitab/features/app/presentation/bloc/app_event.dart';
import 'package:faiz_ul_kitab/features/app/presentation/bloc/app_state.dart';

void main() {
  group('Hijri conversion (tabular civil calendar)', () {
    // Known dates the arithmetic calendar agrees with Umm al-Qura on.
    // Documented tolerance: ±1 day vs Umm al-Qura / local moon sighting
    // (see hijri_date.dart); e.g. 1 Muharram 1446 was 7 Jul 2024 in
    // Umm al-Qura but the tabular calendar gives 8 Jul 2024.
    test('Ramadan starts', () {
      expect(HijriDate.fromGregorian(DateTime(2024, 3, 11)),
          const HijriDate(1445, 9, 1));
      expect(HijriDate.fromGregorian(DateTime(2025, 3, 1)),
          const HijriDate(1446, 9, 1));
      expect(HijriDate.fromGregorian(DateTime(2026, 2, 18)),
          const HijriDate(1447, 9, 1));
    });

    test('other known dates', () {
      expect(HijriDate.fromGregorian(DateTime(2023, 7, 19)),
          const HijriDate(1445, 1, 1)); // 1 Muharram 1445
      expect(HijriDate.fromGregorian(DateTime(2024, 4, 10)),
          const HijriDate(1445, 10, 1)); // Eid al-Fitr 1445
      // Tabular value; Umm al-Qura 1 Muharram 1446 = 7 Jul 2024 (±1 day).
      expect(HijriDate.fromGregorian(DateTime(2024, 7, 8)),
          const HijriDate(1446, 1, 1));
    });

    test('round-trips Gregorian -> Hijri -> Gregorian', () {
      for (final d in [
        DateTime.utc(2024, 3, 11),
        DateTime.utc(2026, 12, 14),
        DateTime.utc(2000, 1, 1),
        DateTime.utc(2030, 6, 15),
      ]) {
        expect(HijriDate.fromGregorian(d).toGregorian(), d);
      }
    });

    test('month lengths and leap years', () {
      expect(HijriDate.daysInMonth(1445, 9), 30); // Ramadan
      expect(HijriDate.daysInMonth(1445, 10), 29); // Shawwal
      expect(HijriDate.daysInYear(1445), 355); // leap in 30-year cycle
      expect(HijriDate.daysInYear(1446), 354);
    });

    test('formatting in Urdu and English', () {
      const h = HijriDate(1447, 3, 12);
      expect(h.formatUrdu(), '12 ربیع الاول 1447ھ');
      expect(h.formatEnglish(), '12 Rabi al-Awwal 1447 AH');
      expect(formatGregorianDate(DateTime(2026, 12, 14), AppLanguage.en),
          '14 December 2026');
      expect(formatGregorianDate(DateTime(2026, 12, 14), AppLanguage.ur),
          '14 دسمبر 2026');
    });
  });

  group('AppStrings table', () {
    test('has 120+ keys, every key has non-empty en + ur', () {
      expect(AppStrings.table.length, greaterThanOrEqualTo(120));
      for (final entry in AppStrings.table.entries) {
        expect(entry.value.en.trim(), isNotEmpty, reason: entry.key);
        expect(entry.value.ur.trim(), isNotEmpty, reason: entry.key);
      }
    });

    test('lookup returns the right language and falls back safely', () {
      expect(AppStrings.lookup('students', AppLanguage.en), 'Students');
      expect(AppStrings.lookup('students', AppLanguage.ur), 'طلباء');
      expect(AppStrings.lookup('collect_fee', AppLanguage.ur), 'فیس وصول کریں');
      expect(AppStrings.lookup('no_such_key', AppLanguage.ur), 'no_such_key');
    });
  });

  group('language + theme persistence', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('defaults are English + system theme', () async {
      final prefs = await AppPreferences.load();
      expect(prefs.language, AppLanguage.en);
      expect(prefs.themeMode, ThemeMode.system);
    });

    test('round-trips through shared_preferences', () async {
      await AppPreferences.saveLanguage(AppLanguage.ur);
      await AppPreferences.saveThemeMode(ThemeMode.dark);
      final prefs = await AppPreferences.load();
      expect(prefs.language, AppLanguage.ur);
      expect(prefs.themeMode, ThemeMode.dark);

      final raw = await SharedPreferences.getInstance();
      expect(raw.getString('app_language'), 'ur');
      expect(raw.getString('app_theme_mode'), 'dark');
    });

    test('AppBloc applies initial values and persists changes', () async {
      final bloc = AppBloc(
        initialLanguage: AppLanguage.ur,
        initialThemeMode: ThemeMode.dark,
      );
      expect(bloc.state.language, AppLanguage.ur);
      expect(bloc.state.themeMode, ThemeMode.dark);
      expect(bloc.state.locale, 'ur');

      bloc.add(const AppLanguageChanged(AppLanguage.en));
      bloc.add(const AppThemeModeChanged(ThemeMode.light));
      await expectLater(
        bloc.stream,
        emitsInOrder([
          isA<AppState>().having((s) => s.language, 'language', AppLanguage.en),
          isA<AppState>().having((s) => s.themeMode, 'theme', ThemeMode.light),
        ]),
      );
      // Persistence is fire-and-forget in the bloc; let it land.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final prefs = await AppPreferences.load();
      expect(prefs.language, AppLanguage.en);
      expect(prefs.themeMode, ThemeMode.light);
      await bloc.close();
    });
  });

  group('widgets', () {
    testWidgets('context.tr + RTL follow LanguageScope', (tester) async {
      Widget app(AppLanguage language) => LanguageScope(
            language: language,
            child: MaterialApp(
              builder: (context, child) => Directionality(
                textDirection: language.textDirection,
                child: child!,
              ),
              home: Builder(
                builder: (context) => Scaffold(
                  body: Text(context.tr('students')),
                ),
              ),
            ),
          );

      await tester.pumpWidget(app(AppLanguage.en));
      expect(find.text('Students'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.text('Students'))),
        TextDirection.ltr,
      );

      await tester.pumpWidget(app(AppLanguage.ur));
      expect(find.text('طلباء'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.text('طلباء'))),
        TextDirection.rtl,
      );
    });

    testWidgets('HijriDateLabel shows Gregorian + Hijri', (tester) async {
      await tester.pumpWidget(
        LanguageScope(
          language: AppLanguage.ur,
          child: MaterialApp(
            home: Scaffold(
              body: HijriDateLabel(date: DateTime(2024, 3, 11)),
            ),
          ),
        ),
      );
      expect(find.text('11 مارچ 2024 • 1 رمضان المبارک 1445ھ'), findsOneWidget);
    });

    testWidgets('language toggle through AppBloc rebuilds strings',
        (tester) async {
      final bloc = AppBloc();
      addTearDown(bloc.close);
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        BlocProvider<AppBloc>.value(
          value: bloc,
          child: BlocBuilder<AppBloc, AppState>(
            builder: (context, state) => LanguageScope(
              language: state.language,
              child: MaterialApp(
                home: Builder(
                  builder: (context) => Scaffold(
                    body: Text(context.tr('attendance')),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.text('Attendance'), findsOneWidget);
      bloc.add(const AppLanguageChanged(AppLanguage.ur));
      await tester.pump();
      expect(find.text('حاضری'), findsOneWidget);
    });
  });
}
