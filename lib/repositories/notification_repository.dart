import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/match_model.dart';
import '../models/notification_model.dart';
import '../services/firestore_service.dart';

/// Data-access repository for notifications, push queue, and match lookups.
class NotificationRepository {
  final FirestoreService _firestoreService;
  final FirebaseFirestore _firestore;

  NotificationRepository({
    FirestoreService? firestoreService,
    FirebaseFirestore? firestore,
  })  : _firestoreService = firestoreService ?? FirestoreService(),
        _firestore = firestore ?? FirebaseFirestore.instance;

  Stream<List<NotificationModel>> streamUserNotifications(String userId) =>
      _firestoreService.streamUserNotifications(userId);

  Stream<int> streamUnreadNotificationsCount(String userId) =>
      _firestoreService.streamUnreadNotificationCount(userId);

  Future<void> markNotificationAsRead(String notificationId) =>
      _firestoreService.markNotificationAsRead(notificationId);

  Future<void> markAllNotificationsAsRead(String userId) =>
      _firestoreService.markAllNotificationsAsRead(userId);

  Future<void> createNotification({
    required String userId,
    required String title,
    required String body,
    required NotificationType type,
    String? referenceId,
  }) =>
      _firestoreService.createNotification(
        userId: userId,
        title: title,
        body: body,
        type: type,
        referenceId: referenceId,
      );

  Future<MatchModel?> getMatchById(String matchId) async {
    final doc = await _firestore.collection('matches').doc(matchId).get();
    if (doc.exists && doc.data() != null) {
      return MatchModel.fromMap(doc.data()!, doc.id);
    }
    return null;
  }
}
