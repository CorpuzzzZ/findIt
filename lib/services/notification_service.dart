import '../models/match_model.dart';
import '../models/notification_model.dart';
import '../repositories/notification_repository.dart';

/// Business logic for in-app notifications, deep-link target lookup, and unread state.
class NotificationService {
  final NotificationRepository _repository;

  NotificationService({NotificationRepository? repository})
      : _repository = repository ?? NotificationRepository();

  Stream<List<NotificationModel>> streamUserNotifications(String userId) =>
      _repository.streamUserNotifications(userId);

  Stream<int> streamUnreadCount(String userId) =>
      _repository.streamUnreadNotificationsCount(userId);

  Future<void> markAsRead(String notificationId) =>
      _repository.markNotificationAsRead(notificationId);

  Future<void> markAllAsRead(String userId) =>
      _repository.markAllNotificationsAsRead(userId);

  Future<MatchModel?> getMatchById(String matchId) =>
      _repository.getMatchById(matchId);
}
