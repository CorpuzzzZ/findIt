import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/user_model.dart';

/// Custom exception for deactivated accounts.
class AccountDeactivatedException implements Exception {
  final String message;
  const AccountDeactivatedException([this.message = 'This account is deactivated. Contact the office.']);
  @override
  String toString() => message;
}

class AuthService {
  final FirebaseAuth? _customAuth;
  final FirebaseFirestore? _customFirestore;

  AuthService({FirebaseAuth? auth, FirebaseFirestore? firestore})
      : _customAuth = auth,
        _customFirestore = firestore;

  FirebaseAuth get _auth => _customAuth ?? FirebaseAuth.instance;
  FirebaseFirestore get _firestore => _customFirestore ?? FirebaseFirestore.instance;

  // Stream of auth changes
  Stream<User?> get authStateChanges {
    try {
      return _auth.authStateChanges();
    } catch (_) {
      return Stream.value(null);
    }
  }

  // Current Firebase User
  User? get currentUser {
    try {
      return _auth.currentUser;
    } catch (_) {
      return null;
    }
  }

  // Sign in with Email and Password
  Future<UserModel> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    final userCredential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final uid = userCredential.user!.uid;
    final docSnapshot = await _firestore.collection('users').doc(uid).get();

    if (!docSnapshot.exists || docSnapshot.data() == null) {
      await _auth.signOut();
      throw FirebaseAuthException(
        code: 'user-not-found',
        message: 'No user profile found. Please register.',
      );
    }

    final userModel = UserModel.fromMap(docSnapshot.data()!, uid);

    // Check deactivated status BEFORE letting them in
    if (!userModel.isActive) {
      await _auth.signOut();
      throw const AccountDeactivatedException();
    }

    // Update last login
    await _firestore.collection('users').doc(uid).update({
      'lastLoginAt': Timestamp.now(),
    });

    return userModel;
  }

  // Register with Email, Password and Profile info
  Future<UserModel> registerWithEmailAndPassword({
    required String email,
    required String password,
    required String firstName,
    String? middleName,
    required String lastName,
    required String schoolOrCommunityId,
    UserRole role = UserRole.user,
  }) async {
    UserCredential? userCredential;
    try {
      userCredential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final uid = userCredential.user!.uid;
      final newUser = UserModel(
        id: uid,
        email: email.trim(),
        firstName: firstName.trim(),
        middleName: middleName?.trim(),
        lastName: lastName.trim(),
        schoolOrCommunityId: schoolOrCommunityId.trim(),
        // Always force standard user role on client registration to prevent privilege escalation
        role: UserRole.user,
        createdAt: DateTime.now(),
        lastLoginAt: DateTime.now(),
      );

      await _firestore.collection('users').doc(uid).set(newUser.toMap());
      return newUser;
    } catch (e) {
      // Clean up newly created auth user if Firestore write fails
      if (userCredential?.user != null) {
        try {
          await userCredential!.user!.delete();
        } catch (_) {}
      }
      rethrow;
    }
  }

  // Fetch current user profile
  Future<UserModel?> getUserProfile(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      if (doc.exists && doc.data() != null) {
        return UserModel.fromMap(doc.data()!, uid);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // Stream current user profile
  Stream<UserModel?> streamUserProfile(String uid) {
    try {
      return _firestore.collection('users').doc(uid).snapshots().map((doc) {
        if (doc.exists && doc.data() != null) {
          return UserModel.fromMap(doc.data()!, uid);
        }
        return null;
      });
    } catch (_) {
      return const Stream.empty();
    }
  }

  // Password reset
  Future<void> sendPasswordResetEmail(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  // Sign out
  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } catch (_) {}
  }
}
