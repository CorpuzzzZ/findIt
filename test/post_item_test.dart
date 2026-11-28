import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:findit_app/screens/claims/submit_claim_screen.dart';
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

  testWidgets('Lock Screen Wallpaper or Passcode Pattern shows only for Electronics and clears on category change', (WidgetTester tester) async {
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
            initialType: ItemType.found,
            firestoreService: fakeFirestore,
            storageService: fakeStorage,
          ),
        ),
      ),
    );

    // Initially Category is Electronics -> field & helper text are visible
    expect(find.text('Lock Screen Wallpaper or Passcode Pattern'), findsOneWidget);
    expect(find.text('Applicable for phones, tablets, or laptops'), findsOneWidget);

    // Type a lock screen detail
    final lockField = find.widgetWithText(TextFormField, 'e.g. Blue mountain wallpaper, 4-digit PIN, L-shape pattern');
    await tester.ensureVisible(lockField);
    await tester.enterText(lockField, 'Mountain sunset wallpaper');
    await tester.pumpAndSettle();
    expect(find.text('Mountain sunset wallpaper'), findsOneWidget);

    // Switch Category to Keys -> field disappears
    final dropdownFinder = find.text('Electronics');
    await tester.ensureVisible(dropdownFinder);
    await tester.tap(dropdownFinder);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Keys').last);
    await tester.pumpAndSettle();

    expect(find.text('Lock Screen Wallpaper or Passcode Pattern'), findsNothing);
    expect(find.text('Applicable for phones, tablets, or laptops'), findsNothing);

    // Switch back to Electronics -> field reappears cleared
    await tester.tap(find.text('Keys'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Electronics').last);
    await tester.pumpAndSettle();

    expect(find.text('Lock Screen Wallpaper or Passcode Pattern'), findsOneWidget);
    expect(find.text('Mountain sunset wallpaper'), findsNothing);
  });

  testWidgets('SubmitClaimScreen shows Lock Screen field only for Electronics items', (WidgetTester tester) async {
    final fakeFirestore = FakeFirestoreService();
    final fakeStorage = FakeStorageService();
    final now = DateTime(2026, 11, 27);
    final electronicsItem = ItemModel(
      id: 'item_elec',
      type: ItemType.found,
      title: 'iPhone 15 Pro',
      category: 'Electronics',
      description: 'Found in library',
      location: 'Library',
      incidentDateTime: now,
      userId: 'finder_1',
      createdAt: now,
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(
            create: (_) => FakeAuthProvider(),
          ),
        ],
        child: MaterialApp(
          home: SubmitClaimScreen(
            item: electronicsItem,
            firestoreService: fakeFirestore,
            storageService: fakeStorage,
          ),
        ),
      ),
    );

    expect(find.text('Lock Screen Wallpaper or Passcode Pattern'), findsOneWidget);
    expect(find.text('Applicable for phones, tablets, or laptops'), findsOneWidget);

    // Now test a non-Electronics item (Wallets & Bags)
    final bagItem = electronicsItem.copyWith(
      id: 'item_bag',
      title: 'Navy Tote Bag',
      category: 'Wallets & Bags',
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(
            create: (_) => FakeAuthProvider(),
          ),
        ],
        child: MaterialApp(
          home: SubmitClaimScreen(
            item: bagItem,
            firestoreService: fakeFirestore,
            storageService: fakeStorage,
          ),
        ),
      ),
    );

    expect(find.text('Lock Screen Wallpaper or Passcode Pattern'), findsNothing);
    expect(find.text('Applicable for phones, tablets, or laptops'), findsNothing);
  });

  testWidgets('PostItemScreen in adminFoundOnly mode shows Found-only office-held form without Lost option', (tester) async {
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
            initialType: ItemType.found,
            adminFoundOnly: true,
            firestoreService: fakeFirestore,
            storageService: fakeStorage,
          ),
        ),
      ),
    );

    expect(find.text('I Lost an Item'), findsNothing);
    expect(find.text('Deposited at Office Desk'), findsNothing);
    expect(find.text('Held by Lost & Found Office'), findsOneWidget);
    expect(find.text('Publish Found Item Report'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
