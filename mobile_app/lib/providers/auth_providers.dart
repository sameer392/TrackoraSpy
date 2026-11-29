import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/login_result.dart';
import '../services/api_config.dart';
import '../services/auth_api.dart';
import '../services/token_storage.dart';

final dioProvider = Provider<Dio>((ref) {
  return Dio(
    BaseOptions(
      baseUrl: apiBaseUrl,
      headers: const {'Accept': 'application/json'},
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
    ),
  );
});

final authApiProvider = Provider<AuthApi>((ref) {
  return AuthApi(ref.watch(dioProvider));
});

final tokenStorageProvider = Provider<TokenStorage>((ref) {
  return TokenStorage();
});

enum AuthStatus { signedOut, submitting, signedIn }

class AuthState {
  const AuthState({
    required this.status,
    this.userName,
    this.errorMessage,
  });

  const AuthState.signedOut({String? errorMessage})
      : this(status: AuthStatus.signedOut, errorMessage: errorMessage);

  final AuthStatus status;
  final String? userName;
  final String? errorMessage;
}

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() => const AuthState.signedOut();

  /// Signs in and stores the token. Updates [state] with progress and
  /// any error so the UI can react.
  Future<void> login({required String email, required String password}) async {
    state = const AuthState(status: AuthStatus.submitting);
    try {
      final LoginResult result = await ref
          .read(authApiProvider)
          .login(email: email, password: password);
      await ref.read(tokenStorageProvider).saveToken(result.token);
      state = AuthState(
        status: AuthStatus.signedIn,
        userName: result.userName,
      );
    } on InvalidCredentialsException {
      state = const AuthState.signedOut(
        errorMessage: 'The email or password is incorrect.',
      );
    } on AuthNetworkException {
      state = const AuthState.signedOut(
        errorMessage:
            'Could not reach the server. Check your connection and try again.',
      );
    }
  }

  /// Clears the stored token and returns to the signed-out state.
  Future<void> signOut() async {
    await ref.read(tokenStorageProvider).deleteToken();
    state = const AuthState.signedOut();
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
