import '../models/audit_log_model.dart';
import '../models/user_model.dart';
import '../services/firestore_service.dart';

/// Data-access repository for user profiles, admin user management, audit logs, and gamification sync.
class UserRepository {
  final FirestoreService _firestoreService;

  UserRepository({FirestoreService? firestoreService})
      : _firestoreService = firestoreService ?? FirestoreService();

  Future<UserModel?> getUserById(String userId) =>
      _firestoreService.getUserById(userId);

  Stream<List<UserModel>> streamAllUsers() =>
      _firestoreService.streamAllUsers();

  Future<void> toggleUserStatus(String userId, bool isActive) =>
      _firestoreService.updateUserActiveStatus(userId, isActive);

  Future<void> updateUserRole(String userId, UserRole newRole) =>
      _firestoreService.updateUserRole(userId, newRole);

  Future<void> syncUserFinderGamification(String userId) =>
      _firestoreService.syncUserFinderGamification(userId);

  Future<void> recordAuditLog({
    required String adminId,
    required String adminName,
    required AuditAction action,
    required String targetId,
    required String targetName,
    String? details,
  }) =>
      _firestoreService.recordAuditLog(
        adminId: adminId,
        adminName: adminName,
        action: action,
        targetId: targetId,
        targetName: targetName,
        details: details,
      );

  Stream<List<AuditLogModel>> streamAuditLogs() =>
      _firestoreService.streamAuditLogs();
}
