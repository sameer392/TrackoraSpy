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

enum AuthStatus { restoring, signedOut, submitting, signedIn }

class AuthState {
  const AuthState({
    required this.status,
    this.userName,
    this.userEmail,
    this.userId,
    this.errorMessage,
  });

  const AuthState.signedOut({String? errorMessage})
      : this(status: AuthStatus.signedOut, errorMessage: errorMessage);

  final AuthStatus status;
  final String? userName;
  final String? userEmail;
  final int? userId;
  final String? errorMessage;
}

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    // Check any saved token in the background. Until that finishes the app
    // shows a splash screen instead of the login form.
    Future.microtask(_restoreSession);
    return const AuthState(status: AuthStatus.restoring);
  }

  /// Signs the user back in if the saved token is still accepted.
  ///
  /// A rejected token is deleted. If the server cannot be reached, the token
  /// is kept and the login screen is shown so the user can try again later.
  Future<void> _restoreSession() async {
    final storage = ref.read(tokenStorageProvider);
    final token = await storage.readToken();
    if (token == null) {
      state = const AuthState.signedOut();
      return;
    }
    try {
      final user = await ref
          .read(authApiProvider)
          .currentUser(token: token);
      state = AuthState(
        status: AuthStatus.signedIn,
        userName: user.name,
        userEmail: user.email,
        userId: user.id,
      );
    } on SessionExpiredException {
      await storage.deleteToken();
      state = const AuthState.signedOut(
        errorMessage: 'Your session has expired. Please sign in again.',
      );
    } on AuthNetworkException {
      state = const AuthState.signedOut(
        errorMessage: 'Could not reach the server. Sign in to continue.',
      );
    }
  }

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
        userEmail: result.userEmail,
        userId: result.userId,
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
