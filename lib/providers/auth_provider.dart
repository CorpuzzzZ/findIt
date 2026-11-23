import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';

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
            } else {
              _currentUser = null;
              _status = AuthStatus.authenticated;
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
      _errorMessage = _mapFirebaseError(e.code, e.message);
      notifyListeners();
      return _errorMessage;
    } on FirebaseException catch (e) {
      debugPrint('FirebaseException during signIn: plugin=${e.plugin}, code=${e.code}, message=${e.message}');
      _status = AuthStatus.unauthenticated;
      _errorMessage = _mapFirebaseError(e.code, e.message);
      notifyListeners();
      return _errorMessage;
    } catch (e) {
      debugPrint('General exception during signIn: $e');
      _status = AuthStatus.unauthenticated;
      _errorMessage = _mapFirebaseError(_extractCode(e.toString()), e.toString());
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
      _errorMessage = _mapFirebaseError(e.code, e.message);
      notifyListeners();
      return _errorMessage;
    } on FirebaseException catch (e) {
      debugPrint('FirebaseException during register: plugin=${e.plugin}, code=${e.code}, message=${e.message}');
      _status = AuthStatus.unauthenticated;
      _errorMessage = _mapFirebaseError(e.code, e.message);
      notifyListeners();
      return _errorMessage;
    } catch (e) {
      debugPrint('General exception during register: $e');
      _status = AuthStatus.unauthenticated;
      _errorMessage = _mapFirebaseError(_extractCode(e.toString()), e.toString());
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
      _errorMessage = _mapFirebaseError(e.code, e.message);
      notifyListeners();
      return _errorMessage;
    } on FirebaseException catch (e) {
      _errorMessage = _mapFirebaseError(e.code, e.message);
      notifyListeners();
      return _errorMessage;
    } catch (e) {
      _errorMessage = _mapFirebaseError(_extractCode(e.toString()), e.toString());
      notifyListeners();
      return _errorMessage;
    }
  }

  // Sign Out
  Future<void> signOut() async {
    await _authService.signOut();
    _currentUser = null;
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  // Map Firebase error codes to user-friendly messages
  String _mapFirebaseError(String code, [String? rawMessage]) {
    switch (code) {
      case 'user-not-found':
        return 'No account found with this email address.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password. Please try again.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'user-disabled':
        return 'This account is deactivated. Contact the office.';
      case 'email-already-in-use':
        return 'An account with this email already exists. Try logging in.';
      case 'weak-password':
        return 'Password must be at least 6 characters.';
      case 'too-many-requests':
        return 'Too many failed attempts. Please try again later.';
      case 'network-request-failed':
        return 'Network error. Check your connection and try again.';
      case 'operation-not-allowed':
        return 'Email/Password sign-in is disabled in your Firebase project. Please enable Email/Password under Authentication > Sign-in method in Firebase Console.';
      case 'permission-denied':
        return 'Database permission denied. Please check Cloud Firestore security rules in Firebase Console.';
      case 'unavailable':
        return 'Firebase service is currently unavailable. Check your connection and try again.';
      default:
        if (rawMessage != null && rawMessage.isNotEmpty) {
          final cleaned = rawMessage
              .replaceAll(RegExp(r'\[[^\]]+\]'), '')
              .replaceAll('Exception:', '')
              .trim();
          if (cleaned.isNotEmpty) {
            return cleaned;
          }
        }
        return 'Something went wrong ($code). Please try again.';
    }
  }

  String _extractCode(String errorString) {
    // Firebase errors often appear as [firebase_auth/code] or [cloud_firestore/code] message
    final regex = RegExp(r'\[(?:firebase_auth|cloud_firestore)/([^\]]+)\]');
    final match = regex.firstMatch(errorString);
    return match?.group(1) ?? 'unknown';
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _userProfileSubscription?.cancel();
    super.dispose();
  }
}
