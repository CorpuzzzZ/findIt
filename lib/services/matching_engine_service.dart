import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/item_model.dart';
import '../models/match_model.dart';
import '../models/notification_model.dart';
import 'firestore_service.dart';

class MatchEvaluationResult {
  final int score;
  final List<String> reasons;

  const MatchEvaluationResult({required this.score, required this.reasons});
}

class MatchingEngineService {
  final FirebaseFirestore? _customFirestore;
  final FirestoreService? _customFirestoreService;

  MatchingEngineService({
    FirebaseFirestore? firestore,
    FirestoreService? firestoreService,
  })  : _customFirestore = firestore,
        _customFirestoreService = firestoreService;

  FirebaseFirestore get _firestore => _customFirestore ?? FirebaseFirestore.instance;
  FirestoreService get _firestoreService => _customFirestoreService ?? FirestoreService();

  CollectionReference get _matchesCollection => _firestore.collection('matches');
  CollectionReference get _itemsCollection => _firestore.collection('items');

  static const Set<String> _stopWords = {
    'the', 'a', 'an', 'and', 'or', 'in', 'on', 'at', 'to', 'for', 'of',
    'with', 'by', 'from', 'my', 'is', 'it', 'this', 'that', 'lost', 'found',
    'item', 'items', 'please', 'help', 'was', 'were', 'have', 'has', 'had',
    'near', 'around', 'about', 'some', 'any', 'one', 'two', 'left'
  };

  /// Tokenize text into normalized significant keywords
  List<String> _extractKeywords(String text) {
    return text
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((word) => word.length >= 3 && !_stopWords.contains(word))
        .toSet()
        .toList();
  }

  /// Evaluates two items and computes a confidence score (0 - 100) and match reasons
  MatchEvaluationResult evaluateSimilarity(ItemModel lostItem, ItemModel foundItem) {
    int score = 0;
    final List<String> reasons = [];

    // 1. Category Similarity (Max 35 points)
    if (lostItem.category.toLowerCase() == foundItem.category.toLowerCase()) {
      score += 35;
      reasons.add('Identical category: ${lostItem.category}');
    } else if (lostItem.category == 'Other' || foundItem.category == 'Other' ||
        lostItem.category == 'Accessories' || foundItem.category == 'Accessories') {
      score += 15;
      reasons.add('Compatible category (${lostItem.category} & ${foundItem.category})');
    }

    // 2. Title & Description Keyword Overlap (Max 35 points)
    final lostKeywords = {
      ..._extractKeywords(lostItem.title),
      ..._extractKeywords(lostItem.description),
    };

    final foundKeywords = {
      ..._extractKeywords(foundItem.title),
      ..._extractKeywords(foundItem.description),
    };

    final matchedWords = lostKeywords.intersection(foundKeywords);

    // Also check direct title-word overlap
    final lostTitleWords = _extractKeywords(lostItem.title).toSet();
    final foundTitleWords = _extractKeywords(foundItem.title).toSet();
    final titleIntersection = lostTitleWords.intersection(foundTitleWords);

    if (titleIntersection.isNotEmpty) {
      score += 25;
      reasons.add('Matching title keyword(s): "${titleIntersection.join('", "')}"');
    } else if (matchedWords.isNotEmpty) {
      final pts = (matchedWords.length * 8).clamp(8, 20);
      score += pts;
      reasons.add('Shared descriptive keyword(s): "${matchedWords.take(3).join('", "')}"');
    }

    // 3. Location Similarity (Max 18 points)
    final lostLoc = lostItem.location.trim().toLowerCase();
    final foundLoc = foundItem.location.trim().toLowerCase();

    if (lostLoc.isNotEmpty && foundLoc.isNotEmpty) {
      if (lostLoc == foundLoc) {
        score += 18;
        reasons.add('Exact location match: ${lostItem.location}');
      } else if (lostLoc.contains(foundLoc) || foundLoc.contains(lostLoc)) {
        score += 12;
        reasons.add('Nearby location match: ${foundItem.location}');
      }
    }

    // 4. Date Proximity (Max 12 points)
    final diffDays = foundItem.incidentDateTime.difference(lostItem.incidentDateTime).inDays.abs();

    if (diffDays <= 1) {
      score += 12;
      reasons.add('Incident dates within 24 hours');
    } else if (diffDays <= 3) {
      score += 9;
      reasons.add('Incident dates within 3 days');
    } else if (diffDays <= 7) {
      score += 6;
      reasons.add('Incident dates within 1 week');
    } else if (diffDays <= 14) {
      score += 3;
      reasons.add('Incident dates within 2 weeks');
    }

    // Final score clamped to 0 - 99 (never 100% as matches are strictly possible, never confirmed)
    final finalScore = score.clamp(0, 95);

    return MatchEvaluationResult(score: finalScore, reasons: reasons);
  }

  /// Runs the rule-based matching engine for a newly posted or updated item
  Future<List<MatchModel>> runMatchingForItem(ItemModel sourceItem) async {
    // Only match open/non-flagged items
    if (sourceItem.status == ItemStatus.closed || sourceItem.status == ItemStatus.returned) {
      return [];
    }

    final oppositeType = sourceItem.isLost ? ItemType.found : ItemType.lost;

    // Fetch all open items of the opposite type from Firestore
    final querySnap = await _itemsCollection
        .where('type', isEqualTo: oppositeType.toMap())
        .get();

    final List<MatchModel> createdMatches = [];

    for (final doc in querySnap.docs) {
      final candidateItem = ItemModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);

      // Skip closed, returned or same user
      if (candidateItem.status == ItemStatus.closed ||
          candidateItem.status == ItemStatus.returned ||
          candidateItem.userId == sourceItem.userId) {
        continue;
      }

      final lostItem = sourceItem.isLost ? sourceItem : candidateItem;
      final foundItem = sourceItem.isLost ? candidateItem : sourceItem;

      final result = evaluateSimilarity(lostItem, foundItem);

      // Threshold: 40% confidence qualifies as a Possible match
      if (result.score >= 40) {
        final matchDocId = '${lostItem.id}_${foundItem.id}';

        final matchModel = MatchModel(
          id: matchDocId,
          lostItemId: lostItem.id,
          foundItemId: foundItem.id,
          lostItemTitle: lostItem.title,
          foundItemTitle: foundItem.title,
          lostItemCategory: lostItem.category,
          foundItemCategory: foundItem.category,
          lostItemLocation: lostItem.location,
          foundItemLocation: foundItem.location,
          lostItemPhoto: lostItem.photoUrls.isNotEmpty ? lostItem.photoUrls.first : null,
          foundItemPhoto: foundItem.photoUrls.isNotEmpty ? foundItem.photoUrls.first : null,
          lostUserId: lostItem.userId,
          foundUserId: foundItem.userId,
          lostIncidentDate: lostItem.incidentDateTime,
          foundIncidentDate: foundItem.incidentDateTime,
          confidenceScore: result.score,
          matchReasons: result.reasons,
          createdAt: DateTime.now(),
        );

        // Save to Firestore
        await _matchesCollection.doc(matchDocId).set(matchModel.toMap(), SetOptions(merge: true));
        createdMatches.add(matchModel);

        // Update matchedCount on both items
        await _incrementMatchedCount(lostItem.id);
        await _incrementMatchedCount(foundItem.id);

        // Advance status from 'reported' to 'possibleMatch' if currently reported
        if (lostItem.status == ItemStatus.reported) {
          await _firestoreService.updateItemStatus(lostItem.id, ItemStatus.possibleMatch, enforceFlow: false);
        }
        if (foundItem.status == ItemStatus.reported) {
          await _firestoreService.updateItemStatus(foundItem.id, ItemStatus.possibleMatch, enforceFlow: false);
        }

        // Notify both users about the candidate match
        try {
          await _firestoreService.createNotification(
            userId: lostItem.userId,
            title: 'Possible Match Found (${result.score}%)',
            body: 'A candidate match was found for your reported "${lostItem.title}": "${foundItem.title}".',
            type: NotificationType.match,
            referenceId: lostItem.id,
          );
          await _firestoreService.createNotification(
            userId: foundItem.userId,
            title: 'Possible Match Found (${result.score}%)',
            body: 'A candidate match was found for your turned-in "${foundItem.title}".',
            type: NotificationType.match,
            referenceId: foundItem.id,
          );
        } catch (_) {}
      }
    }

    return createdMatches;
  }

  /// Increments the matchedCount counter for an item
  Future<void> _incrementMatchedCount(String itemId) async {
    try {
      final matchesCount = await _matchesCollection
          .where('lostItemId', isEqualTo: itemId)
          .count()
          .get();
      final foundCount = await _matchesCollection
          .where('foundItemId', isEqualTo: itemId)
          .count()
          .get();
      final total = (matchesCount.count ?? 0) + (foundCount.count ?? 0);

      await _itemsCollection.doc(itemId).update({'matchedCount': total});
    } catch (_) {}
  }

  /// Streams possible matches involving a specific user (either as lost reporter or found reporter)
  Stream<List<MatchModel>> streamMatchesForUser(String userId) {
    return _matchesCollection
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => MatchModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
          .where((m) => (m.lostUserId == userId && !m.isDismissedByLost) ||
                        (m.foundUserId == userId && !m.isDismissedByFound))
          .toList();
    });
  }

  /// Streams possible matches for a specific item
  Stream<List<MatchModel>> streamMatchesForItem(String itemId) {
    return _matchesCollection
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => MatchModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
          .where((m) => m.lostItemId == itemId || m.foundItemId == itemId)
          .toList();
    });
  }

  /// Dismiss a match for a user
  Future<void> dismissMatch(String matchId, {required bool isLostUser}) async {
    final field = isLostUser ? 'isDismissedByLost' : 'isDismissedByFound';
    await _matchesCollection.doc(matchId).update({field: true});
  }

  /// Batch run engine across all open items
  Future<int> runMatchingForAllOpenItems() async {
    final lostSnap = await _itemsCollection
        .where('type', isEqualTo: 'lost')
        .get();

    int totalMatchesFound = 0;
    for (final doc in lostSnap.docs) {
      final item = ItemModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      final matches = await runMatchingForItem(item);
      totalMatchesFound += matches.length;
    }
    return totalMatchesFound;
  }
}
