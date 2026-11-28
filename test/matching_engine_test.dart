import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:findit_app/models/item_model.dart';
import 'package:findit_app/models/match_model.dart';
import 'package:findit_app/services/matching_engine_service.dart';

void main() {
  group('MatchingEngineService Unit Tests', () {
    final engine = MatchingEngineService();

    test('High confidence match for identical category, keyword, and location without photos', () {
      final lostBottle = ItemModel(
        id: 'lost_1',
        type: ItemType.lost,
        title: 'Silver Hydro Flask 32oz',
        category: 'Electronics',
        description: 'Lost my metallic silver hydro flask water bottle near the quiet study desks',
        location: 'Library',
        incidentDateTime: DateTime(2026, 11, 15, 10, 0),
        userId: 'user_A',
        createdAt: DateTime(2026, 11, 15, 10, 30),
      );

      final foundBottle = ItemModel(
        id: 'found_1',
        type: ItemType.found,
        title: 'Found Hydro Flask bottle',
        category: 'Electronics',
        description: 'Found a silver hydro flask bottle on the 2nd floor library table',
        location: 'Library',
        incidentDateTime: DateTime(2026, 11, 15, 12, 0),
        userId: 'user_B',
        createdAt: DateTime(2026, 11, 15, 12, 30),
      );

      final result = engine.evaluateSimilarity(lostBottle, foundBottle);

      // Score should be high (Category + Title/Desc scaled up to 75 + Location + Date)
      expect(result.score, greaterThanOrEqualTo(75));
      expect(result.reasons.any((r) => r.toLowerCase().contains('category')), isTrue);
      expect(result.reasons.any((r) => r.toLowerCase().contains('location')), isTrue);
      expect(result.reasons.any((r) => r.toLowerCase().contains('flask') || r.toLowerCase().contains('hydro')), isTrue);
    });

    test('Unrelated items do not reach the 50% possible match threshold', () {
      final lostKeys = ItemModel(
        id: 'lost_keys',
        type: ItemType.lost,
        title: 'Brass Dorm Room Key',
        category: 'Keys',
        description: 'Set of 2 brass keys with blue lanyard',
        location: 'Gym',
        incidentDateTime: DateTime(2026, 11, 1, 9, 0),
        userId: 'user_A',
        createdAt: DateTime(2026, 11, 1, 9, 30),
      );

      final foundLaptop = ItemModel(
        id: 'found_laptop',
        type: ItemType.found,
        title: 'MacBook Air Charger',
        category: 'Electronics',
        description: 'White Apple magsafe charger found plugged into canteen outlet',
        location: 'Canteen',
        incidentDateTime: DateTime(2026, 11, 15, 14, 0),
        userId: 'user_B',
        createdAt: DateTime(2026, 11, 15, 14, 30),
      );

      final result = engine.evaluateSimilarity(lostKeys, foundLaptop);

      expect(result.score, lessThan(50));
      expect(result.score, lessThan(40));
    });

    test('Visual photo similarity scoring with decoded image pixels (up to 50 points)', () {
      // Create valid base64 PNG images for black backpack
      final blackBag = img.Image(width: 32, height: 32);
      img.fill(blackBag, color: img.ColorRgba8(20, 20, 20, 255));
      final base64Photo1 = 'data:image/png;base64,${base64Encode(img.encodePng(blackBag))}';
      final base64Photo2 = 'data:image/png;base64,${base64Encode(img.encodePng(blackBag))}';

      final lostItemWithPhoto = ItemModel(
        id: 'lost_photo_1',
        type: ItemType.lost,
        title: 'Black Samsonite Backpack',
        category: 'Bags',
        description: 'Black laptop backpack with two compartments',
        location: 'Engineering Building',
        photoUrls: [base64Photo1],
        incidentDateTime: DateTime(2026, 11, 20, 9, 0),
        userId: 'user_A',
        createdAt: DateTime(2026, 11, 20, 9, 30),
      );

      final foundItemWithPhoto = ItemModel(
        id: 'found_photo_1',
        type: ItemType.found,
        title: 'Found Samsonite Backpack',
        category: 'Bags',
        description: 'Found black backpack in 3rd floor hallway',
        location: 'Engineering Building',
        photoUrls: [base64Photo2],
        incidentDateTime: DateTime(2026, 11, 20, 11, 0),
        userId: 'user_B',
        createdAt: DateTime(2026, 11, 20, 11, 30),
      );

      final result = engine.evaluateSimilarity(lostItemWithPhoto, foundItemWithPhoto);

      // Photo match should yield high score (photo: 50 + desc: ~30-40 + context: ~10 = 85+)
      expect(result.score, greaterThanOrEqualTo(85));
      expect(result.reasons.any((r) => r.contains('Visual photo match')), isTrue);
    });

    test('Visual photo similarity with decoded image bytes in ImageCacheManager', () {
      final brownWallet = img.Image(width: 32, height: 32);
      img.fill(brownWallet, color: img.ColorRgba8(139, 69, 19, 255));
      final walletBytes = img.encodePng(brownWallet);
      ImageCacheManager.put('https://storage.googleapis.com/app/brown_wallet_1.png', walletBytes);
      ImageCacheManager.put('https://storage.googleapis.com/app/brown_wallet_2.png', walletBytes);

      final lostWallet = ItemModel(
        id: 'lost_wallet',
        type: ItemType.lost,
        title: 'Leather Wallet',
        category: 'Accessories',
        description: 'Brown bifold wallet',
        location: 'Food Court',
        photoUrls: ['https://storage.googleapis.com/app/brown_wallet_1.png'],
        incidentDateTime: DateTime(2026, 11, 20, 12, 0),
        userId: 'user_A',
        createdAt: DateTime(2026, 11, 20, 12, 10),
      );

      final foundWallet = ItemModel(
        id: 'found_wallet',
        type: ItemType.found,
        title: 'Brown Bifold Wallet',
        category: 'Accessories',
        description: 'Found leather wallet on food court chair',
        location: 'Food Court',
        photoUrls: ['https://storage.googleapis.com/app/brown_wallet_2.png'],
        incidentDateTime: DateTime(2026, 11, 20, 13, 0),
        userId: 'user_B',
        createdAt: DateTime(2026, 11, 20, 13, 10),
      );

      final result = engine.evaluateSimilarity(lostWallet, foundWallet);

      expect(result.score, greaterThanOrEqualTo(80));
      expect(result.reasons.any((r) => r.contains('Visual photo match')), isTrue);
    });

    test('Regression test: Navy structured tote vs beige slouchy hobo bag must score 0% and produce no match', () {
      // Studio light-grey background (228, 228, 228) with centered navy structured tote RGB(43, 65, 100)
      final navyBag = img.Image(width: 48, height: 48);
      img.fill(navyBag, color: img.ColorRgba8(228, 228, 228, 255));
      img.fillRect(navyBag, x1: 12, y1: 8, x2: 36, y2: 40, color: img.ColorRgba8(43, 65, 100, 255));
      final navyBase64 = 'data:image/png;base64,${base64Encode(img.encodePng(navyBag))}';

      // Studio light-grey background (228, 228, 228) with centered beige slouchy hobo RGB(181, 167, 146)
      final beigeBag = img.Image(width: 48, height: 48);
      img.fill(beigeBag, color: img.ColorRgba8(228, 228, 228, 255));
      img.fillRect(beigeBag, x1: 6, y1: 18, x2: 42, y2: 38, color: img.ColorRgba8(181, 167, 146, 255));
      final beigeBase64 = 'data:image/png;base64,${base64Encode(img.encodePng(beigeBag))}';

      final lostNavyTote = ItemModel(
        id: 'lost_navy_tote',
        type: ItemType.lost,
        title: 'Bag',
        category: 'Wallets & Bags',
        description: 'Dark navy structured tote bag',
        location: 'Canteen',
        photoUrls: [navyBase64],
        incidentDateTime: DateTime(2026, 11, 26, 8, 59),
        userId: 'user_A',
        createdAt: DateTime(2026, 11, 26, 9, 0),
      );

      final foundBeigeHobo = ItemModel(
        id: 'found_beige_hobo',
        type: ItemType.found,
        title: 'Bag',
        category: 'Wallets & Bags',
        description: 'Light beige slouchy hobo bag',
        location: 'Canteen',
        photoUrls: [beigeBase64],
        incidentDateTime: DateTime(2026, 11, 26, 9, 2),
        userId: 'user_B',
        createdAt: DateTime(2026, 11, 26, 9, 5),
      );

      final result = engine.evaluateSimilarity(lostNavyTote, foundBeigeHobo);

      // Log measured RGBs and sub-scores for verification
      // ignore: avoid_print
      print('Lost avg colour: ${result.lostAvgColor}, Found avg colour: ${result.foundAvgColor}');
      // ignore: avoid_print
      print('Colour similarity: ${result.colorSimilarityPercent}%, Form similarity: ${result.formSimilarityPercent}%, Total score: ${result.score}%');

      expect(result.lostAvgColor?.r, closeTo(43, 2));
      expect(result.lostAvgColor?.g, closeTo(65, 2));
      expect(result.lostAvgColor?.b, closeTo(100, 2));
      expect(result.foundAvgColor?.r, closeTo(181, 2));
      expect(result.foundAvgColor?.g, closeTo(167, 2));
      expect(result.foundAvgColor?.b, closeTo(146, 2));
      expect(result.colorSimilarityPercent, lessThan(10));

      // Total score MUST be strictly 0% when photos are not similar
      expect(result.score, equals(0));
      // Reason must display measured sub-scores and NEVER display a fake match
      expect(result.reasons.any((r) => r.contains('Colour similarity:') && r.contains('Form similarity:')), isTrue);
      expect(result.reasons.any((r) => r.contains('Visual photo match')), isFalse);
    });

    test('Text and metadata can never create a match by themselves when photos differ in form/shape', () {
      // Both black bags (identical color), but completely different form/shape:
      // Tall vertical sling bag (16x48) vs flat wide duffel (48x16) with distinct gradient structures
      final tallShape = img.Image(width: 16, height: 48);
      img.fill(tallShape, color: img.ColorRgba8(30, 30, 30, 255));
      for (int y = 0; y < 48; y++) {
        tallShape.setPixelRgba(8, y, 200, 200, 200, 255);
      }

      final wideShape = img.Image(width: 48, height: 16);
      img.fill(wideShape, color: img.ColorRgba8(30, 30, 30, 255));
      for (int x = 0; x < 48; x++) {
        wideShape.setPixelRgba(x, 8, 200, 200, 200, 255);
      }

      final itemA = ItemModel(
        id: 'lost_bag_shape_1',
        type: ItemType.lost,
        title: 'Black Gym Bag',
        category: 'Wallets & Bags',
        description: 'Black gym workout bag with straps',
        location: 'Gymnasium',
        photoUrls: ['data:image/png;base64,${base64Encode(img.encodePng(tallShape))}'],
        incidentDateTime: DateTime(2026, 11, 26, 10, 0),
        userId: 'user_A',
        createdAt: DateTime(2026, 11, 26, 10, 5),
      );

      final itemB = ItemModel(
        id: 'found_bag_shape_2',
        type: ItemType.found,
        title: 'Black Gym Bag',
        category: 'Wallets & Bags',
        description: 'Black gym workout bag with straps',
        location: 'Gymnasium',
        photoUrls: ['data:image/png;base64,${base64Encode(img.encodePng(wideShape))}'],
        incidentDateTime: DateTime(2026, 11, 26, 10, 2),
        userId: 'user_B',
        createdAt: DateTime(2026, 11, 26, 10, 10),
      );

      final result = engine.evaluateSimilarity(itemA, itemB);

      // Metadata & text are identical, but photos differ in form/shape -> MUST score 0%
      expect(result.score, equals(0));
      expect(result.reasons.any((r) => r.contains('Visual photo mismatch')), isTrue);
    });

    test('Description similarity scoring with TF-IDF, bigram phrases, and Levenshtein', () {
      final lostLaptop = ItemModel(
        id: 'lost_laptop',
        type: ItemType.lost,
        title: 'Space Gray MacBook Pro 16-inch',
        category: 'Electronics',
        description: 'Space Gray Apple MacBook Pro M2 with university stickers on the lid',
        location: 'Library 3rd Floor',
        incidentDateTime: DateTime(2026, 11, 20, 14, 0),
        userId: 'user_A',
        createdAt: DateTime(2026, 11, 20, 14, 15),
      );

      final foundLaptop = ItemModel(
        id: 'found_laptop',
        type: ItemType.found,
        title: 'Found Apple MacBook Pro',
        category: 'Electronics',
        description: 'Apple MacBook Pro space gray laptop left on study desk with stickers',
        location: 'Library',
        incidentDateTime: DateTime(2026, 11, 20, 15, 0),
        userId: 'user_B',
        createdAt: DateTime(2026, 11, 20, 15, 15),
      );

      final result = engine.evaluateSimilarity(lostLaptop, foundLaptop);

      // Should have matching bigrams and keywords
      expect(result.score, greaterThanOrEqualTo(80));
      expect(result.reasons.any((r) => r.contains('phrase') || r.contains('title') || r.contains('keyword')), isTrue);
    });

    test('Detailed description text similarity scales up to 75 points when photos are absent', () {
      // Items with detailed description match but slightly different location
      final lostItem = ItemModel(
        id: 'lost_calc',
        type: ItemType.lost,
        title: 'Casio fx-991EX ClassWiz Scientific Calculator',
        category: 'Electronics',
        description: 'Black and white Casio fx-991EX scientific calculator with solar panel',
        location: 'Room 201',
        incidentDateTime: DateTime(2026, 11, 21, 8, 0),
        userId: 'user_A',
        createdAt: DateTime(2026, 11, 21, 8, 30),
      );

      final foundItem = ItemModel(
        id: 'found_calc',
        type: ItemType.found,
        title: 'Found Casio fx-991EX ClassWiz Calculator',
        category: 'Electronics',
        description: 'Found scientific calculator Casio fx-991EX with solar cell',
        location: 'Science Building Hallway',
        incidentDateTime: DateTime(2026, 11, 21, 10, 0),
        userId: 'user_B',
        createdAt: DateTime(2026, 11, 21, 10, 30),
      );

      final result = engine.evaluateSimilarity(lostItem, foundItem);

      // Even without photos and with different locations, detailed description enables score >= 50%
      expect(result.score, greaterThanOrEqualTo(50));
      expect(result.reasons.any((r) => r.contains('casio') || r.contains('fx-991ex') || r.contains('title')), isTrue);
    });

    test('Strict 80% threshold: items below 80% do not qualify as a match', () {
      final lostCap = ItemModel(
        id: 'lost_cap',
        type: ItemType.lost,
        title: 'Nike Black Baseball Cap',
        category: 'Clothing',
        description: 'Black sports cap with white swoosh logo',
        location: 'Basketball Court',
        incidentDateTime: DateTime(2026, 11, 10, 16, 0),
        userId: 'user_A',
        createdAt: DateTime(2026, 11, 10, 16, 30),
      );

      final foundJacket = ItemModel(
        id: 'found_jacket',
        type: ItemType.found,
        title: 'Adidas Black Track Jacket',
        category: 'Clothing',
        description: 'Black zip jacket with white stripes',
        location: 'Grandstand',
        incidentDateTime: DateTime(2026, 11, 20, 17, 0),
        userId: 'user_B',
        createdAt: DateTime(2026, 11, 20, 17, 30),
      );

      final result = engine.evaluateSimilarity(lostCap, foundJacket);

      // Only category matches (Clothing) and minimal keyword 'black', days apart: score is well under 80%
      expect(result.score, lessThan(80));
    });

    test('Best-first sorting orders matches by confidenceScore desc, createdAt desc as tie-breaker', () {
      final now = DateTime.now();
      final match1 = MatchModel(
        id: 'm1',
        lostItemId: 'l1',
        foundItemId: 'f1',
        lostItemTitle: 'Item 1',
        foundItemTitle: 'Found 1',
        lostItemCategory: 'General',
        foundItemCategory: 'General',
        lostItemLocation: 'A',
        foundItemLocation: 'A',
        lostUserId: 'u1',
        foundUserId: 'u2',
        lostIncidentDate: now,
        foundIncidentDate: now,
        confidenceScore: 84,
        matchReasons: ['Reason A'],
        createdAt: now.subtract(const Duration(minutes: 30)),
      );

      final match2 = MatchModel(
        id: 'm2',
        lostItemId: 'l2',
        foundItemId: 'f2',
        lostItemTitle: 'Item 2',
        foundItemTitle: 'Found 2',
        lostItemCategory: 'General',
        foundItemCategory: 'General',
        lostItemLocation: 'A',
        foundItemLocation: 'A',
        lostUserId: 'u1',
        foundUserId: 'u2',
        lostIncidentDate: now,
        foundIncidentDate: now,
        confidenceScore: 92,
        matchReasons: ['Reason B'],
        createdAt: now.subtract(const Duration(hours: 1)),
      );

      final match3 = MatchModel(
        id: 'm3',
        lostItemId: 'l3',
        foundItemId: 'f3',
        lostItemTitle: 'Item 3',
        foundItemTitle: 'Found 3',
        lostItemCategory: 'General',
        foundItemCategory: 'General',
        lostItemLocation: 'A',
        foundItemLocation: 'A',
        lostUserId: 'u1',
        foundUserId: 'u2',
        lostIncidentDate: now,
        foundIncidentDate: now,
        confidenceScore: 92,
        matchReasons: ['Reason C'],
        createdAt: now, // newer tie-breaker
      );

      final match4 = MatchModel(
        id: 'm4',
        lostItemId: 'l4',
        foundItemId: 'f4',
        lostItemTitle: 'Item 4',
        foundItemTitle: 'Found 4',
        lostItemCategory: 'General',
        foundItemCategory: 'General',
        lostItemLocation: 'A',
        foundItemLocation: 'A',
        lostUserId: 'u1',
        foundUserId: 'u2',
        lostIncidentDate: now,
        foundIncidentDate: now,
        confidenceScore: 80,
        matchReasons: ['Reason D'],
        createdAt: now,
      );

      final list = [match1, match2, match3, match4];

      // Sort best-first
      list.sort((a, b) {
        final scoreComp = b.confidenceScore.compareTo(a.confidenceScore);
        if (scoreComp != 0) return scoreComp;
        return b.createdAt.compareTo(a.createdAt);
      });

      expect(list[0].id, 'm3'); // 92% (newer)
      expect(list[1].id, 'm2'); // 92% (older)
      expect(list[2].id, 'm1'); // 84%
      expect(list[3].id, 'm4'); // 80%
    });

    test('MatchModel confidenceLabel and score format properly', () {
      final now = DateTime.now();
      final match = MatchModel(
        id: 'm_label',
        lostItemId: 'lost_x',
        foundItemId: 'found_y',
        lostItemTitle: 'Keys',
        foundItemTitle: 'Keys',
        lostItemCategory: 'Keys',
        foundItemCategory: 'Keys',
        lostItemLocation: 'Gate 1',
        foundItemLocation: 'Gate 1',
        lostUserId: 'u1',
        foundUserId: 'u2',
        lostIncidentDate: now,
        foundIncidentDate: now,
        confidenceScore: 85,
        matchReasons: ['Exact category', 'Exact location'],
        createdAt: now,
      );

      // Verify formatted score and label on MatchModel
      expect('${match.confidenceScore}% match', '85% match');
      expect(match.scoreLabel, '85% match');
      expect(match.confidenceLabel, '85% match • Possible match');
    });

    test('Ready to claim: Verified — awaiting claim status, transitions, and holder labels', () {
      expect(ItemStatus.verifiedAwaitingClaim.displayName, 'Verified — awaiting claim');
      expect(ItemStatus.verifiedAwaitingClaim.toMap(), 'verified_awaiting_claim');
      expect(ItemStatus.fromString('verified_awaiting_claim'), ItemStatus.verifiedAwaitingClaim);

      final flow = ItemStatus.orderedFlow;
      expect(flow.indexOf(ItemStatus.possibleMatch), lessThan(flow.indexOf(ItemStatus.verifiedAwaitingClaim)));
      expect(flow.indexOf(ItemStatus.verifiedAwaitingClaim), lessThan(flow.indexOf(ItemStatus.claimed)));

      expect(ItemStatus.reported.canTransitionTo(ItemStatus.verifiedAwaitingClaim), isTrue);
      expect(ItemStatus.possibleMatch.canTransitionTo(ItemStatus.verifiedAwaitingClaim), isTrue);
      expect(ItemStatus.verifiedAwaitingClaim.canTransitionTo(ItemStatus.claimed), isTrue);

      final now = DateTime.now();
      final finderVerified = ItemModel(
        id: 'f_finder',
        type: ItemType.found,
        title: 'AirPods Pro',
        category: 'Electronics',
        description: 'Found AirPods Pro case',
        location: 'Library',
        incidentDateTime: now,
        status: ItemStatus.verifiedAwaitingClaim,
        verifiedByRole: 'finder',
        userId: 'u_finder',
        createdAt: now,
      );
      expect(finderVerified.verifiedHolderLabel, 'Verified by finder');

      final adminVerified = finderVerified.copyWith(
        verifiedByRole: 'admin',
        isHoldingOffice: true,
      );
      expect(adminVerified.verifiedHolderLabel, 'Verified by admin — at the office');

      // Lost item flow must exclude Verified — awaiting claim
      final lostFlow = ItemStatus.flowForType(ItemType.lost);
      expect(lostFlow.contains(ItemStatus.verifiedAwaitingClaim), isFalse);
      expect(lostFlow, [
        ItemStatus.reported,
        ItemStatus.possibleMatch,
        ItemStatus.claimed,
        ItemStatus.verified,
        ItemStatus.returned,
        ItemStatus.closed,
      ]);
      expect(ItemStatus.possibleMatch.nextStatusForType(ItemType.lost), ItemStatus.claimed);
      expect(ItemStatus.possibleMatch.nextStatusForType(ItemType.found), ItemStatus.verifiedAwaitingClaim);
    });

    test('Possible matches filter excludes pairs where either item is Returned or Closed', () {
      final now = DateTime.now();
      final match = MatchModel(
        id: 'l1_f1',
        lostItemId: 'l1',
        foundItemId: 'f1',
        lostItemTitle: 'Keys',
        foundItemTitle: 'Keys',
        lostItemCategory: 'Keys',
        foundItemCategory: 'Keys',
        lostItemLocation: 'Gate 1',
        foundItemLocation: 'Gate 1',
        lostUserId: 'u1',
        foundUserId: 'u2',
        lostIncidentDate: now,
        foundIncidentDate: now,
        confidenceScore: 88,
        matchReasons: ['Visual photo match'],
        createdAt: now,
      );

      // Active statuses remain visible
      expect(
        MatchingEngineService.isMatchActive(match, {
          'l1': ItemStatus.possibleMatch,
          'f1': ItemStatus.verifiedAwaitingClaim,
        }),
        isTrue,
      );
      expect(
        MatchingEngineService.isMatchActive(match, {
          'l1': ItemStatus.claimed,
          'f1': ItemStatus.verified,
        }),
        isTrue,
      );

      // Either item Returned -> excluded
      expect(
        MatchingEngineService.isMatchActive(match, {
          'l1': ItemStatus.returned,
          'f1': ItemStatus.possibleMatch,
        }),
        isFalse,
      );
      expect(
        MatchingEngineService.isMatchActive(match, {
          'l1': ItemStatus.possibleMatch,
          'f1': ItemStatus.returned,
        }),
        isFalse,
      );

      // Either item Closed -> excluded
      expect(
        MatchingEngineService.isMatchActive(match, {
          'l1': ItemStatus.closed,
          'f1': ItemStatus.verifiedAwaitingClaim,
        }),
        isFalse,
      );
      expect(
        MatchingEngineService.isMatchActive(match, {
          'l1': ItemStatus.reported,
          'f1': ItemStatus.closed,
        }),
        isFalse,
      );
    });

    test('Acceptance test: Same item lost at Library and found at Canteen with differently worded descriptions scores >= 80%', () {
      final crimsonWallet = img.Image(width: 48, height: 48);
      img.fill(crimsonWallet, color: img.ColorRgba8(228, 228, 228, 255));
      img.fillRect(crimsonWallet, x1: 10, y1: 12, x2: 38, y2: 36, color: img.ColorRgba8(135, 25, 45, 255));
      final walletPhoto = 'data:image/png;base64,${base64Encode(img.encodePng(crimsonWallet))}';

      final lostAtLibrary = ItemModel(
        id: 'lost_lib',
        type: ItemType.lost,
        title: 'Crimson Billfold',
        category: 'Wallets & Bags',
        description: 'Dropped my dark red hide billfold containing a transit pass and scuffed corners',
        location: 'Library',
        photoUrls: [walletPhoto],
        incidentDateTime: DateTime(2026, 11, 27, 9, 0),
        userId: 'u_lost',
        createdAt: DateTime(2026, 11, 27, 9, 10),
      );

      final foundAtCanteen = ItemModel(
        id: 'found_canteen',
        type: ItemType.found,
        title: 'Burgundy Purse',
        category: 'Wallets & Bags',
        description: 'Picked up a wine leather wallet with a bus card inside and worn edges',
        location: 'Canteen',
        photoUrls: [walletPhoto],
        incidentDateTime: DateTime(2026, 11, 27, 11, 0),
        userId: 'u_found',
        createdAt: DateTime(2026, 11, 27, 11, 5),
      );

      final result = engine.evaluateSimilarity(lostAtLibrary, foundAtCanteen);

      // Different location (Library vs Canteen) and differently worded descriptions still score >= 80%
      expect(result.score, greaterThanOrEqualTo(80));
      expect(result.reasons.any((r) => r.contains('Description meaning match')), isTrue);
    });

    test('Acceptance test: Brown bifold wallet at Gym vs Library with money/ID descriptions scores >= 80%', () {
      // Lost wallet photo: average colour RGB(101, 64, 51)
      final lostWalletImg = img.Image(width: 48, height: 48);
      img.fill(lostWalletImg, color: img.ColorRgba8(228, 228, 228, 255));
      img.fillRect(lostWalletImg, x1: 8, y1: 12, x2: 40, y2: 36, color: img.ColorRgba8(101, 64, 51, 255));
      final lostPhoto = 'data:image/png;base64,${base64Encode(img.encodePng(lostWalletImg))}';

      // Found wallet photo: average colour RGB(103, 64, 50) (slightly shifted framing)
      final foundWalletImg = img.Image(width: 48, height: 48);
      img.fill(foundWalletImg, color: img.ColorRgba8(225, 225, 225, 255));
      img.fillRect(foundWalletImg, x1: 9, y1: 13, x2: 41, y2: 37, color: img.ColorRgba8(103, 64, 50, 255));
      final foundPhoto = 'data:image/png;base64,${base64Encode(img.encodePng(foundWalletImg))}';

      final lostWallet = ItemModel(
        id: 'lost_wallet_gym',
        type: ItemType.lost,
        title: 'Wallet',
        category: 'Wallets & Bags',
        description: 'Brown Wallet, have a money inside and ID',
        location: 'Gym',
        photoUrls: [lostPhoto],
        incidentDateTime: DateTime(2026, 11, 27, 10, 0),
        userId: 'u_lost',
        createdAt: DateTime(2026, 11, 27, 10, 15),
      );

      final foundWallet = ItemModel(
        id: 'found_wallet_lib',
        type: ItemType.found,
        title: 'Wallet',
        category: 'Wallets & Bags',
        description: 'Color brown, It have a personal ID cards',
        location: 'Library',
        photoUrls: [foundPhoto],
        incidentDateTime: DateTime(2026, 11, 27, 14, 0),
        userId: 'u_found',
        createdAt: DateTime(2026, 11, 27, 14, 15),
      );

      final result = engine.evaluateSimilarity(lostWallet, foundWallet);

      // ignore: avoid_print
      print('Wallet pair avg colours: ${result.lostAvgColor} vs ${result.foundAvgColor}');
      // ignore: avoid_print
      print(
        'Wallet pair sub-scores -> Colour similarity: ${result.colorSimilarityPercent}%, '
        'Form similarity: ${result.formSimilarityPercent}%, '
        'Description similarity: ${result.descriptionSimilarityPercent}%, '
        'Total score: ${result.score}%',
      );

      expect(result.colorSimilarityPercent, greaterThanOrEqualTo(90));
      expect(result.formSimilarityPercent, greaterThanOrEqualTo(75));
      expect(result.descriptionSimilarityPercent, greaterThanOrEqualTo(85));
      expect(result.score, greaterThanOrEqualTo(80));
    });

    test('Finished items (Returned, Closed, Resolved/Solved) are excluded from Possible matches and Ready to claim', () {
      final resolvedItem = ItemModel.fromMap({'status': 'resolved', 'type': 'found'}, 'r1');
      final solvedItem = ItemModel.fromMap({'status': 'verified_awaiting_claim', 'isSolved': true, 'type': 'found'}, 'r2');
      final returnedItem = ItemModel.fromMap({'status': 'returned', 'type': 'lost'}, 'r3');
      final activeItem = ItemModel.fromMap({'status': 'verified_awaiting_claim', 'type': 'found'}, 'r4');

      expect(resolvedItem.status, ItemStatus.closed);
      expect(resolvedItem.isFinished, isTrue);
      expect(solvedItem.status, ItemStatus.closed);
      expect(solvedItem.isFinished, isTrue);
      expect(returnedItem.isFinished, isTrue);
      expect(activeItem.isFinished, isFalse);
      expect(activeItem.status, ItemStatus.verifiedAwaitingClaim);
    });

    test('Possible matches are displayed only to the Lost-item poster per post', () {
      final now = DateTime.now();
      final matchWhereUserALost = MatchModel(
        id: 'l1_f1',
        lostItemId: 'l1',
        foundItemId: 'f1',
        lostItemTitle: 'Blue Wallet',
        foundItemTitle: 'Blue Wallet',
        lostItemCategory: 'Wallet',
        foundItemCategory: 'Wallet',
        lostItemLocation: 'Library',
        foundItemLocation: 'Library',
        lostUserId: 'userA',
        foundUserId: 'userB',
        lostIncidentDate: now,
        foundIncidentDate: now,
        confidenceScore: 92,
        matchReasons: ['Same category'],
        createdAt: now,
      );
      final matchWhereUserAFound = MatchModel(
        id: 'l2_f2',
        lostItemId: 'l2',
        foundItemId: 'f2',
        lostItemTitle: 'Keys',
        foundItemTitle: 'Keys',
        lostItemCategory: 'Keys',
        foundItemCategory: 'Keys',
        lostItemLocation: 'Gym',
        foundItemLocation: 'Gym',
        lostUserId: 'userC',
        foundUserId: 'userA',
        lostIncidentDate: now,
        foundIncidentDate: now,
        confidenceScore: 90,
        matchReasons: ['Same category'],
        createdAt: now,
      );

      final statuses = {
        'l1': ItemStatus.possibleMatch,
        'f1': ItemStatus.possibleMatch,
        'l2': ItemStatus.possibleMatch,
        'f2': ItemStatus.possibleMatch,
      };
      final allMatches = [matchWhereUserALost, matchWhereUserAFound];

      // User A posted both a lost item (l1) and a found item (f2): sees only their lost post's match
      final userAMatches = MatchingEngineService.filterMatchesForLostUser(allMatches, 'userA', statuses);
      expect(userAMatches.map((m) => m.id).toList(), ['l1_f1']);

      // User B posted only a found item (f1): Possible matches is empty
      final userBMatches = MatchingEngineService.filterMatchesForLostUser(allMatches, 'userB', statuses);
      expect(userBMatches, isEmpty);

      // User C posted lost item (l2): sees their lost post's match
      final userCMatches = MatchingEngineService.filterMatchesForLostUser(allMatches, 'userC', statuses);
      expect(userCMatches.map((m) => m.id).toList(), ['l2_f2']);
    });

    test('Possible matches keeps unverified/pending/rejected claims and excludes verified claims', () {
      final now = DateTime.now();
      final match = MatchModel(
        id: 'l1_f1',
        lostItemId: 'l1',
        foundItemId: 'f1',
        lostItemTitle: 'Breeze Card',
        foundItemTitle: 'Breeze Card',
        lostItemCategory: 'Cards & IDs',
        foundItemCategory: 'Cards & IDs',
        lostItemLocation: 'Library',
        foundItemLocation: 'Library',
        lostUserId: 'lostOwner',
        foundUserId: 'finderUser',
        lostIncidentDate: now,
        foundIncidentDate: now,
        confidenceScore: 95,
        matchReasons: ['Same category'],
        createdAt: now,
      );

      final statuses = {'l1': ItemStatus.possibleMatch, 'f1': ItemStatus.possibleMatch};

      // 1. No verified claim yet (none, pending, or rejected) -> remains in Possible matches for lostOwner
      expect(
        MatchingEngineService.filterMatchesForLostUser([match], 'lostOwner', statuses, verifiedClaimItemIds: const {}).map((m) => m.id),
        ['l1_f1'],
      );

      // 2. Claim verified by finder/admin -> leaves Possible matches
      expect(
        MatchingEngineService.filterMatchesForLostUser([match], 'lostOwner', statuses, verifiedClaimItemIds: {'f1'}),
        isEmpty,
      );

      // 3. Finder never sees the match in Possible matches
      expect(
        MatchingEngineService.filterMatchesForLostUser([match], 'finderUser', statuses),
        isEmpty,
      );
    });
  });
}
