import 'package:flutter/material.dart';

class AppNavigationProvider extends ChangeNotifier {
  // User shell tab index (0: Home, 1: Matches, 2: Post, 3: Messages, 4: Profile)
  int _userTabIndex = 0;

  // Admin shell tab index (0: Home, 1: Reports, 2: Claims, 3: Users, 4: Messages)
  int _adminTabIndex = 0;

  // Notification badge count for the app bar bell
  int _unreadNotificationCount = 0;

  int get userTabIndex => _userTabIndex;
  int get adminTabIndex => _adminTabIndex;
  int get unreadNotificationCount => _unreadNotificationCount;

  void setUserTabIndex(int index) {
    if (_userTabIndex != index) {
      _userTabIndex = index;
      notifyListeners();
    }
  }

  void setAdminTabIndex(int index) {
    if (_adminTabIndex != index) {
      _adminTabIndex = index;
      notifyListeners();
    }
  }

  void setUnreadNotificationCount(int count) {
    if (_unreadNotificationCount != count) {
      _unreadNotificationCount = count;
      notifyListeners();
    }
  }

  void decrementNotificationCount() {
    if (_unreadNotificationCount > 0) {
      _unreadNotificationCount--;
      notifyListeners();
    }
  }

  void clearNotifications() {
    if (_unreadNotificationCount != 0) {
      _unreadNotificationCount = 0;
      notifyListeners();
    }
  }
}
