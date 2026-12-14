import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';

/// Signed-in role + user id from the AuthBloc, the same way the
/// notices page reads it. Guarded: widgets reused outside the bloc
/// scope (or in tests) get an empty role / null id instead of a throw,
/// which the audience logic treats as "All audience only".
({String role, String? userId}) currentRoleAndUserId(BuildContext context) {
  try {
    final authState = context.read<AuthBloc>().state;
    if (authState is AuthenticatedState) {
      return (role: authState.user.role.name, userId: authState.user.id);
    }
  } catch (_) {
    // No AuthBloc above this widget.
  }
  return (role: '', userId: null);
}

bool isAdminOrPrincipal(String role) =>
    role.toLowerCase() == 'admin' || role.toLowerCase() == 'principal';

/// EN / Urdu label for a calendar event type.
String eventTypeLabel(String eventType) {
  switch (eventType.toLowerCase()) {
    case 'holiday':
      return 'Holiday / چھٹی';
    case 'exam':
      return 'Exam / امتحان';
    default:
      return 'Event / پروگرام';
  }
}

Color eventTypeColor(String eventType) {
  switch (eventType.toLowerCase()) {
    case 'holiday':
      return Colors.red.shade700;
    case 'exam':
      return Colors.purple.shade700;
    default:
      return Colors.teal.shade700;
  }
}

/// EN / Urdu label for a leave type.
String leaveTypeLabel(String leaveType) {
  switch (leaveType.toLowerCase()) {
    case 'sick':
      return 'Sick / بیماری';
    case 'casual':
      return 'Casual / اتفاقی';
    case 'urgent':
      return 'Urgent / ضروری';
    default:
      return 'Other / دیگر';
  }
}

/// EN / Urdu label for a leave status.
String leaveStatusLabel(String status) {
  switch (status.toLowerCase()) {
    case 'approved':
      return 'Approved / منظور';
    case 'rejected':
      return 'Rejected / مسترد';
    default:
      return 'Pending / زیرِ غور';
  }
}

Color leaveStatusColor(String status) {
  switch (status.toLowerCase()) {
    case 'approved':
      return Colors.green.shade700;
    case 'rejected':
      return Colors.red.shade700;
    default:
      return Colors.amber.shade900;
  }
}
