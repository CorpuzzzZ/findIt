import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:findit_app/models/notification_model.dart';
import 'package:findit_app/models/user_model.dart';
import 'package:findit_app/providers/auth_provider.dart';
import 'package:findit_app/providers/app_navigation_provider.dart';
import 'package:findit_app/screens/notifications/notifications_screen.dart';
import 'package:findit_app/services/firestore_service.dart';
import 'package:findit_app/widgets/notification_bell_button.dart';

class TestAuthProvider extends ChangeNotifier implements AuthProvider {
  final UserModel? _user;
  TestAuthProvider([this._user]);

  @override
  UserModel? get currentUser =>
      _user ??
      UserModel(
        id: 'user_123',
        email: 'w.corpuz.558064@umindanao.edu.ph',
        firstName: 'Winson',
        lastName: 'Corpuz',
        schoolOrCommunityId: '558064',
        role: UserRole.user,
        createdAt: DateTime.now(),
      );

  @override
  bool get isAuthenticated => true;
  @override
  AuthStatus get status => AuthStatus.authenticated;
  @override
  bool get isLoading => false;
  @override
  String? get errorMessage => null;
  @override
  UserRole get activeRole => UserRole.user;
  @override
  bool get isAdmin => false;
  @override
  void clearError() {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeFirestoreService implements FirestoreService {
  final List<NotificationModel> notifications;
  bool markAllCalled = false;
  String? markedReadId;

  FakeFirestoreService({this.notifications = const []});

  @override
  Stream<List<NotificationModel>> streamUserNotifications(String userId) {
    return Stream.value(notifications);
  }

  @override
  Stream<int> streamUnreadNotificationCount(String userId) {
    return Stream.value(notifications.where((n) => !n.isRead).length);
  }

  @override
  Future<void> markAllNotificationsAsRead(String userId) async {
    markAllCalled = true;
  }

  @override
  Future<void> markNotificationAsRead(String notificationId) async {
    markedReadId = notificationId;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('NotificationModel Tests', () {
    test('Serializes and deserializes correctly for all types', () {
      final now = DateTime.now();

      for (final type in NotificationType.values) {
        final notif = NotificationModel(
          id: 'notif_${type.name}',
          userId: 'user_123',
          title: 'Test Title for ${type.name}',
          body: 'Test Body',
          type: type,
          referenceId: 'ref_${type.name}',
          isRead: false,
          createdAt: now,
        );

        final map = notif.toMap();
        expect(map['type'], type.name);
        expect(map['userId'], 'user_123');
        expect(map['title'], 'Test Title for ${type.name}');
        expect(map['referenceId'], 'ref_${type.name}');
        expect(map['isRead'], false);

        final deserialized = NotificationModel.fromMap(map, notif.id);
        expect(deserialized.id, notif.id);
        expect(deserialized.type, type);
        expect(deserialized.title, notif.title);
        expect(deserialized.referenceId, notif.referenceId);
      }
    });

    test('copyWith works properly', () {
      final notif = NotificationModel(
        id: 'n1',
        userId: 'u1',
        title: 'Original',
        body: 'Body',
        createdAt: DateTime.now(),
      );

      final updated = notif.copyWith(isRead: true, title: 'Updated Title');
      expect(updated.id, 'n1');
      expect(updated.title, 'Updated Title');
      expect(updated.isRead, true);
      expect(updated.body, 'Body');
    });
  });

  group('NotificationBellButton Tests', () {
    testWidgets('Renders bell icon without badge when unread count is 0', (tester) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>(create: (_) => TestAuthProvider()),
            ChangeNotifierProvider<AppNavigationProvider>(create: (_) => AppNavigationProvider()),
          ],
          child: MaterialApp(
            home: Scaffold(
              appBar: AppBar(
                actions: [
                  NotificationBellButton(
                    unreadCountStream: Stream.value(0),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.notifications_none_rounded), findsOneWidget);
      // No badge text should exist
      expect(find.text('0'), findsNothing);
    });

    testWidgets('Renders badge with count when unread count > 0', (tester) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>(create: (_) => TestAuthProvider()),
            ChangeNotifierProvider<AppNavigationProvider>(create: (_) => AppNavigationProvider()),
          ],
          child: MaterialApp(
            home: Scaffold(
              appBar: AppBar(
                actions: [
                  NotificationBellButton(
                    unreadCountStream: Stream.value(4),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('4'), findsOneWidget);
    });

    testWidgets('Renders 9+ badge when unread count exceeds 9', (tester) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>(create: (_) => TestAuthProvider()),
            ChangeNotifierProvider<AppNavigationProvider>(create: (_) => AppNavigationProvider()),
          ],
          child: MaterialApp(
            home: Scaffold(
              appBar: AppBar(
                actions: [
                  NotificationBellButton(
                    unreadCountStream: Stream.value(15),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('9+'), findsOneWidget);
    });

    testWidgets('Triggers custom onPressed callback when tapped', (tester) async {
      bool pressed = false;

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>(create: (_) => TestAuthProvider()),
            ChangeNotifierProvider<AppNavigationProvider>(create: (_) => AppNavigationProvider()),
          ],
          child: MaterialApp(
            home: Scaffold(
              appBar: AppBar(
                actions: [
                  NotificationBellButton(
                    unreadCountStream: Stream.value(1),
                    onPressed: () {
                      pressed = true;
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      await tester.tap(find.byType(IconButton));
      expect(pressed, isTrue);
    });
  });

  group('NotificationsScreen Tests', () {
    testWidgets('Displays empty state when no notifications exist', (tester) async {
      final fakeService = FakeFirestoreService(notifications: []);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>(create: (_) => TestAuthProvider()),
            ChangeNotifierProvider<AppNavigationProvider>(create: (_) => AppNavigationProvider()),
          ],
          child: MaterialApp(
            home: NotificationsScreen(firestoreService: fakeService),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('No notifications yet'), findsOneWidget);
      expect(
        find.text(
          'You will be notified when matches are found, claims are submitted, or you receive messages.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('Displays notifications list with proper type icons and content', (tester) async {
      final now = DateTime.now();
      final sampleList = [
        NotificationModel(
          id: 'n_match',
          userId: 'user_123',
          title: 'High Confidence Match Found!',
          body: 'A Hydro Flask matching your lost item was turned in at the Library.',
          type: NotificationType.match,
          referenceId: 'item_456',
          isRead: false,
          createdAt: now,
        ),
        NotificationModel(
          id: 'n_claim',
          userId: 'user_123',
          title: 'New Claim Received',
          body: 'Someone filed a claim on your found item.',
          type: NotificationType.claim,
          referenceId: 'claim_789',
          isRead: true,
          createdAt: now.subtract(const Duration(hours: 2)),
        ),
        NotificationModel(
          id: 'n_msg',
          userId: 'user_123',
          title: 'New message from John',
          body: 'Is this still available at Room 204?',
          type: NotificationType.message,
          referenceId: 'chat_999',
          isRead: false,
          createdAt: now.subtract(const Duration(minutes: 5)),
        ),
      ];

      final fakeService = FakeFirestoreService(notifications: sampleList);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>(create: (_) => TestAuthProvider()),
            ChangeNotifierProvider<AppNavigationProvider>(create: (_) => AppNavigationProvider()),
          ],
          child: MaterialApp(
            home: NotificationsScreen(firestoreService: fakeService),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('High Confidence Match Found!'), findsOneWidget);
      expect(find.text('New Claim Received'), findsOneWidget);
      expect(find.text('New message from John'), findsOneWidget);

      // Icons should be rendered
      expect(find.byIcon(Icons.auto_awesome_rounded), findsOneWidget);
      expect(find.byIcon(Icons.verified_rounded), findsOneWidget);
      expect(find.byIcon(Icons.chat_bubble_rounded), findsOneWidget);
    });

    testWidgets('Mark all read button calls service and displays SnackBar', (tester) async {
      final fakeService = FakeFirestoreService(notifications: [
        NotificationModel(
          id: 'n1',
          userId: 'user_123',
          title: 'Unread Alert',
          body: 'Alert body',
          isRead: false,
          createdAt: DateTime.now(),
        ),
      ]);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>(create: (_) => TestAuthProvider()),
            ChangeNotifierProvider<AppNavigationProvider>(create: (_) => AppNavigationProvider()),
          ],
          child: MaterialApp(
            home: NotificationsScreen(firestoreService: fakeService),
          ),
        ),
      );

      await tester.pumpAndSettle();

      final markAllButton = find.text('Mark all read');
      expect(markAllButton, findsOneWidget);

      await tester.tap(markAllButton);
      await tester.pumpAndSettle();

      expect(fakeService.markAllCalled, isTrue);
      expect(find.text('All notifications marked as read'), findsOneWidget);
    });

    testWidgets('Tapping notification marks it as read and routes to reference', (tester) async {
      final fakeService = FakeFirestoreService(notifications: [
        NotificationModel(
          id: 'n_msg',
          userId: 'user_123',
          title: 'New message from Alice',
          body: 'Hello!',
          type: NotificationType.message,
          referenceId: 'chat_abc',
          isRead: false,
          createdAt: DateTime.now(),
        ),
      ]);

      String? pushedRoute;
      dynamic pushedArguments;

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>(create: (_) => TestAuthProvider()),
            ChangeNotifierProvider<AppNavigationProvider>(create: (_) => AppNavigationProvider()),
          ],
          child: MaterialApp(
            onGenerateRoute: (settings) {
              if (settings.name == '/chat') {
                pushedRoute = settings.name;
                pushedArguments = settings.arguments;
                return MaterialPageRoute(
                  builder: (_) => const Scaffold(body: Text('Chat Destination')),
                );
              }
              return MaterialPageRoute(
                builder: (_) => NotificationsScreen(firestoreService: fakeService),
              );
            },
          ),
        ),
      );

      await tester.pumpAndSettle();

      await tester.tap(find.text('New message from Alice'));
      await tester.pumpAndSettle();

      expect(fakeService.markedReadId, 'n_msg');
      expect(pushedRoute, '/chat');
      expect(pushedArguments, 'chat_abc');
      expect(find.text('Chat Destination'), findsOneWidget);
    });
  });
}
