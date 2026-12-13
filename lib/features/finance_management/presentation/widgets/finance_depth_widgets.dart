import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/core/errors/friendly_error.dart';
import 'package:faiz_ul_kitab/core/errors/setup_errors.dart';
import 'package:faiz_ul_kitab/core/ui/atoms/app_button.dart';
import 'package:faiz_ul_kitab/features/auth/domain/entities/user_profile.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';

/// Shared bits for the Phase 6b finance/payroll screens: role lookup,
/// the Urdu setup state shown before phase6b_finance.sql runs, and
/// snackbar helpers. Mirrors the Phase 6a structure screen patterns.

UserRole? currentRole(BuildContext context) {
  try {
    final state = context.read<AuthBloc>().state;
    return state is AuthenticatedState ? state.user.role : null;
  } catch (_) {
    // No AuthBloc in scope (tests/previews): treat as no manage role.
    return null;
  }
}

/// admin / principal / accountant — the finance-manage trio.
bool canManageFinance(BuildContext context) {
  final role = currentRole(context);
  return role == UserRole.admin ||
      role == UserRole.principal ||
      role == UserRole.accountant;
}

/// admin / principal — payroll manage (accountant is read-only).
bool canManagePayroll(BuildContext context) {
  final role = currentRole(context);
  return role == UserRole.admin || role == UserRole.principal;
}

bool isAdmin(BuildContext context) => currentRole(context) == UserRole.admin;

/// Full-screen Urdu setup state naming supabase/phase6b_finance.sql.
class Phase6bSetupState extends StatelessWidget {
  final VoidCallback? onRetry;

  const Phase6bSetupState({super.key, this.onRetry});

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
              phase6bSetupUrdu,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15),
            ),
            const SizedBox(height: 10),
            const Text(
              phase6bSetupEnglish,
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

/// Inline setup banner (for sections inside an otherwise working
/// screen, e.g. late-fine settings or overview extras).
class Phase6bSetupBanner extends StatelessWidget {
  const Phase6bSetupBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        border: Border.all(color: Colors.orange.shade300),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: Colors.orange),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              '$phase6bSetupUrdu\n$phase6bSetupEnglish',
              style: TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

void showErrorSnackBar(BuildContext context, Object error, {String? action}) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(friendlyErrorMessage(error, action: action)),
      backgroundColor: Colors.red,
    ),
  );
}

void showSuccessSnackBar(BuildContext context, String message) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), backgroundColor: Colors.green),
  );
}

/// Parses a typed amount ('5,000' ok); null when blank/invalid.
double? parseAmount(String text) {
  final cleaned = text.trim().replaceAll(',', '');
  if (cleaned.isEmpty) return null;
  return double.tryParse(cleaned);
}

String amountText(double value) => value == 0
    ? ''
    : value.toStringAsFixed(value == value.roundToDouble() ? 0 : 2);

/// yyyy-MM-dd for date fields.
String dateOnlyText(DateTime date) => '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// Reason prompt dialog (manual discount, fine waive, reversal).
/// Returns the trimmed reason, or null when cancelled. [required]
/// blocks saving with an empty reason.
Future<String?> showReasonDialog(
  BuildContext context, {
  required String title,
  String label = 'Reason / وجہ',
  bool required = true,
  String confirmText = 'Save / محفوظ کریں',
}) {
  final controller = TextEditingController();
  final formKey = GlobalKey<FormState>();
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Form(
        key: formKey,
        child: TextFormField(
          controller: controller,
          decoration: InputDecoration(labelText: label),
          maxLines: 2,
          validator: (value) =>
              required && (value == null || value.trim().isEmpty)
                  ? 'Reason is required / وجہ لکھنا ضروری ہے'
                  : null,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            if (!(formKey.currentState?.validate() ?? false)) return;
            Navigator.of(dialogContext).pop(controller.text.trim());
          },
          child: Text(confirmText),
        ),
      ],
    ),
  );
}
