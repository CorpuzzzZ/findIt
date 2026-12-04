import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/push_notification_service.dart';

enum AuthStatus {
  uninitialized,
  authenticated,
  unauthenticated,
  loading,
}

class AuthProvider extends ChangeNotifier {
  final AuthService _authService;
  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<UserModel?>? _userProfileSubscription;
  bool _disposed = false;

  UserModel? _currentUser;
  AuthStatus _status = AuthStatus.uninitialized;
  String? _errorMessage;

  AuthProvider({AuthService? authService})
      : _authService = authService ?? AuthService() {
    _initializeAuth();
  }

  UserModel? get currentUser => _currentUser;
  AuthStatus get status => _status;
  bool get isAuthenticated => _status == AuthStatus.authenticated && _currentUser != null;
  bool get isLoading => _status == AuthStatus.loading;
  String? get errorMessage => _errorMessage;

  UserRole get activeRole => _currentUser?.role ?? UserRole.user;
  bool get isAdmin => activeRole == UserRole.admin;

  void _initializeAuth() {
    _status = AuthStatus.loading;
    notifyListeners();

    try {
      _authSubscription = _authService.authStateChanges.listen((User? firebaseUser) {
        if (firebaseUser == null) {
          _currentUser = null;
          _status = AuthStatus.unauthenticated;
          _userProfileSubscription?.cancel();
          notifyListeners();
        } else {
          _userProfileSubscription?.cancel();
          _userProfileSubscription = _authService.streamUserProfile(firebaseUser.uid).listen((profile) {
            if (profile != null) {
              // If admin deactivated while logged in, sign them out
              if (!profile.isActive) {
                signOut();
                return;
              }
              _currentUser = profile;
              _status = AuthStatus.authenticated;
              PushNotificationService.instance.registerForUser(profile.id);
            } else {
              _status = AuthStatus.unauthenticated;
              _currentUser = null;
            }
            notifyListeners();
          }, onError: (_) {
            _status = AuthStatus.unauthenticated;
            notifyListeners();
          });
        }
      }, onError: (e) {
        _errorMessage = e.toString();
        _status = AuthStatus.unauthenticated;
        notifyListeners();
      });
    } catch (_) {
      _status = AuthStatus.unauthenticated;
      notifyListeners();
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (!_disposed) {
      super.notifyListeners();
    }
  }

  // Sign In — returns a friendly error message or null on success
  Future<String?> signIn({required String email, required String password}) async {
    try {
      _status = AuthStatus.loading;
      _errorMessage = null;
      notifyListeners();

      final user = await _authService.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      _currentUser = user;
      _status = AuthStatus.authenticated;
      notifyListeners();
      return null; // success
    } on AccountDeactivatedException catch (e) {
      _status = AuthStatus.unauthenticated;
      _errorMessage = e.message;
      notifyListeners();
      return e.message;
    } on FirebaseAuthException catch (e) {
      debugPrint('FirebaseAuthException during signIn: code=${e.code}, message=${e.message}');
      _status = AuthStatus.unauthenticated;
      _errorMessage = mapFirebaseError(e.code);
      notifyListeners();
      return _errorMessage;
    } on FirebaseException catch (e) {
      debugPrint('FirebaseException during signIn: plugin=${e.plugin}, code=${e.code}, message=${e.message}');
      _status = AuthStatus.unauthenticated;
      _errorMessage = mapFirebaseError(e.code);
      notifyListeners();
      return _errorMessage;
    } catch (e) {
      debugPrint('General exception during signIn: $e');
      _status = AuthStatus.unauthenticated;
      _errorMessage = mapFirebaseError(extractErrorCode(e.toString()));
      notifyListeners();
      return _errorMessage;
    }
  }

  // Register — returns a friendly error message or null on success
  Future<String?> register({
    required String email,
    required String password,
    required String firstName,
    String? middleName,
    required String lastName,
    required String schoolOrCommunityId,
  }) async {
    try {
      _status = AuthStatus.loading;
      _errorMessage = null;
      notifyListeners();

      final user = await _authService.registerWithEmailAndPassword(
        email: email,
        password: password,
        firstName: firstName,
        middleName: middleName,
        lastName: lastName,
        schoolOrCommunityId: schoolOrCommunityId,
        role: UserRole.user, // new accounts are always user role
      );
      _currentUser = user;
      _status = AuthStatus.authenticated;
      notifyListeners();
      return null; // success
    } on FirebaseAuthException catch (e) {
      debugPrint('FirebaseAuthException during register: code=${e.code}, message=${e.message}');
      _status = AuthStatus.unauthenticated;
      _errorMessage = mapFirebaseError(e.code);
      notifyListeners();
      return _errorMessage;
    } on FirebaseException catch (e) {
      debugPrint('FirebaseException during register: plugin=${e.plugin}, code=${e.code}, message=${e.message}');
      _status = AuthStatus.unauthenticated;
      _errorMessage = mapFirebaseError(e.code);
      notifyListeners();
      return _errorMessage;
    } catch (e) {
      debugPrint('General exception during register: $e');
      _status = AuthStatus.unauthenticated;
      _errorMessage = mapFirebaseError(extractErrorCode(e.toString()));
      notifyListeners();
      return _errorMessage;
    }
  }

  // Reset Password — returns friendly message or null on success
  Future<String?> sendPasswordReset(String email) async {
    try {
      _errorMessage = null;
      await _authService.sendPasswordResetEmail(email);
      return null;
    } on FirebaseAuthException catch (e) {
      _errorMessage = mapFirebaseError(e.code);
      notifyListeners();
      return _errorMessage;
    } on FirebaseException catch (e) {
      _errorMessage = mapFirebaseError(e.code);
      notifyListeners();
      return _errorMessage;
    } catch (e) {
      _errorMessage = mapFirebaseError(extractErrorCode(e.toString()));
      notifyListeners();
      return _errorMessage;
    }
  }

  // Sign Out
  Future<void> signOut() async {
    final uid = _currentUser?.id;
    _userProfileSubscription?.cancel();
    await PushNotificationService.instance.unregisterForUser(uid);
    _userProfileSubscription = null;
    await _authService.signOut();
    _currentUser = null;
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  // Map Firebase error codes to user-friendly messages (never expose raw exceptions or codes)
  static String mapFirebaseError(String code) {
    final normalized = code
        .toLowerCase()
        .replaceFirst(RegExp(r'^(firebase_auth|cloud_firestore|auth)/'), '')
        .trim();

    switch (normalized) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
      case 'invalid-login-credentials':
        return 'Incorrect email or password.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'user-disabled':
        return 'This account is deactivated. Contact the office.';
      case 'email-already-in-use':
        return 'An account with this email already exists. Try logging in.';
      case 'weak-password':
        return 'Password must be at least 6 characters.';
      case 'too-many-requests':
        return 'Too many attempts. Try again later.';
      case 'network-request-failed':
      case 'unavailable':
        return 'No connection. Check your internet and try again.';
      case 'operation-not-allowed':
        return 'Email/Password sign-in is currently unavailable. Contact the office.';
      case 'permission-denied':
        return 'You do not have permission to perform this action.';
      default:
        return 'Something went wrong. Please try again.';
    }
  }

  static String extractErrorCode(String errorString) {
    final bracketMatch = RegExp(r'\[(?:firebase_auth|cloud_firestore)/([^\]]+)\]').firstMatch(errorString);
    if (bracketMatch != null) return bracketMatch.group(1) ?? 'unknown';

    final parenMatch = RegExp(r'\(auth/([^\)]+)\)').firstMatch(errorString);
    if (parenMatch != null) return parenMatch.group(1) ?? 'unknown';

    final lower = errorString.toLowerCase();
    for (final known in [
      'invalid-credential',
      'wrong-password',
      'user-not-found',
      'invalid-login-credentials',
      'user-disabled',
      'too-many-requests',
      'network-request-failed',
      'invalid-email',
      'email-already-in-use',
      'weak-password',
    ]) {
      if (lower.contains(known)) return known;
    }
    return 'unknown';
  }

  @override
  void dispose() {
    _disposed = true;
    _authSubscription?.cancel();
    _userProfileSubscription?.cancel();
    super.dispose();
  }
}
