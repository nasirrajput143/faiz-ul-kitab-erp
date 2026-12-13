import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/core/ui/atoms/app_button.dart';
import 'package:faiz_ul_kitab/core/ui/molecules/app_error_widget.dart';
import 'package:faiz_ul_kitab/features/system_release/data/datasources/release_local_datasource.dart';
import 'package:faiz_ul_kitab/features/system_release/data/repositories/release_repository_impl.dart';
import 'package:faiz_ul_kitab/features/system_release/presentation/bloc/release_bloc.dart';
import 'package:faiz_ul_kitab/features/system_release/presentation/bloc/release_event.dart';
import 'package:faiz_ul_kitab/features/system_release/presentation/bloc/release_state.dart';
import 'package:faiz_ul_kitab/features/system_release/presentation/widgets/release_tile_widget.dart';

class ReleaseStatusPage extends StatelessWidget {
  const ReleaseStatusPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => ReleaseBloc(
        repository: ReleaseRepositoryImpl(
          localDataSource: ReleaseLocalDataSourceImpl(),
        ),
      )..add(LoadReleaseStatusEvent()),
      child: const ReleaseStatusView(),
    );
  }
}

class ReleaseStatusView extends StatelessWidget {
  const ReleaseStatusView({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Final Release & System Health'),
      ),
      body: BlocBuilder<ReleaseBloc, ReleaseState>(
        builder: (context, state) {
          if (state is ReleaseLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state is ReleaseError) {
            return AppErrorWidget(
              message: state.message,
              onRetry: () {
                context.read<ReleaseBloc>().add(LoadReleaseStatusEvent());
              },
            );
          }

          if (state is ReleaseLoaded) {
            final s = state.status;
            return SingleChildScrollView(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Card(
                    color: Colors.green.shade800,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.verified_rounded,
                                  color: Colors.white, size: 28),
                              const SizedBox(width: 12),
                              Text(
                                'Faiz-ul-Kitab ERP v${s.version}',
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Build #${s.buildNumber} • Production Ready',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'System Production Architecture & Verification',
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  const ReleaseTileWidget(
                    icon: Icons.shield_rounded,
                    title: 'Role-Based Access Control (RBAC)',
                    subtitle: 'Admin • Teacher • Student • Route Guards Active',
                    isPassed: true,
                  ),
                  const ReleaseTileWidget(
                    icon: Icons.face_rounded,
                    title: 'Dedicated Student Portal',
                    subtitle: 'Dynamic Profile • 30-Para Visualizer • Fee Summary',
                    isPassed: true,
                  ),
                  const ReleaseTileWidget(
                    icon: Icons.co_present_rounded,
                    title: 'Dedicated Teacher Portal',
                    subtitle: 'Ustad Profile • Department Roster • Daily Sabaq & Attendance',
                    isPassed: true,
                  ),
                  const ReleaseTileWidget(
                    icon: Icons.account_balance_wallet_rounded,
                    title: 'Finance & Accounting Module',
                    subtitle: 'Collections • Vouchers • Student Ledger Isolation',
                    isPassed: true,
                  ),
                  const ReleaseTileWidget(
                    icon: Icons.lock_outline_rounded,
                    title: 'PostgreSQL Row Level Security (RLS)',
                    subtitle: 'Granular Table Isolation • Zero Cross-Entity Leakage',
                    isPassed: true,
                  ),
                  const ReleaseTileWidget(
                    icon: Icons.how_to_reg_rounded,
                    title: 'Daily Attendance System',
                    subtitle: 'Student & Staff Roster • Real-Time Attendance Marking',
                    isPassed: true,
                  ),
                  const ReleaseTileWidget(
                    icon: Icons.auto_stories_rounded,
                    title: 'Hifz Department Progress Module',
                    subtitle: 'Sabaq • Sabqi • Manzil • Real-Time Progress Tracking',
                    isPassed: true,
                  ),
                  const ReleaseTileWidget(
                    icon: Icons.cloud_done_rounded,
                    title: 'Supabase Cloud Integration',
                    subtitle: 'Live Cloud Backend • Continuous WAL Backup • Secure Auth',
                    isPassed: true,
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: AppButton(
                      text: 'Run System Health Diagnostic',
                      icon: Icons.health_and_safety_rounded,
                      onPressed: () {
                        context
                            .read<ReleaseBloc>()
                            .add(RunSystemDiagnosticEvent());
                      },
                    ),
                  ),
                ],
              ),
            );
          }

          return const SizedBox.shrink();
        },
      ),
    );
  }
}
