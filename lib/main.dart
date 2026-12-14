import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/core/config/app_config.dart';
import 'package:faiz_ul_kitab/core/crash/crash_reporting.dart';
import 'package:faiz_ul_kitab/core/push/push_service.dart';
import 'package:faiz_ul_kitab/core/i18n/i18n.dart';
import 'package:faiz_ul_kitab/core/network/supabase_client_service.dart';
import 'package:faiz_ul_kitab/core/router/app_router.dart';
import 'package:faiz_ul_kitab/core/theme/app_theme.dart';
import 'package:faiz_ul_kitab/features/app/presentation/bloc/app_bloc.dart';
import 'package:faiz_ul_kitab/features/app/presentation/bloc/app_event.dart';
import 'package:faiz_ul_kitab/features/app/presentation/bloc/app_state.dart';
import 'package:faiz_ul_kitab/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:faiz_ul_kitab/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_event.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';

Future<void> main() async {
  // Phase 7G: Sentry only when built with --dart-define=SENTRY_DSN=...;
  // otherwise this is a plain run with no reporting.
  await CrashReporting.initAndRun(_bootstrap);
}

Future<void> _bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  final supabaseService = SupabaseClientService(
    supabaseUrl: AppConfig.supabaseUrl,
    supabaseAnonKey: AppConfig.supabaseAnonKey,
  );
  try {
    await supabaseService.initialize();
  } catch (e) {
    debugPrint('Supabase initialization warning: $e');
  }

  final authRepository = AuthRepositoryImpl(
    remoteDataSource:
        AuthRemoteDataSourceImpl(supabaseService: supabaseService),
  );

  // Phase 7E: restore persisted language + theme before the first frame
  // so there is no flash of the wrong language/theme.
  final prefs = await AppPreferences.load();

  // Phase 7F: push is gated behind --dart-define=PUSH_ENABLED=true and
  // a Firebase project (docs/PUSH_SETUP.md). Without them this is a
  // no-op 'not configured' state and Firebase is never touched.
  await PushService.instance.initialize();

  runApp(FaizUlKitabApp(
    authRepository: authRepository,
    initialLanguage: prefs.language,
    initialThemeMode: prefs.themeMode,
  ));
}

class FaizUlKitabApp extends StatefulWidget {
  final AuthRepositoryImpl authRepository;
  final AppLanguage initialLanguage;
  final ThemeMode initialThemeMode;

  const FaizUlKitabApp({
    super.key,
    required this.authRepository,
    this.initialLanguage = AppLanguage.en,
    this.initialThemeMode = ThemeMode.system,
  });

  @override
  State<FaizUlKitabApp> createState() => _FaizUlKitabAppState();
}

class _FaizUlKitabAppState extends State<FaizUlKitabApp> {
  late final AuthBloc _authBloc;
  StreamSubscription<AuthState>? _authSubscription;

  @override
  void initState() {
    super.initState();
    _authBloc = AuthBloc(repository: widget.authRepository)
      ..add(CheckAuthStatusEvent());
    // Register this device for push once signed in (no-op unless push
    // is configured; see docs/PUSH_SETUP.md).
    _authSubscription = _authBloc.stream.listen((state) {
      if (state is AuthenticatedState) {
        unawaited(PushService.instance.registerTokenForCurrentUser());
      }
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _authBloc.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AppBloc>(
          create: (context) => AppBloc(
            initialLanguage: widget.initialLanguage,
            initialThemeMode: widget.initialThemeMode,
          )..add(AppStarted()),
        ),
        BlocProvider<AuthBloc>.value(
          value: _authBloc,
        ),
      ],
      child: BlocBuilder<AppBloc, AppState>(
        builder: (context, state) {
          return LanguageScope(
            language: state.language,
            child: MaterialApp.router(
              title: AppConfig.appName,
              debugShowCheckedModeBanner: false,
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: state.themeMode,
              locale: state.language.locale,
              supportedLocales: const [Locale('en'), Locale('ur')],
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
              ],
              builder: (context, child) => Directionality(
                textDirection: state.language.textDirection,
                child: child ?? const SizedBox.shrink(),
              ),
              routerConfig: AppRouter.createRouter(_authBloc),
            ),
          );
        },
      ),
    );
  }
}
