import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/errors/setup_errors.dart';
import 'package:faiz_ul_kitab/core/ui/atoms/app_button.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';

/// Shared bits for the Phase 6c exams screens: role lookup, the Urdu
/// setup state shown before phase6c_exams_hifz.sql runs, and snackbar
/// helpers. Mirrors the Phase 6a/6b screen patterns.

UserRole? examCurrentRole(BuildContext context) {
  try {
    final state = context.read<AuthBloc>().state;
    return state is AuthenticatedState ? state.user.role : null;
  } catch (_) {
    return null;
  }
}

/// admin / principal — manage exams, subjects, publishing, scale.
bool canManageExams(BuildContext context) {
  final role = examCurrentRole(context);
  return role == UserRole.admin || role == UserRole.principal;
}

/// admin / principal / teacher — marks entry.
bool canEnterMarks(BuildContext context) {
  final role = examCurrentRole(context);
  return role == UserRole.admin ||
      role == UserRole.principal ||
      role == UserRole.teacher;
}

/// Full-screen Urdu setup state naming supabase/phase6c_exams_hifz.sql.
class Phase6cSetupState extends StatelessWidget {
  final VoidCallback? onRetry;

  const Phase6cSetupState({super.key, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.construction_rounded,
                size: 56, color: Colors.orange),
            const SizedBox(height: 16),
            const Text(
              phase6cSetupUrdu,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15),
            ),
            const SizedBox(height: 10),
            const Text(
              phase6cSetupEnglish,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 24),
              AppButton(
                text: 'Retry / دوبارہ کوشش کریں',
                icon: Icons.refresh_rounded,
                onPressed: onRetry,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

void showExamErrorSnackBar(BuildContext context, Object error,
    {String? action}) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(friendlyErrorMessage(error, action: action)),
      backgroundColor: Colors.red,
      duration: const Duration(seconds: 6),
    ),
  );
}

void showExamSuccessSnackBar(BuildContext context, String message) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), backgroundColor: Colors.green),
  );
}

/// yyyy-MM-dd for date fields/labels.
String examDateText(DateTime? date) => date == null
    ? '—'
    : '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';

String examNumText(double value) =>
    value == value.roundToDouble() ? value.toInt().toString() : '$value';
