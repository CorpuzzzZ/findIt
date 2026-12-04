import 'package:firebase_auth/firebase_auth.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';

/// Data-access repository for Firebase Authentication & user session records.
class AuthRepository {
  final AuthService _authService;

  AuthRepository({AuthService? authService})
      : _authService = authService ?? AuthService();

  Stream<User?> get authStateChanges => _authService.authStateChanges;

  User? get currentFirebaseUser => _authService.currentUser;

  String? get currentUserId => _authService.currentUser?.uid;
  String? get currentUserEmail => _authService.currentUser?.email;
  String? get currentUserDisplayName => _authService.currentUser?.displayName;

  Future<UserModel> signIn({
    required String email,
    required String password,
  }) =>
      _authService.signInWithEmailAndPassword(email: email, password: password);

  Future<UserModel> register({
    required String email,
    required String password,
    required String firstName,
    String? middleName,
    required String lastName,
    required String schoolOrCommunityId,
  }) =>
      _authService.registerWithEmailAndPassword(
        email: email,
        password: password,
        firstName: firstName,
        middleName: middleName,
        lastName: lastName,
        schoolOrCommunityId: schoolOrCommunityId,
      );

  Future<void> sendPasswordReset(String email) =>
      _authService.sendPasswordResetEmail(email);

  Future<void> signOut() => _authService.signOut();

  Future<UserModel?> getUserProfile(String uid) =>
      _authService.getUserProfile(uid);

  /// Checks whether an error is a FirebaseAuthException and returns its code.
  static String? extractFirebaseAuthErrorCode(Object error) {
    if (error is FirebaseAuthException) {
      return error.code;
    }
    return null;
  }
}
