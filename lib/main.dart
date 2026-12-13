import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/core/config/app_config.dart';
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

void main() async {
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

  runApp(FaizUlKitabApp(authRepository: authRepository));
}

class FaizUlKitabApp extends StatefulWidget {
  final AuthRepositoryImpl authRepository;

  const FaizUlKitabApp({
    super.key,
    required this.authRepository,
  });

  @override
  State<FaizUlKitabApp> createState() => _FaizUlKitabAppState();
}

class _FaizUlKitabAppState extends State<FaizUlKitabApp> {
  late final AuthBloc _authBloc;

  @override
  void initState() {
    super.initState();
    _authBloc = AuthBloc(repository: widget.authRepository)
      ..add(CheckAuthStatusEvent());
  }

  @override
  void dispose() {
    _authBloc.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AppBloc>(
          create: (context) => AppBloc()..add(AppStarted()),
        ),
        BlocProvider<AuthBloc>.value(
          value: _authBloc,
        ),
      ],
      child: BlocBuilder<AppBloc, AppState>(
        builder: (context, state) {
          return MaterialApp.router(
            title: AppConfig.appName,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: state.themeMode,
            routerConfig: AppRouter.createRouter(_authBloc),
          );
        },
      ),
    );
  }
}
