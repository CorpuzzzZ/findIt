import 'package:flutter_test/flutter_test.dart';
import 'package:findit_app/models/item_model.dart';
import 'package:findit_app/services/matching_engine_service.dart';

void main() {
  group('MatchingEngineService Unit Tests', () {
    final engine = MatchingEngineService();

    test('High confidence match for identical category, keyword, and location', () {
      final lostBottle = ItemModel(
        id: 'lost_1',
        type: ItemType.lost,
        title: 'Silver Hydro Flask 32oz',
        category: 'Electronics', // or general/other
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

      // Score should be high (Category: 35 + Title: 25 + Location: 18 + Date: 12 = 90)
      expect(result.score, greaterThanOrEqualTo(75));
      expect(result.reasons.any((r) => r.contains('category')), isTrue);
      expect(result.reasons.any((r) => r.contains('Location') || r.contains('location')), isTrue);
      expect(result.reasons.any((r) => r.contains('flask') || r.contains('hydro')), isTrue);
    });

    test('Unrelated items do not reach the 40% possible match threshold', () {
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

      expect(result.score, lessThan(40));
    });
  });
}
