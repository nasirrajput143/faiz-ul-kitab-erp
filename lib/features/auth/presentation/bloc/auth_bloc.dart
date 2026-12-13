import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:faiz_ul_kitab/features/auth/domain/repositories/auth_repository.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_event.dart';
import 'package:faiz_ul_kitab/features/auth/presentation/bloc/auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepository repository;

  AuthBloc({required this.repository}) : super(AuthInitial()) {
    on<CheckAuthStatusEvent>(_onCheckAuthStatus);
    on<SignInEvent>(_onSignIn);
    on<SignOutEvent>(_onSignOut);
  }

  void _onCheckAuthStatus(
      CheckAuthStatusEvent event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final user = await repository.getCurrentUser();
      if (user != null) {
        emit(AuthenticatedState(user));
      } else {
        emit(UnauthenticatedState());
      }
    } catch (e) {
      emit(AuthErrorState('Authentication check failed: ${e.toString()}'));
    }
  }

  void _onSignIn(SignInEvent event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final user = await repository.signInWithEmail(
        email: event.email,
        password: event.password,
      );
      emit(AuthenticatedState(user));
    } catch (e) {
      emit(AuthErrorState('Sign in failed: ${e.toString()}'));
    }
  }

  void _onSignOut(SignOutEvent event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      await repository.signOut();
      emit(UnauthenticatedState());
    } catch (e) {
      emit(AuthErrorState('Sign out failed: ${e.toString()}'));
    }
  }
}
