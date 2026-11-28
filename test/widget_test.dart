import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:findit_app/app.dart';
import 'package:findit_app/screens/user/profile_placeholder.dart';
import 'package:findit_app/providers/auth_provider.dart';
import 'package:findit_app/providers/app_navigation_provider.dart';
import 'package:findit_app/models/user_model.dart';

class TestAuthProvider extends ChangeNotifier implements AuthProvider {
  @override
  UserModel? get currentUser => UserModel(
        id: 'test_user',
        email: 'test@umindanao.edu.ph',
        firstName: 'Test',
        lastName: 'User',
        schoolOrCommunityId: '123456',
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

void main() {
  testWidgets('FindItApp smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const FindItApp());
    expect(find.text('FindIt'), findsWidgets);
    // Flush the splash timer and settle navigation to LoginScreen
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to your account'), findsOneWidget);
  });

  testWidgets('UserProfilePlaceholder renders without Material assertion errors', (WidgetTester tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => TestAuthProvider()),
          ChangeNotifierProvider<AppNavigationProvider>(create: (_) => AppNavigationProvider()),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: UserProfilePlaceholder(),
          ),
        ),
      ),
    );

    expect(find.text('My Posts'), findsOneWidget);
    expect(find.text('My Claims'), findsOneWidget);
    expect(find.text('Claims to Review'), findsOneWidget);
    expect(find.text('Notifications'), findsOneWidget);
  });
}
