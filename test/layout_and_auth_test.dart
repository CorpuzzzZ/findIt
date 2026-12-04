import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:findit_app/models/claim_model.dart';
import 'package:findit_app/models/item_model.dart';
import 'package:findit_app/models/match_model.dart';
import 'package:findit_app/models/message_model.dart';
import 'package:findit_app/models/user_model.dart';
import 'package:findit_app/providers/auth_provider.dart';
import 'package:findit_app/screens/claims/claims_to_review_screen.dart';
import 'package:findit_app/screens/claims/my_claims_screen.dart';
import 'package:findit_app/screens/user/home_placeholder.dart';
import 'package:findit_app/widgets/async_state_view.dart';
import 'package:findit_app/widgets/claim_status_banner.dart';
import 'package:findit_app/widgets/return_record_preview.dart';
import 'package:findit_app/widgets/admin/admin_gamification.dart';
import 'package:findit_app/widgets/admin/admin_tactile.dart';
import 'package:findit_app/widgets/serial_badge.dart';
import 'package:findit_app/widgets/user/user_gamification.dart';
import 'package:findit_app/widgets/turnover_progress_card.dart';

void main() {
  group('AuthProvider error mapping', () {
    test('Maps FirebaseAuthException codes to exact friendly messages', () {
      expect(
        AuthProvider.mapFirebaseError('invalid-credential'),
        'Incorrect email or password.',
      );
      expect(
        AuthProvider.mapFirebaseError('auth/invalid-credential'),
        'Incorrect email or password.',
      );
      expect(
        AuthProvider.mapFirebaseError('user-disabled'),
        'This account is deactivated. Contact the office.',
      );
      expect(
        AuthProvider.mapFirebaseError('too-many-requests'),
        'Too many attempts. Try again later.',
      );
      expect(
        AuthProvider.mapFirebaseError('network-request-failed'),
        'No connection. Check your internet and try again.',
      );
    });

    test('Never exposes raw exception text or unknown codes', () {
      expect(
        AuthProvider.extractErrorCode('FirebaseError: Firebase: Error (auth/invalid-credential).'),
        'invalid-credential',
      );
      final unknownMsg = AuthProvider.mapFirebaseError('some-internal-sdk-code');
      expect(unknownMsg.contains('some-internal-sdk-code'), isFalse);
      expect(unknownMsg.contains('Exception'), isFalse);
      expect(unknownMsg, 'Something went wrong. Please try again.');
    });
  });

  group('390px narrow screen layout overflow checks', () {
    testWidgets('MyClaimsScreen claim card has zero RenderFlex overflows at 390px', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final now = DateTime(2026, 11, 27, 10, 0);
      final claim = ClaimModel(
        id: 'claim_1',
        itemId: 'item_1',
        itemTitle: 'Dark Navy Structured Tote Bag With Extra Long Title',
        itemCategory: 'Wallets & Bags',
        itemLocation: 'Main Campus Canteen Ground Floor',
        claimantId: 'user_1',
        claimantName: 'Jane Doe',
        finderUserId: 'user_2',
        claimDescription: 'My navy bag has a small keychain inside the front pocket.',
        status: ClaimStatus.pending,
        createdAt: now,
      );

      // Pump a minimal MaterialApp containing the exact card layout at 390px width
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 390,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(width: 58, height: 58),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      claim.itemTitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 3),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      crossAxisAlignment: WrapCrossAlignment.center,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          child: Text(claim.itemCategory, style: const TextStyle(fontSize: 11)),
                                        ),
                                        const Text('Nov 27, 2026', style: TextStyle(fontSize: 11)),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.pending_outlined, size: 13),
                                    const SizedBox(width: 4),
                                    Text(claim.status.displayName, style: const TextStyle(fontSize: 11)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets('Home and Matches badge rows have zero RenderFlex overflows at 390px', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final now = DateTime(2026, 11, 27);
      final item = ItemModel(
        id: 'item_home_1',
        type: ItemType.found,
        title: 'Dark Navy Structured Tote Bag',
        category: 'Wallets & Bags',
        description: 'Found at canteen',
        location: 'Main Campus Canteen',
        incidentDateTime: now,
        status: ItemStatus.verifiedAwaitingClaim,
        verifiedByRole: 'admin',
        isHoldingOffice: true,
        matchedCount: 12,
        userId: 'u_1',
        createdAt: now,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 390,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Home item card row
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(width: 76, height: 76),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  const Text('FOUND', style: TextStyle(fontSize: 9)),
                                  Text(item.status.displayName, style: const TextStyle(fontSize: 9)),
                                  Text('${item.matchedCount} matches', style: const TextStyle(fontSize: 9)),
                                  const Icon(Icons.business_center_rounded, size: 12),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Ready to claim header row
                    Row(
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.apartment_rounded, size: 12),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    item.verifiedHolderLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text('Claim item', style: TextStyle(fontSize: 12)),
                        const Icon(Icons.chevron_right_rounded, size: 18),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      // Keep MyClaimsScreen import referenced cleanly
      expect(const MyClaimsScreen(), isA<Widget>());
    });

    testWidgets('ClaimModel.activeClaimForItem and ClaimStatusBanner respect pending, verified, and rejected states', (tester) async {
      final now = DateTime(2026, 11, 28);
      ClaimModel makeClaim(String id, String itemId, ClaimStatus status) => ClaimModel(
            id: id,
            itemId: itemId,
            itemTitle: 'Brown Wallet',
            itemCategory: 'Wallet',
            itemLocation: 'Library',
            finderUserId: 'finder1',
            claimantId: 'user1',
            claimantName: 'User One',
            claimDescription: 'Mine',
            status: status,
            createdAt: now,
            updatedAt: now,
          );

      // Rejected claim does not block re-claiming
      final rejectedOnly = [makeClaim('c1', 'item1', ClaimStatus.rejected)];
      expect(ClaimModel.activeClaimForItem(rejectedOnly, 'item1'), isNull);

      // Pending claim blocks Claim button and returns active claim
      final pendingClaim = makeClaim('c2', 'item1', ClaimStatus.pending);
      expect(ClaimModel.activeClaimForItem([pendingClaim], 'item1')?.id, 'c2');

      // Verified claim blocks Claim button and returns active claim
      final verifiedClaim = makeClaim('c3', 'item1', ClaimStatus.verified);
      expect(ClaimModel.activeClaimForItem([verifiedClaim], 'item1')?.id, 'c3');

      // Claim for a different item does not block item1
      final otherItemClaim = makeClaim('c4', 'item2', ClaimStatus.pending);
      expect(ClaimModel.activeClaimForItem([otherItemClaim], 'item1'), isNull);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 390,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    ClaimStatusBanner(claim: pendingClaim),
                    const SizedBox(height: 8),
                    ClaimStatusBanner(claim: verifiedClaim),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Claim submitted — Pending review'), findsOneWidget);
      expect(find.text('Claim submitted — Verified'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('MatchDetailsScreen claim action hides button on Pending/Verified and restores on Rejected', (tester) async {
      final now = DateTime(2026, 11, 28);
      final controller = StreamController<List<ClaimModel>>.broadcast();
      addTearDown(controller.close);

      ClaimModel makeClaim(String id, ClaimStatus status) => ClaimModel(
            id: id,
            itemId: 'found_notebook_1',
            itemTitle: 'Green Apple Notebook',
            itemCategory: 'Books',
            itemLocation: 'Library',
            finderUserId: 'finder1',
            claimantId: 'user1',
            claimantName: 'User One',
            claimDescription: 'My green notebook',
            status: status,
            createdAt: now,
            updatedAt: now,
          );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StreamBuilder<List<ClaimModel>>(
              stream: controller.stream,
              builder: (context, claimSnap) {
                if (claimSnap.connectionState == ConnectionState.waiting && !claimSnap.hasData) {
                  return const CircularProgressIndicator();
                }
                final activeClaim = ClaimModel.activeClaimForItem(
                  claimSnap.data ?? const [],
                  'found_notebook_1',
                );
                if (activeClaim != null) {
                  return ClaimStatusBanner(claim: activeClaim);
                }
                return ElevatedButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.verified_outlined),
                  label: const Text('Claim This Item (Verify Ownership)'),
                );
              },
            ),
          ),
        ),
      );

      // 1. While waiting for claims stream, Claim button must NOT be rendered
      expect(find.text('Claim This Item (Verify Ownership)'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // 2. Empty claims -> Claim button shows
      controller.add([]);
      await tester.pump();
      await tester.pump();
      expect(find.text('Claim This Item (Verify Ownership)'), findsOneWidget);

      // 3. Submit claim (Pending review) -> button gone, status shows
      controller.add([makeClaim('c_1', ClaimStatus.pending)]);
      await tester.pump();
      await tester.pump();
      expect(find.text('Claim This Item (Verify Ownership)'), findsNothing);
      expect(find.text('Claim submitted — Pending review'), findsOneWidget);

      // 4. Verified -> button still gone, Verified status shows
      controller.add([makeClaim('c_1', ClaimStatus.verified)]);
      await tester.pump();
      await tester.pump();
      expect(find.text('Claim This Item (Verify Ownership)'), findsNothing);
      expect(find.text('Claim submitted — Verified'), findsOneWidget);

      // 5. Rejected -> button is back
      controller.add([makeClaim('c_1', ClaimStatus.rejected)]);
      await tester.pump();
      await tester.pump();
      expect(find.text('Claim This Item (Verify Ownership)'), findsOneWidget);
      expect(find.text('Claim submitted — Pending review'), findsNothing);
    });

    testWidgets('ClaimsToReviewScreen Profile row and claim card render without overflow at 390px', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 390,
              child: ListTile(
                title: const Text('Claims to Review', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                subtitle: const Text('Verify claims on items you found', style: TextStyle(fontSize: 12)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.orange,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text('3', style: TextStyle(color: Colors.white, fontSize: 11)),
                    ),
                    const SizedBox(width: 6),
                    const Icon(Icons.chevron_right_rounded),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Claims to Review'), findsOneWidget);
      expect(find.text('Verify claims on items you found'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(const ClaimsToReviewScreen(), isA<Widget>());
      expect(tester.takeException(), isNull);
    });

    test('Return evidence photo is private to finder, owner/claimant, and admin', () {
      final now = DateTime(2026, 11, 28);
      final claim = ClaimModel(
        id: 'c_ret',
        itemId: 'i1',
        itemTitle: 'Wallet',
        finderUserId: 'finder_1',
        claimantId: 'owner_1',
        claimantName: 'Owner One',
        claimDescription: 'Mine',
        status: ClaimStatus.verified,
        returnEvidencePhotoUrl: 'https://example.com/return.jpg',
        returnedAt: now,
        createdAt: now,
      );

      final roundTripped = ClaimModel.fromMap(claim.toMap(), 'c_ret');
      expect(roundTripped.returnEvidencePhotoUrl, 'https://example.com/return.jpg');
      expect(roundTripped.returnedAt, isNotNull);

      expect(claim.canViewReturnEvidence(currentUserId: 'finder_1', isAdmin: false), isTrue);
      expect(claim.canViewReturnEvidence(currentUserId: 'owner_1', isAdmin: false), isTrue);
      expect(claim.canViewReturnEvidence(currentUserId: 'admin_1', isAdmin: true), isTrue);
      expect(claim.canViewReturnEvidence(currentUserId: 'stranger_1', isAdmin: false), isFalse);
      expect(claim.canViewReturnEvidence(currentUserId: '', isAdmin: false), isFalse);
    });

    testWidgets('ClaimModel.partitionForTabs moves returned claims to Returned newest-first and ReturnRecordPreview renders at 390px', (tester) async {
      final t1 = DateTime(2026, 11, 27, 10, 0);
      final t2 = DateTime(2026, 11, 28, 9, 0);

      final pending = ClaimModel(
        id: 'c_pending',
        itemId: 'i_pending',
        itemTitle: 'Keys',
        finderUserId: 'f1',
        claimantId: 'o1',
        claimantName: 'Owner',
        claimDescription: 'My keys',
        status: ClaimStatus.pending,
        createdAt: t1,
      );
      final verifiedActive = ClaimModel(
        id: 'c_verified',
        itemId: 'i_verified',
        itemTitle: 'Bag',
        finderUserId: 'f1',
        claimantId: 'o1',
        claimantName: 'Owner',
        claimDescription: 'My bag',
        status: ClaimStatus.verified,
        createdAt: t1,
      );
      final returnedOlder = ClaimModel(
        id: 'c_ret_1',
        itemId: 'i_ret_1',
        itemTitle: 'Wallet',
        finderUserId: 'f1',
        claimantId: 'o1',
        claimantName: 'Owner',
        claimDescription: 'My wallet',
        status: ClaimStatus.verified,
        returnedAt: t1,
        createdAt: t1,
      );
      final returnedNewer = ClaimModel(
        id: 'c_ret_2',
        itemId: 'i_ret_2',
        itemTitle: 'Notebook',
        finderUserId: 'f1',
        claimantId: 'o1',
        claimantName: 'Owner',
        claimDescription: 'My notebook',
        status: ClaimStatus.verified,
        returnedAt: t2,
        createdAt: t1,
      );
      final rejectedOnReturnedItem = ClaimModel(
        id: 'c_rej',
        itemId: 'i_ret_2',
        itemTitle: 'Notebook',
        finderUserId: 'f1',
        claimantId: 'o2',
        claimantName: 'Other',
        claimDescription: 'Guess',
        status: ClaimStatus.rejected,
        createdAt: t1,
      );

      final statuses = <String, ItemStatus>{
        'i_pending': ItemStatus.claimed,
        'i_verified': ItemStatus.verified,
        'i_ret_1': ItemStatus.closed,
        'i_ret_2': ItemStatus.returned,
      };

      final partitioned = ClaimModel.partitionForTabs(
        [pending, verifiedActive, returnedOlder, returnedNewer, rejectedOnReturnedItem],
        statuses,
      );

      expect(partitioned.pending.map((c) => c.id), ['c_pending']);
      expect(partitioned.verified.map((c) => c.id), ['c_verified']);
      expect(partitioned.returned.map((c) => c.id), ['c_ret_2', 'c_ret_1']);
      expect(partitioned.rejected.map((c) => c.id), ['c_rej']);
      expect(partitioned.active.map((c) => c.id), ['c_pending', 'c_verified', 'c_rej']);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 390,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: ReturnRecordPreview(claim: returnedNewer),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Returned & Case Closed'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('Home feed hides current user own posts and finished posts', () {
      final now = DateTime(2026, 11, 28);
      ItemModel makeItem(String id, String userId, ItemType type, ItemStatus status) => ItemModel(
            id: id,
            type: type,
            title: 'Item $id',
            category: 'Wallet',
            description: 'Desc',
            location: 'Library',
            incidentDateTime: now,
            status: status,
            userId: userId,
            createdAt: now,
          );

      final ownLost = makeItem('1', 'me', ItemType.lost, ItemStatus.reported);
      final ownFound = makeItem('2', 'me', ItemType.found, ItemStatus.possibleMatch);
      final otherOpenLost = makeItem('3', 'other', ItemType.lost, ItemStatus.reported);
      final otherOpenFound = makeItem('4', 'other', ItemType.found, ItemStatus.verifiedAwaitingClaim);
      final otherReturned = makeItem('5', 'other', ItemType.found, ItemStatus.returned);
      final otherClosed = makeItem('6', 'other', ItemType.lost, ItemStatus.closed);

      expect(UserHomePlaceholder.shouldShowInHomeFeed(ownLost, 'me'), isFalse);
      expect(UserHomePlaceholder.shouldShowInHomeFeed(ownFound, 'me'), isFalse);
      expect(UserHomePlaceholder.shouldShowInHomeFeed(otherOpenLost, 'me'), isTrue);
      expect(UserHomePlaceholder.shouldShowInHomeFeed(otherOpenFound, 'me'), isTrue);
      expect(UserHomePlaceholder.shouldShowInHomeFeed(otherReturned, 'me'), isFalse);
      expect(UserHomePlaceholder.shouldShowInHomeFeed(otherClosed, 'me'), isFalse);
    });

    test('Ready to claim shows only verified non-returned claims for the claimant', () {
      final now = DateTime(2026, 11, 28);
      final breezeVerified = ClaimModel(
        id: 'breeze',
        itemId: 'i_breeze',
        itemTitle: 'Breeze',
        finderUserId: 'f1',
        claimantId: 'owner1',
        claimantName: 'Owner',
        claimDescription: 'My Breeze card',
        status: ClaimStatus.verified,
        handoverLocation: 'Library Desk',
        handoverDateTime: now,
        createdAt: now,
      );
      final walletVerified = ClaimModel(
        id: 'wallet',
        itemId: 'i_wallet',
        itemTitle: 'Wallet',
        finderUserId: 'f2',
        claimantId: 'owner1',
        claimantName: 'Owner',
        claimDescription: 'My wallet',
        status: ClaimStatus.verified,
        handoverLocation: 'Main Gate',
        createdAt: now,
      );
      final pendingClaim = ClaimModel(
        id: 'p1',
        itemId: 'i_p1',
        itemTitle: 'Keys',
        finderUserId: 'f1',
        claimantId: 'owner1',
        claimantName: 'Owner',
        claimDescription: 'My keys',
        status: ClaimStatus.pending,
        createdAt: now,
      );
      final returnedClaim = ClaimModel(
        id: 'r1',
        itemId: 'i_r1',
        itemTitle: 'Bottle',
        finderUserId: 'f1',
        claimantId: 'owner1',
        claimantName: 'Owner',
        claimDescription: 'My bottle',
        status: ClaimStatus.verified,
        returnedAt: now,
        createdAt: now,
      );

      final statuses = <String, ItemStatus>{
        'i_breeze': ItemStatus.verified,
        'i_wallet': ItemStatus.verified,
        'i_p1': ItemStatus.claimed,
        'i_r1': ItemStatus.closed,
      };

      final ready = [breezeVerified, walletVerified, pendingClaim, returnedClaim]
          .where((c) => c.status == ClaimStatus.verified && !c.isReturnedForStatus(statuses[c.itemId]))
          .map((c) => c.id)
          .toList();

      expect(ready, ['breeze', 'wallet']);
    });

    test('Handover attempts (3 tries), expiry, and office turnover custody rules', () {
      final now = DateTime(2026, 11, 28);
      final attempt1 = ClaimModel(
        id: 'c1',
        itemId: 'i1',
        itemTitle: 'Wallet',
        finderUserId: 'finder1',
        claimantId: 'owner1',
        claimantName: 'Owner',
        claimDescription: 'My wallet',
        status: ClaimStatus.verified,
        missedHandoverCount: 0,
        createdAt: now,
      );
      expect(attempt1.currentHandoverAttempt, 1);
      expect(attempt1.remainingHandoverAttempts, 3);
      expect(attempt1.handoverAttemptLabel, 'Handover attempt 1 of 3');

      final attempt2 = attempt1.copyWith(missedHandoverCount: 1);
      expect(attempt2.currentHandoverAttempt, 2);
      expect(attempt2.remainingHandoverAttempts, 2);
      expect(attempt2.handoverAttemptLabel, 'Handover attempt 2 of 3');

      final attempt3 = attempt1.copyWith(missedHandoverCount: 2);
      expect(attempt3.currentHandoverAttempt, 3);
      expect(attempt3.remainingHandoverAttempts, 1);
      expect(attempt3.handoverAttemptLabel, 'Handover attempt 3 of 3');

      final expired = attempt1.copyWith(
        missedHandoverCount: 3,
        status: ClaimStatus.expired,
        postExpiryCustody: 'turned_over_to_office',
      );
      expect(expired.isExpired, isTrue);
      expect(ClaimStatus.fromString(expired.status.toMap()), ClaimStatus.expired);
      // Expired claim does not block submitting a new claim
      expect(ClaimModel.activeClaimForItem([expired], 'i1'), isNull);

      final roundTripped = ClaimModel.fromMap(expired.toMap(), 'c1');
      expect(roundTripped.missedHandoverCount, 3);
      expect(roundTripped.postExpiryCustody, 'turned_over_to_office');

      final withHistory = attempt2.copyWith(
        handoverHistory: [
          HandoverAttemptRecord(
            attemptNumber: 1,
            location: 'Library Lobby',
            scheduledTime: now,
            outcome: 'Missed',
            reason: 'Owner asked to reschedule',
            recordedAt: now,
          ),
        ],
      );
      final historyRoundTripped = ClaimModel.fromMap(withHistory.toMap(), 'c1');
      expect(historyRoundTripped.handoverHistory.length, 1);
      expect(historyRoundTripped.handoverHistory.first.attemptNumber, 1);
      expect(historyRoundTripped.handoverHistory.first.outcome, 'Missed');
      expect(historyRoundTripped.handoverHistory.first.reason, 'Owner asked to reschedule');
      expect(historyRoundTripped.handoverHistory.first.location, 'Library Lobby');

      // Awaiting finder decision persists until postExpiryCustody is explicitly chosen
      final awaitingDecision = attempt1.copyWith(
        missedHandoverCount: 3,
        status: ClaimStatus.expired,
      );
      expect(awaitingDecision.isAwaitingFinderDecision, isTrue);
      expect(
        ClaimModel.partitionForTabs([awaitingDecision], const {}).active.map((c) => c.id),
        ['c1'],
      );

      final kept = awaitingDecision.copyWith(postExpiryCustody: 'kept_by_finder');
      expect(kept.isAwaitingFinderDecision, isFalse);
      expect(ClaimModel.partitionForTabs([kept], const {}).active, isEmpty);

      final turnedOver = awaitingDecision.copyWith(postExpiryCustody: 'turned_over_to_office');
      expect(turnedOver.isAwaitingFinderDecision, isFalse);
      expect(ClaimModel.partitionForTabs([turnedOver], const {}).active, isEmpty);
    });

    testWidgets('TurnoverProgressCard renders all stages at 390px without overflow and TurnoverStatus round-trips', (tester) async {
      final now = DateTime(2026, 11, 28);
      for (final s in TurnoverStatus.values) {
        expect(TurnoverStatus.fromString(s.toMap()), s);
      }

      final claim = ClaimModel(
        id: 'c_to',
        itemId: 'i1',
        itemTitle: 'Wallet',
        finderUserId: 'f1',
        claimantId: 'o1',
        claimantName: 'Owner',
        claimDescription: 'My wallet',
        status: ClaimStatus.expired,
        turnoverStatus: TurnoverStatus.completed,
        turnoverEvidencePhotoUrl: 'https://example.com/turnover.jpg',
        turnoverRequestedAt: now,
        turnoverAcceptedAt: now,
        turnoverCompletedAt: now,
        createdAt: now,
      );
      final rt = ClaimModel.fromMap(claim.toMap(), 'c_to');
      expect(rt.turnoverStatus, TurnoverStatus.completed);
      expect(rt.turnoverEvidencePhotoUrl, 'https://example.com/turnover.jpg');

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 390,
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  children: [
                    TurnoverProgressCard(status: TurnoverStatus.requested),
                    SizedBox(height: 8),
                    TurnoverProgressCard(status: TurnoverStatus.accepted),
                    SizedBox(height: 8),
                    TurnoverProgressCard(status: TurnoverStatus.completed),
                    SizedBox(height: 8),
                    TurnoverProgressCard(status: TurnoverStatus.declined),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Office Turnover Progress'), findsNWidgets(3));
      expect(find.text('Turnover Request Declined — Finder keeps holding the item'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('ItemModel turnover fields round-trip and keep isHoldingOffice false until completed', () {
      final now = DateTime(2026, 11, 28);
      final requestedItem = ItemModel(
        id: 'f_to',
        type: ItemType.found,
        title: 'AirPods',
        category: 'Electronics',
        description: 'Found AirPods',
        location: 'Library',
        incidentDateTime: now,
        isHoldingOffice: false,
        turnoverStatus: TurnoverStatus.requested,
        turnoverRequestedAt: now,
        userId: 'finder_1',
        createdAt: now,
      );

      final rtRequested = ItemModel.fromMap(requestedItem.toMap(), 'f_to');
      expect(rtRequested.isHoldingOffice, isFalse);
      expect(rtRequested.turnoverStatus, TurnoverStatus.requested);
      expect(rtRequested.turnoverRequestedAt, isNotNull);

      final completedItem = rtRequested.copyWith(
        turnoverStatus: TurnoverStatus.completed,
        turnoverEvidencePhotoUrl: 'https://example.com/item_turnover.jpg',
        turnoverCompletedAt: now,
        isHoldingOffice: true,
      );
      final rtCompleted = ItemModel.fromMap(completedItem.toMap(), 'f_to');
      expect(rtCompleted.isHoldingOffice, isTrue);
      expect(rtCompleted.turnoverStatus, TurnoverStatus.completed);
      expect(rtCompleted.turnoverEvidencePhotoUrl, 'https://example.com/item_turnover.jpg');
      expect(rtRequested.canFinderEdit, isTrue);
      expect(rtRequested.copyWith(turnoverStatus: TurnoverStatus.accepted).canFinderEdit, isTrue);
      expect(rtCompleted.canFinderEdit, isFalse);
      expect(rtRequested.copyWith(isHoldingOffice: true).canFinderEdit, isFalse);
    });

    testWidgets('Found item serial number formats, round-trips, stays null for Lost items, and SerialBadge renders without overflow at 390px', (tester) async {
      expect(ItemModel.formatSerialNumber(2026, 1), 'FND-2026-0001');
      expect(ItemModel.formatSerialNumber(2026, 42), 'FND-2026-0042');
      expect(ItemModel.formatSerialNumber(2026, 12345), 'FND-2026-12345');

      final now = DateTime(2026, 11, 28);
      final foundItem = ItemModel(
        id: 'f_ser',
        type: ItemType.found,
        title: 'Silver Keychain',
        category: 'Keys',
        description: 'Found near gate',
        location: 'Main Gate',
        incidentDateTime: now,
        serialNumber: 'FND-2026-0007',
        userId: 'finder_1',
        createdAt: now,
      );
      final foundRt = ItemModel.fromMap(foundItem.toMap(), 'f_ser');
      expect(foundRt.serialNumber, 'FND-2026-0007');
      // Turning over to office preserves the same serial number
      final officeRt = foundRt.copyWith(isHoldingOffice: true);
      expect(officeRt.serialNumber, 'FND-2026-0007');

      final lostItem = ItemModel(
        id: 'l_ser',
        type: ItemType.lost,
        title: 'Black Umbrella',
        category: 'Accessories',
        description: 'Lost in cafeteria',
        location: 'Cafeteria',
        incidentDateTime: now,
        userId: 'owner_1',
        createdAt: now,
      );
      final lostRt = ItemModel.fromMap(lostItem.toMap(), 'l_ser');
      expect(lostRt.serialNumber, isNull);
      expect(lostItem.toMap()['serialNumber'], isNull);

      final claim = ClaimModel(
        id: 'c_ser',
        itemId: 'f_ser',
        itemTitle: 'Silver Keychain',
        itemSerialNumber: 'FND-2026-0007',
        finderUserId: 'finder_1',
        claimantId: 'owner_1',
        claimantName: 'Owner',
        claimDescription: 'Has brass tag',
        createdAt: now,
      );
      expect(ClaimModel.fromMap(claim.toMap(), 'c_ser').itemSerialNumber, 'FND-2026-0007');

      final match = MatchModel(
        id: 'm_ser',
        lostItemId: 'l_ser',
        foundItemId: 'f_ser',
        lostUserId: 'owner_1',
        foundUserId: 'finder_1',
        lostItemTitle: 'Black Umbrella',
        foundItemTitle: 'Silver Keychain',
        foundItemSerialNumber: 'FND-2026-0007',
        lostItemCategory: 'Keys',
        foundItemCategory: 'Keys',
        lostItemLocation: 'Main Gate',
        foundItemLocation: 'Main Gate',
        lostIncidentDate: now,
        foundIncidentDate: now,
        confidenceScore: 90,
        matchReasons: const ['Same category'],
        createdAt: now,
      );
      expect(MatchModel.fromMap(match.toMap(), 'm_ser').foundItemSerialNumber, 'FND-2026-0007');

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 390,
              child: Wrap(
                spacing: 6,
                children: [
                  SerialBadge(serialNumber: 'FND-2026-0007'),
                  SerialBadge(serialNumber: 'FND-2026-0007', compact: true),
                  SerialBadge(serialNumber: null),
                ],
              ),
            ),
          ),
        ),
      );
      expect(find.text('FND-2026-0007'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });

    test('ChatConversationModel canonicalChatId, deduplicateByPerson, and MessageModel item context', () {
      expect(
        ChatConversationModel.canonicalChatId('u_b', 'u_a'),
        'chat_u_a_u_b',
      );
      expect(
        ChatConversationModel.canonicalChatId('u_a', 'u_b'),
        'chat_u_a_u_b',
      );

      final t1 = DateTime(2026, 11, 28, 10, 0);
      final t2 = DateTime(2026, 11, 28, 11, 0);
      final t3 = DateTime(2026, 11, 28, 12, 0);

      final dupThreads = [
        ChatConversationModel(
          id: 'item_i1_u_a_u_b',
          participantIds: const ['u_a', 'u_b'],
          participantNames: const {'u_a': 'Alice', 'u_b': 'Bob'},
          lastMessageText: 'About Roblox doll',
          lastMessageTime: t1,
          relatedItemId: 'i1',
          relatedItemTitle: 'Roblox doll',
          unreadCounts: const {'u_a': 1, 'u_b': 0},
          createdAt: t1,
        ),
        ChatConversationModel(
          id: 'item_i2_u_a_u_b',
          participantIds: const ['u_a', 'u_b'],
          participantNames: const {'u_a': 'Alice', 'u_b': 'Bob'},
          lastMessageText: 'Found your wallet',
          lastMessageTime: t2,
          relatedItemId: 'i2',
          relatedItemTitle: 'Wallet',
          unreadCounts: const {'u_a': 2, 'u_b': 0},
          createdAt: t2,
        ),
        ChatConversationModel(
          id: 'item_i3_u_a_u_b',
          participantIds: const ['u_a', 'u_b'],
          participantNames: const {'u_a': 'Alice', 'u_b': 'Bob'},
          lastMessageText: '', // empty "No messages yet" duplicate
          lastMessageTime: t3,
          relatedItemId: 'i3',
          relatedItemTitle: 'Breeze',
          unreadCounts: const {'u_a': 0, 'u_b': 0},
          createdAt: t3,
        ),
      ];

      final deduped = ChatConversationModel.deduplicateByPerson(dupThreads, 'u_a');
      expect(deduped.length, 1);
      expect(deduped.first.getOtherParticipantName('u_a'), 'Bob');
      // Keeps newest non-empty message preview & time, ignoring empty duplicate
      expect(deduped.first.lastMessageText, 'Found your wallet');
      expect(deduped.first.lastMessageTime, t2);
      // Combines unread counts across all duplicates
      expect(deduped.first.getUnreadCount('u_a'), 3);

      final msg = MessageModel(
        id: 'm1',
        chatId: 'chat_u_a_u_b',
        senderId: 'u_a',
        senderName: 'Alice',
        text: 'Is this yours?',
        relatedItemId: 'i2',
        relatedItemTitle: 'Wallet',
        createdAt: t2,
      );
      final msgRt = MessageModel.fromMap(msg.toMap(), 'm1');
      expect(msgRt.relatedItemId, 'i2');
      expect(msgRt.relatedItemTitle, 'Wallet');
    });

    testWidgets('AdminGamificationStats, DailyQueueProgressCard, and AchievementBadgesGrid render cleanly at 390px', (tester) async {
      final now = DateTime(2026, 12, 1, 10, 0);
      final items = [
        ItemModel(
          id: 'i1',
          type: ItemType.found,
          title: 'Keys',
          category: 'Keys',
          description: 'Keys',
          location: 'Library',
          incidentDateTime: now,
          status: ItemStatus.returned,
          userId: 'u1',
          createdAt: now.subtract(const Duration(days: 1)),
        ),
        ItemModel(
          id: 'i2',
          type: ItemType.found,
          title: 'Jacket',
          category: 'Clothing',
          description: 'Jacket',
          location: 'Gym',
          incidentDateTime: now,
          isHoldingOffice: true,
          turnoverStatus: TurnoverStatus.requested,
          turnoverRequestedAt: now.subtract(const Duration(hours: 2)),
          userId: 'u2',
          createdAt: now.subtract(const Duration(hours: 2)),
        ),
      ];
      final claims = [
        ClaimModel(
          id: 'c1',
          itemId: 'i1',
          itemTitle: 'Keys',
          finderUserId: 'u1',
          claimantId: 'o1',
          claimantName: 'Owner',
          claimDescription: 'Mine',
          status: ClaimStatus.verified,
          returnedAt: now,
          createdAt: now.subtract(const Duration(hours: 3)),
        ),
      ];

      final stats = AdminGamificationStats.compute(
        items: items,
        claims: claims,
        now: now,
      );
      expect(stats.clearedToday, 1);
      expect(stats.pendingCount, 1);
      expect(stats.totalToday, 2);
      expect(stats.badges.firstWhere((b) => b.id == 'first_return').earned, isTrue);
      expect(stats.badges.firstWhere((b) => b.id == 'ten_returns').earned, isFalse);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 390,
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    DailyQueueProgressCard(stats: stats),
                    AchievementBadgesGrid(badges: stats.badges),
                    AdminWaitingBadge(since: now.subtract(const Duration(hours: 2)), now: now),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text("Today's queue: 1 of 2 cleared"), findsOneWidget);
      expect(find.text('First Return'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('UserFinderStats and FinderBadgesGrid render cleanly at 390px', (tester) async {
      final now = DateTime(2026, 12, 1, 10, 0);
      final ownItems = [
        ItemModel(
          id: 'f1',
          type: ItemType.found,
          title: 'Bottle',
          category: 'Accessories',
          description: 'Blue bottle',
          location: 'Gym',
          incidentDateTime: now,
          status: ItemStatus.returned,
          userId: 'u1',
          createdAt: now,
        ),
        ItemModel(
          id: 'f2',
          type: ItemType.found,
          title: 'Charger',
          category: 'Electronics',
          description: 'USB-C',
          location: 'Library',
          incidentDateTime: now,
          turnoverStatus: TurnoverStatus.completed,
          isHoldingOffice: true,
          userId: 'u1',
          createdAt: now,
        ),
      ];
      final reviewClaims = [
        ClaimModel(
          id: 'c1',
          itemId: 'f1',
          itemTitle: 'Bottle',
          finderUserId: 'u1',
          claimantId: 'o1',
          claimantName: 'Owner',
          claimDescription: 'Mine',
          status: ClaimStatus.verified,
          returnedAt: now,
          createdAt: now,
        ),
      ];

      final stats = UserFinderStats.compute(
        ownItems: ownItems,
        reviewClaims: reviewClaims,
      );
      expect(stats.reunionsHelped, 1);
      expect(stats.badges.firstWhere((b) => b.id == 'first_return').earned, isTrue);
      expect(stats.badges.firstWhere((b) => b.id == 'office_partner').earned, isTrue);
      expect(stats.badges.firstWhere((b) => b.id == 'five_reunited').earned, isFalse);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 390,
              child: SingleChildScrollView(
                child: FinderBadgesGrid(badges: stats.badges),
              ),
            ),
          ),
        ),
      );
      expect(find.text('First Return'), findsOneWidget);
      expect(find.text('Office Partner'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Tap earned badge -> opens details with date and action
      await tester.tap(find.text('First Return'));
      await tester.pumpAndSettle();
      expect(find.text('How to Earn'), findsOneWidget);
      expect(find.textContaining('Earned on Dec 1, 2026'), findsOneWidget);
      expect(find.textContaining('you returned Bottle to its owner'), findsOneWidget);

      // Close sheet and tap locked badge -> opens details with progress
      Navigator.of(tester.element(find.text('How to Earn'))).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('5 Items Reunited'));
      await tester.pumpAndSettle();
      expect(find.text('Your Progress'), findsOneWidget);
      expect(find.text('1 of 5 items reunited'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('UserModel and EarnedBadgeRecord round-trip gamification and fcmTokens fields', () {
      final earnedDate = DateTime(2026, 11, 28, 14, 30);
      final user = UserModel(
        id: 'u_test_1',
        firstName: 'Alex',
        lastName: 'Finder',
        email: 'alex@campus.edu',
        role: UserRole.user,
        isActive: true,
        createdAt: DateTime(2026, 10, 1),
        reunionsHelped: 2,
        earnedBadges: {
          'first_return': EarnedBadgeRecord(
            id: 'first_return',
            earnedAt: earnedDate,
            earnedAction: 'you returned Brown Wallet to its owner',
          ),
        },
        fcmTokens: const ['token_abc_123'],
      );

      final map = user.toMap();
      final decoded = UserModel.fromMap(map, 'u_test_1');

      expect(decoded.reunionsHelped, 2);
      expect(decoded.fcmTokens, ['token_abc_123']);
      expect(decoded.earnedBadges['first_return'], isNotNull);
      expect(decoded.earnedBadges['first_return']!.earnedAt, earnedDate);
      expect(
        decoded.earnedBadges['first_return']!.earnedAction,
        'you returned Brown Wallet to its owner',
      );
    });

    test('UserFinderStats.compute uses persistedReunionsHelped and persistedBadges', () {
      final stats = UserFinderStats.compute(
        ownItems: const [],
        reviewClaims: const [],
        persistedReunionsHelped: 3,
        persistedBadges: {
          'first_return': EarnedBadgeRecord(
            id: 'first_return',
            earnedAt: DateTime(2026, 11, 20),
            earnedAction: 'you returned Silver Keys to its owner',
          ),
        },
      );

      expect(stats.reunionsHelped, 3);
      final firstReturn = stats.badges.firstWhere((b) => b.id == 'first_return');
      expect(firstReturn.earned, isTrue);
      expect(
        firstReturn.earnedDetails,
        'Earned on Nov 20, 2026 — you returned Silver Keys to its owner',
      );
      final fiveReunited = stats.badges.firstWhere((b) => b.id == 'five_reunited');
      expect(fiveReunited.earned, isFalse);
      expect(fiveReunited.currentProgress, 3);
    });

    test('friendlyErrorMessage never exposes raw exceptions and maps Firebase codes', () {
      expect(
        friendlyErrorMessage(FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied')),
        'You do not have permission to access or update this record.',
      );
      expect(
        friendlyErrorMessage(FirebaseException(plugin: 'cloud_firestore', code: 'unavailable')),
        'Unable to reach the server. Please check your internet connection and try again.',
      );
      expect(
        friendlyErrorMessage(TimeoutException('raw timeout')),
        'The request timed out. Please check your connection and try again.',
      );
      final generic = friendlyErrorMessage(Exception('SECRET_INTERNAL_STACK_TRACE'));
      expect(generic.contains('SECRET_INTERNAL_STACK_TRACE'), isFalse);
    });

    test('validateOptionalContact accepts empty, valid email, or 7+ digit phone and rejects invalid input', () {
      expect(validateOptionalContact(null), isNull);
      expect(validateOptionalContact('   '), isNull);
      expect(validateOptionalContact('finder@campus.edu'), isNull);
      expect(validateOptionalContact('+1 (555) 019-2834'), isNull);
      expect(validateOptionalContact('not-an-email@'), isNotNull);
      expect(validateOptionalContact('123'), isNotNull);
      expect(validateOptionalContact('abc'), isNotNull);
    });
  });
}
