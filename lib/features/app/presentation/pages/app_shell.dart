import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:faiz_ul_kitab/core/push/push_service.dart';
import 'package:faiz_ul_kitab/core/push/push_status_widget.dart';
import 'package:faiz_ul_kitab/core/router/route_names.dart';
import 'package:faiz_ul_kitab/core/ui/organisms/app_drawer.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';

class AppShell extends StatefulWidget {
  final Widget child;
  const AppShell({super.key, required this.child});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  StreamSubscription<dynamic>? _pushSubscription;

  @override
  void initState() {
    super.initState();
    // Foreground push messages show an in-app banner (no-op stream
    // when push is not configured).
    _pushSubscription =
        PushService.instance.foregroundMessages.listen((message) {
      if (mounted) showPushForegroundBanner(context, message);
    });
  }

  @override
  void dispose() {
    _pushSubscription?.cancel();
    super.dispose();
  }

  String _getHomePathForCurrentRole(BuildContext context) {
    final authState = context.read<AuthBloc>().state;
    if (authState is AuthenticatedState) {
      switch (authState.user.role) {
        case UserRole.teacher:
          return RouteNames.teacherPortalPath;
        case UserRole.student:
          return RouteNames.studentPortalPath;
        case UserRole.parent:
          return RouteNames.parentPortalPath;
        case UserRole.admin:
        case UserRole.principal:
        case UserRole.accountant:
          return RouteNames.dashboardPath;
      }
    }
    return RouteNames.dashboardPath;
  }

  bool _isRootLocation(String location, BuildContext context) {
    final homePath = _getHomePathForCurrentRole(context);
    return location == homePath ||
        location == RouteNames.dashboardPath ||
        location == RouteNames.teacherPortalPath ||
        location == RouteNames.studentPortalPath ||
        location == RouteNames.parentPortalPath;
  }

  @override
  Widget build(BuildContext context) {
    final currentLocation = GoRouterState.of(context).matchedLocation;
    final isRoot = _isRootLocation(currentLocation, context);

    return PopScope(
      canPop: isRoot,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          if (context.canPop()) {
            context.pop();
          } else {
            final homePath = _getHomePathForCurrentRole(context);
            context.go(homePath);
          }
        }
      },
      child: Scaffold(
        drawer: const AppDrawer(),
        body: SafeArea(
          child: widget.child,
        ),
      ),
    );
  }
}
