import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Top-level background FCM handler required by `firebase_messaging`.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (_) {}
}

/// Manages Firebase Cloud Messaging (FCM) permissions, device token persistence
/// in Firestore (`users/{uid}.fcmTokens`), and foreground message streams.
class PushNotificationService {
  PushNotificationService._();
  static final PushNotificationService instance = PushNotificationService._();

  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _foregroundSub;
  String? _registeredUserId;
  String? _currentToken;

  final StreamController<RemoteMessage> _foregroundController =
      StreamController<RemoteMessage>.broadcast();

  Stream<RemoteMessage> get onForegroundMessage => _foregroundController.stream;

  Future<void> registerForUser(String userId) async {
    if (userId.isEmpty || Firebase.apps.isEmpty) return;
    if (_registeredUserId == userId && _currentToken != null) return;
    _registeredUserId = userId;

    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      final token = await messaging.getToken();
      if (token != null && token.isNotEmpty) {
        _currentToken = token;
        await _saveToken(userId, token);
      }

      await _tokenRefreshSub?.cancel();
      _tokenRefreshSub = messaging.onTokenRefresh.listen((newToken) {
        _currentToken = newToken;
        if (_registeredUserId != null && newToken.isNotEmpty) {
          _saveToken(_registeredUserId!, newToken);
        }
      });

      await _foregroundSub?.cancel();
      _foregroundSub = FirebaseMessaging.onMessage.listen((msg) {
        _foregroundController.add(msg);
      });
    } catch (e) {
      if (kDebugMode) {
        debugPrint('FCM registration notice: $e');
      }
    }
  }

  Future<void> unregisterForUser(String? userId) async {
    await _tokenRefreshSub?.cancel();
    _tokenRefreshSub = null;
    await _foregroundSub?.cancel();
    _foregroundSub = null;

    if (userId != null &&
        userId.isNotEmpty &&
        _currentToken != null &&
        _currentToken!.isNotEmpty &&
        Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance.collection('users').doc(userId).update({
          'fcmTokens': FieldValue.arrayRemove([_currentToken]),
        });
      } catch (_) {}
    }

    _registeredUserId = null;
    _currentToken = null;
  }

  Future<void> _saveToken(String userId, String token) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(userId).set(
        {
          'fcmTokens': FieldValue.arrayUnion([token]),
        },
        SetOptions(merge: true),
      );
    } catch (_) {}
  }
}
