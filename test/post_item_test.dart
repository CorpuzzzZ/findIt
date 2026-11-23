import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:findit_app/screens/post/post_item_screen.dart';
import 'package:findit_app/models/item_model.dart';
import 'package:findit_app/models/user_model.dart';
import 'package:findit_app/providers/auth_provider.dart';
import 'package:findit_app/services/firestore_service.dart';
import 'package:findit_app/services/storage_service.dart';

class FakeFirestoreService extends Fake implements FirestoreService {
  ItemModel? createdItem;

  @override
  Future<String> createItem(ItemModel item) async {
    createdItem = item;
    return 'item_doc_test_123';
  }
}

class FakeStorageService extends Fake implements StorageService {}

class FakeStorageServiceWithUpload extends Fake implements StorageService {
  @override
  Future<String> uploadItemPhoto({required XFile file, required String userId}) async {
    return 'data:image/jpeg;base64,/9j/4AAQSkZJRg==';
  }
}

class FakeAuthProvider extends ChangeNotifier implements AuthProvider {
  @override
  UserModel? get currentUser => UserModel(
        id: 'user_test_1',
        email: 'tester@umindanao.edu.ph',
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
  test('StorageService returns base64 data URI fallback when storage service fails', () async {
    final service = StorageService();
    final testBytes = Uint8List.fromList([65, 66, 67, 68]); // 'ABCD'
    final result = await service.uploadImageBytes(
      bytes: testBytes,
      path: 'items/test_user/test.jpg',
      contentType: 'image/jpeg',
    );
    expect(result, 'data:image/jpeg;base64,QUJDRA==');
  });

  testWidgets('PostItemScreen renders correctly for Lost item', (WidgetTester tester) async {
    final fakeFirestore = FakeFirestoreService();
    final fakeStorage = FakeStorageService();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(
            create: (_) => FakeAuthProvider(),
          ),
        ],
        child: MaterialApp(
          home: PostItemScreen(
            initialType: ItemType.lost,
            firestoreService: fakeFirestore,
            storageService: fakeStorage,
          ),
        ),
      ),
    );

    expect(find.text('Report Lost Item'), findsOneWidget);
    expect(find.text('I Lost an Item'), findsOneWidget);
    expect(find.text('Item Title *'), findsOneWidget);
    expect(find.text('Category *'), findsOneWidget);
    expect(find.text('Location *'), findsOneWidget);
    expect(find.text('Date & Time Lost *'), findsOneWidget);
    expect(find.text('Public Description *'), findsOneWidget);
    expect(find.text('Publish Lost Item Report'), findsOneWidget);
  });

  testWidgets('Validation blocks submission and shows error messages when required fields are empty', (WidgetTester tester) async {
    final fakeFirestore = FakeFirestoreService();
    final fakeStorage = FakeStorageService();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(
            create: (_) => FakeAuthProvider(),
          ),
        ],
        child: MaterialApp(
          home: PostItemScreen(
            initialType: ItemType.lost,
            firestoreService: fakeFirestore,
            storageService: fakeStorage,
          ),
        ),
      ),
    );

    // Scroll to submit button and tap
    final submitFinder = find.text('Publish Lost Item Report');
    await tester.ensureVisible(submitFinder);
    await tester.tap(submitFinder);
    await tester.pumpAndSettle();

    // Verify error messages appear
    expect(find.text('Title is required'), findsOneWidget);
    expect(find.text('Description is required'), findsOneWidget);
    expect(fakeFirestore.createdItem, isNull);
  });

  testWidgets('Selecting Other category prompts for custom category name', (WidgetTester tester) async {
    final fakeFirestore = FakeFirestoreService();
    final fakeStorage = FakeStorageService();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(
            create: (_) => FakeAuthProvider(),
          ),
        ],
        child: MaterialApp(
          home: PostItemScreen(
            initialType: ItemType.lost,
            firestoreService: fakeFirestore,
            storageService: fakeStorage,
          ),
        ),
      ),
    );

    // Tap Category dropdown
    final dropdownFinder = find.text('Electronics');
    await tester.ensureVisible(dropdownFinder);
    await tester.tap(dropdownFinder);
    await tester.pumpAndSettle();

    // Select 'Other'
    final otherItem = find.text('Other').last;
    await tester.tap(otherItem);
    await tester.pumpAndSettle();

    // Verify custom category field appears
    expect(find.text('Specify category (e.g. Tumbler, Water Bottle, Umbrella)'), findsOneWidget);
  });
}
