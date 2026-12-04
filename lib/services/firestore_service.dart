import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/item_model.dart';
import '../models/claim_model.dart';
import '../models/notification_model.dart';
import '../models/message_model.dart';
import '../models/user_model.dart';
import '../models/audit_log_model.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Collection References
  CollectionReference get _itemsCollection => _firestore.collection('items');
  CollectionReference get _claimsCollection => _firestore.collection('claims');
  CollectionReference get _notificationsCollection => _firestore.collection('notifications');
  CollectionReference get _chatsCollection => _firestore.collection('chats');
  CollectionReference get _usersCollection => _firestore.collection('users');
  CollectionReference get _auditLogsCollection => _firestore.collection('audit_logs');
  CollectionReference get _pushQueueCollection => _firestore.collection('push_queue');

  // ==================== ITEMS ====================

  /// Stream items with optional filters
  Stream<List<ItemModel>> streamItems({
    ItemType? type,
    String? category,
    String? location,
    ItemStatus? status,
    bool excludeFlagged = true,
  }) {
    return _itemsCollection.snapshots().map((snapshot) {
      var items = snapshot.docs.map((doc) {
        return ItemModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
      if (items.any((i) => i.isFound && (i.serialNumber?.trim().isEmpty ?? true))) {
        backfillMissingFoundSerialNumbers();
      }

      // Sort in-memory by createdAt descending (avoids Firestore composite index requirements)
      items.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      if (type != null) {
        items = items.where((item) => item.type == type).toList();
      }
      if (category != null && category != 'All' && category.isNotEmpty) {
        if (category.toLowerCase() == 'other') {
          const standardCategories = [
            'electronics',
            'wallets & bags',
            'cards & ids',
            'keys',
            'books & stationery',
            'clothing',
            'accessories',
          ];
          items = items.where((item) {
            final catLower = item.category.toLowerCase();
            return catLower == 'other' || !standardCategories.contains(catLower);
          }).toList();
        } else {
          items = items.where((item) => item.category.toLowerCase() == category.toLowerCase()).toList();
        }
      }
      if (status != null) {
        items = items.where((item) => item.status == status).toList();
      }
      if (excludeFlagged) {
        items = items.where((item) => !item.isFlagged && item.status != ItemStatus.flagged).toList();
      }
      if (location != null && location != 'All' && location.isNotEmpty) {
        items = items.where((item) => item.location.toLowerCase().contains(location.toLowerCase())).toList();
      }

      return items;
    });
  }

  /// Stream verified found items waiting for their owner to claim them
  Stream<List<ItemModel>> streamVerifiedAwaitingClaimItems() {
    return _itemsCollection.snapshots().map((snapshot) {
      final items = snapshot.docs
          .map((doc) => ItemModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
          .where((item) =>
              item.isFound &&
              !item.isFlagged &&
              !item.isFinished &&
              item.status == ItemStatus.verifiedAwaitingClaim)
          .toList();
      items.sort((a, b) {
        final dateA = a.verifiedAt ?? a.updatedAt ?? a.createdAt;
        final dateB = b.verifiedAt ?? b.updatedAt ?? b.createdAt;
        return dateB.compareTo(dateA);
      });
      return items;
    });
  }

  /// Verify a found item so it appears in the Ready to claim tab
  Future<void> verifyFoundItem(
    String itemId, {
    required String verifiedByRole,
    required String verifiedById,
    bool atOffice = false,
  }) async {
    final doc = await _itemsCollection.doc(itemId).get();
    if (!doc.exists || doc.data() == null) {
      throw Exception('Item does not exist');
    }

    final currentItem = ItemModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
    if (!currentItem.isFound) {
      throw Exception('Only found items can be verified as ready to claim.');
    }
    if (currentItem.isFlagged || currentItem.status == ItemStatus.flagged) {
      throw Exception('Flagged items cannot be verified.');
    }
    if (currentItem.status != ItemStatus.reported &&
        currentItem.status != ItemStatus.possibleMatch) {
      throw Exception('Item is already "${currentItem.status.displayName}".');
    }

    final updateData = <String, dynamic>{
      'status': ItemStatus.verifiedAwaitingClaim.toMap(),
      'verifiedByRole': verifiedByRole,
      'verifiedById': verifiedById,
      'verifiedAt': Timestamp.now(),
      'updatedAt': Timestamp.now(),
    };
    if (atOffice) {
      updateData['isHoldingOffice'] = true;
    }

    await _itemsCollection.doc(itemId).update(updateData);

    // Notify lost-item owners whose match just moved to Ready to claim
    try {
      final matchesSnap = await _firestore
          .collection('matches')
          .where('foundItemId', isEqualTo: itemId)
          .get();
      final notifiedUsers = <String>{};
      for (final matchDoc in matchesSnap.docs) {
        final mData = matchDoc.data();
        final lostUserId = mData['lostUserId'] as String? ?? '';
        final score = (mData['confidenceScore'] as num?)?.toInt() ?? 0;
        final dismissedByLost = mData['isDismissedByLost'] as bool? ?? false;
        if (score >= 80 &&
            !dismissedByLost &&
            lostUserId.isNotEmpty &&
            lostUserId != verifiedById &&
            notifiedUsers.add(lostUserId)) {
          await createNotification(
            userId: lostUserId,
            title: 'Match Verified — Ready to Claim!',
            body: 'Your matched item "${currentItem.title}" has been verified and moved to Ready to claim.',
            type: NotificationType.match,
            referenceId: matchDoc.id,
          );
        }
      }
    } catch (_) {}
  }

  /// Stream item statuses keyed by itemId for reactive tab filtering.
  Stream<Map<String, ItemStatus>> streamItemStatuses() {
    return _itemsCollection.snapshots().map((snapshot) {
      final statuses = <String, ItemStatus>{};
      for (final doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>?;
        if (data != null) {
          final isSolved = (data['isResolved'] as bool? ?? false) ||
              (data['isSolved'] as bool? ?? false);
          statuses[doc.id] = isSolved
              ? ItemStatus.closed
              : ItemStatus.fromString(data['status'] as String?);
        }
      }
      return statuses;
    });
  }

  /// Stream a user's own items (includes their private details so they can manage their post)
  Stream<List<ItemModel>> streamUserOwnItems(String userId) {
    return _itemsCollection
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
      final items = snapshot.docs.map((doc) {
        return ItemModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
      if (items.any((i) => i.isFound && (i.serialNumber?.trim().isEmpty ?? true))) {
        backfillMissingFoundSerialNumbers();
      }
      items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return items;
    });
  }

  static Future<void>? _serialBackfillInFlight;

  /// Backfills sequential serial numbers for any existing Found items that were
  /// posted before serial numbers existed, in chronological `createdAt` order.
  /// Also propagates the assigned serial to any matching claims and matches.
  Future<void> backfillMissingFoundSerialNumbers() {
    if (_serialBackfillInFlight != null) return _serialBackfillInFlight!;
    final future = _runSerialBackfill();
    _serialBackfillInFlight = future.whenComplete(() {
      _serialBackfillInFlight = null;
    });
    return _serialBackfillInFlight!;
  }

  Future<void> _runSerialBackfill() async {
    try {
      final snap = await _itemsCollection.where('type', isEqualTo: 'found').get();
      final allFound = snap.docs
          .map((d) => ItemModel.fromMap(d.data() as Map<String, dynamic>, d.id))
          .toList();

      final missing = allFound
          .where((i) => (i.serialNumber?.trim().isEmpty ?? true))
          .toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

      if (missing.isEmpty) return;

      // Track highest sequence already present per year to prevent collisions.
      final maxExistingByYear = <int, int>{};
      for (final item in allFound) {
        final s = item.serialNumber?.trim() ?? '';
        final match = RegExp(r'^FND-(\d{4})-(\d+)$').firstMatch(s);
        if (match != null) {
          final y = int.tryParse(match.group(1)!);
          final seq = int.tryParse(match.group(2)!);
          if (y != null && seq != null) {
            final prev = maxExistingByYear[y] ?? 0;
            if (seq > prev) maxExistingByYear[y] = seq;
          }
        }
      }

      final missingByYear = <int, List<ItemModel>>{};
      for (final item in missing) {
        missingByYear.putIfAbsent(item.createdAt.year, () => []).add(item);
      }

      for (final entry in missingByYear.entries) {
        final year = entry.key;
        final yearItems = entry.value;
        final counterRef = _firestore.collection('counters').doc('found_serial_$year');

        final startSeq = await _firestore.runTransaction<int>((tx) async {
          final counterSnap = await tx.get(counterRef);
          final counterLast = (counterSnap.data()?['lastSequence'] as num?)?.toInt() ?? 0;
          final existingMax = maxExistingByYear[year] ?? 0;
          final base = counterLast > existingMax ? counterLast : existingMax;
          final newLast = base + yearItems.length;
          tx.set(
            counterRef,
            {
              'lastSequence': newLast,
              'year': year,
              'updatedAt': Timestamp.now(),
            },
            SetOptions(merge: true),
          );
          return base + 1;
        });

        for (var idx = 0; idx < yearItems.length; idx++) {
          final item = yearItems[idx];
          final serial = ItemModel.formatSerialNumber(year, startSeq + idx);
          await _itemsCollection.doc(item.id).update({'serialNumber': serial});

          final claimsSnap = await _claimsCollection.where('itemId', isEqualTo: item.id).get();
          for (final cDoc in claimsSnap.docs) {
            final cData = cDoc.data() as Map<String, dynamic>?;
            if ((cData?['itemSerialNumber'] as String?)?.trim().isEmpty ?? true) {
              await cDoc.reference.update({'itemSerialNumber': serial});
            }
          }

          final matchesSnap = await _firestore
              .collection('matches')
              .where('foundItemId', isEqualTo: item.id)
              .get();
          for (final mDoc in matchesSnap.docs) {
            final mData = mDoc.data() as Map<String, dynamic>?;
            if ((mData?['foundItemSerialNumber'] as String?)?.trim().isEmpty ?? true) {
              await mDoc.reference.update({'foundItemSerialNumber': serial});
            }
          }
        }
      }
    } catch (_) {
      // Best-effort backfill
    }
  }

  /// Generates a unique, monotonic, never-reused serial number for Found items,
  /// e.g. "FND-2026-0001".
  Future<String> _generateNextFoundSerialNumber() async {
    final year = DateTime.now().year;
    final counterRef = _firestore.collection('counters').doc('found_serial_$year');
    final nextSeq = await _firestore.runTransaction<int>((tx) async {
      final snap = await tx.get(counterRef);
      final lastSeq = (snap.data()?['lastSequence'] as num?)?.toInt() ?? 0;
      final next = lastSeq + 1;
      tx.set(
        counterRef,
        {
          'lastSequence': next,
          'year': year,
          'updatedAt': Timestamp.now(),
        },
        SetOptions(merge: true),
      );
      return next;
    });
    return ItemModel.formatSerialNumber(year, nextSeq);
  }

  /// Create a new item report. Found items automatically receive a unique
  /// sequential serial number; lost items never receive a serial number.
  Future<String> createItem(ItemModel item) async {
    final data = item.toMap();
    final privatePayload = <String, dynamic>{
      'userId': item.userId,
      if (item.privateDetails != null) 'privateDetails': item.privateDetails,
      if (item.lockScreenDetails != null) 'lockScreenDetails': item.lockScreenDetails,
      if (item.contactDetails != null) 'contactDetails': item.contactDetails,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    data.remove('privateDetails');
    data.remove('lockScreenDetails');
    data.remove('contactDetails');
    data['createdAt'] = FieldValue.serverTimestamp();
    data['updatedAt'] = FieldValue.serverTimestamp();
    if (item.isFound) {
      data['serialNumber'] =
          (item.serialNumber != null && item.serialNumber!.isNotEmpty)
              ? item.serialNumber
              : await _generateNextFoundSerialNumber();
    } else {
      data['serialNumber'] = null;
    }
    final docRef = await _itemsCollection.add(data);
    if (item.privateDetails != null ||
        item.lockScreenDetails != null ||
        item.contactDetails != null) {
      try {
        await _itemsCollection
            .doc(docRef.id)
            .collection('private')
            .doc('details')
            .set(privatePayload);
      } catch (_) {}
    }
    if (item.isFound && item.userId.isNotEmpty) {
      try {
        await syncUserFinderGamification(item.userId);
      } catch (_) {}
    }
    return docRef.id;
  }

  /// Update an existing item report (serialNumber is system-owned and immutable).
  Future<void> updateItem(ItemModel item) async {
    final data = item.toMap();
    final privatePayload = <String, dynamic>{
      'userId': item.userId,
      'privateDetails': item.privateDetails,
      'lockScreenDetails': item.lockScreenDetails,
      'contactDetails': item.contactDetails,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    data.remove('serialNumber');
    data.remove('privateDetails');
    data.remove('lockScreenDetails');
    data.remove('contactDetails');
    data['updatedAt'] = FieldValue.serverTimestamp();
    await _itemsCollection.doc(item.id).update(data);
    try {
      await _itemsCollection
          .doc(item.id)
          .collection('private')
          .doc('details')
          .set(privatePayload, SetOptions(merge: true));
    } catch (_) {}
  }

  /// Update item status following the strict ordered flow:
  /// Reported -> Possible match -> Claimed -> Verified -> Returned -> Closed
  Future<void> updateItemStatus(String itemId, ItemStatus targetStatus, {bool enforceFlow = true}) async {
    final doc = await _itemsCollection.doc(itemId).get();
    if (!doc.exists || doc.data() == null) {
      throw Exception('Item does not exist');
    }

    final currentItem = ItemModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);

    if (targetStatus == ItemStatus.verifiedAwaitingClaim) {
      throw Exception(
        'An item can only reach "Verified — awaiting claim" by completing the Verify Found Item action.',
      );
    }

    if (targetStatus == ItemStatus.closed && currentItem.status != ItemStatus.returned) {
      throw Exception(
        'An item can only become "Closed" after completing the return or resolution flow.',
      );
    }

    if (enforceFlow && !currentItem.status.canTransitionTo(targetStatus)) {
      throw Exception(
        'Invalid status transition from "${currentItem.status.displayName}" to "${targetStatus.displayName}". '
        'Status flow must strictly follow: Reported -> Possible match -> Claimed -> Verified -> Returned -> Closed.',
      );
    }

    await _itemsCollection.doc(itemId).update({
      'status': targetStatus.toMap(),
      'updatedAt': Timestamp.now(),
    });

    // When an item becomes Returned or Closed, remove all its matches from Possible matches
    if (targetStatus == ItemStatus.returned || targetStatus == ItemStatus.closed) {
      try {
        final matchesCol = _firestore.collection('matches');
        final lostMatches = await matchesCol.where('lostItemId', isEqualTo: itemId).get();
        for (final mDoc in lostMatches.docs) {
          await mDoc.reference.delete();
        }
        final foundMatches = await matchesCol.where('foundItemId', isEqualTo: itemId).get();
        for (final mDoc in foundMatches.docs) {
          await mDoc.reference.delete();
        }
      } catch (_) {}
    }

    if (targetStatus == ItemStatus.returned) {
      try {
        await createNotification(
          userId: currentItem.userId,
          title: 'Item Returned & Confirmed',
          body: 'Your item "${currentItem.title}" has been recorded as returned.',
          type: NotificationType.handover,
          referenceId: itemId,
        );
      } catch (_) {}
    }
  }

  /// Advance to next status in the flow
  Future<ItemStatus?> advanceItemStatus(String itemId) async {
    final doc = await _itemsCollection.doc(itemId).get();
    if (!doc.exists || doc.data() == null) return null;

    final currentItem = ItemModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
    final next = currentItem.status.nextStatusForType(currentItem.type);
    if (next == null ||
        next == ItemStatus.verifiedAwaitingClaim ||
        next == ItemStatus.closed) {
      return null;
    }
    await updateItemStatus(itemId, next, enforceFlow: true);
    return next;
  }

  /// Fetch confidential item details (owner & admin only per Firestore rules).
  Future<Map<String, dynamic>?> getItemPrivateDetails(String itemId) async {
    try {
      final privDoc = await _itemsCollection
          .doc(itemId)
          .collection('private')
          .doc('details')
          .get();
      if (privDoc.exists && privDoc.data() != null) {
        return privDoc.data()!;
      }
    } catch (_) {}
    return null;
  }

  /// Get item by ID (hydrates confidential details if caller is owner/admin).
  Future<ItemModel?> getItemById(String itemId) async {
    final doc = await _itemsCollection.doc(itemId).get();
    if (doc.exists && doc.data() != null) {
      final data = Map<String, dynamic>.from(doc.data() as Map<String, dynamic>);
      final priv = await getItemPrivateDetails(itemId);
      if (priv != null) {
        data['privateDetails'] ??= priv['privateDetails'];
        data['lockScreenDetails'] ??= priv['lockScreenDetails'];
        data['contactDetails'] ??= priv['contactDetails'];
      }
      return ItemModel.fromMap(data, doc.id);
    }
    return null;
  }

  /// Stream a single item in real-time
  Stream<ItemModel?> streamItemById(String itemId) {
    return _itemsCollection.doc(itemId).snapshots().map((doc) {
      if (doc.exists && doc.data() != null) {
        final item = ItemModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
        if (item.isFound && (item.serialNumber?.trim().isEmpty ?? true)) {
          backfillMissingFoundSerialNumbers();
        }
        return item;
      }
      return null;
    });
  }

  /// Delete / remove post (UC-04 Admin Moderation & user post deletion)
  Future<void> deleteItem(String itemId) async {
    await _itemsCollection.doc(itemId).delete();
  }

  /// Flag item post for moderation
  Future<void> flagItem(String itemId, {required String reason}) async {
    await _itemsCollection.doc(itemId).update({
      'isFlagged': true,
      'flagReason': reason,
      'status': ItemStatus.flagged.toMap(),
      'updatedAt': Timestamp.now(),
    });
  }

  /// Unflag item post (Admin restores it)
  Future<void> unflagItem(String itemId, {ItemStatus restoreStatus = ItemStatus.reported}) async {
    await _itemsCollection.doc(itemId).update({
      'isFlagged': false,
      'flagReason': null,
      'status': restoreStatus.toMap(),
      'updatedAt': Timestamp.now(),
    });
  }

  /// Stream all flagged items for Admin moderation queue
  Stream<List<ItemModel>> streamFlaggedItems() {
    return _itemsCollection
        .where('isFlagged', isEqualTo: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return ItemModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  /// Stream all reports for Admin Reports screen (both lost and found, any status)
  Stream<List<ItemModel>> streamAdminReports({ItemType? type, ItemStatus? status}) {
    return _itemsCollection.snapshots().map((snapshot) {
      var items = snapshot.docs.map((doc) {
        return ItemModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
      if (items.any((i) => i.isFound && (i.serialNumber?.trim().isEmpty ?? true))) {
        backfillMissingFoundSerialNumbers();
      }

      items.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      if (type != null) {
        items = items.where((item) => item.type == type).toList();
      }
      if (status != null) {
        items = items.where((item) => item.status == status).toList();
      }

      return items;
    });
  }

  // ==================== CLAIMS ====================

  Stream<List<ClaimModel>> streamClaims({
    String? claimantId,
    String? finderUserId,
    String? itemId,
    bool? isHoldingOffice,
    ClaimStatus? status,
  }) {
    Query query = _claimsCollection;
    if (claimantId != null) {
      query = query.where('claimantId', isEqualTo: claimantId);
    }
    if (finderUserId != null) {
      query = query.where('finderUserId', isEqualTo: finderUserId);
    }
    if (itemId != null) {
      query = query.where('itemId', isEqualTo: itemId);
    }
    if (isHoldingOffice != null) {
      query = query.where('isHoldingOffice', isEqualTo: isHoldingOffice);
    }
    if (status != null) {
      query = query.where('status', isEqualTo: status.toMap());
    }

    return query.snapshots().map((snapshot) {
      var claims = snapshot.docs.map((doc) {
        return ClaimModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();

      claims.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      return claims;
    });
  }

  Stream<ClaimModel?> streamClaimById(String claimId) {
    return _claimsCollection.doc(claimId).snapshots().map((doc) {
      if (doc.exists && doc.data() != null) {
        return ClaimModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }
      return null;
    });
  }

  Future<String> submitClaim(ClaimModel claim) async {
    final data = claim.toMap();
    final privateEvidence = <String, dynamic>{
      'claimantId': claim.claimantId,
      'finderUserId': claim.finderUserId,
      'isHoldingOffice': claim.isHoldingOffice,
      if (claim.marksOrScratches != null) 'marksOrScratches': claim.marksOrScratches,
      if (claim.brandOrColorDetails != null) 'brandOrColorDetails': claim.brandOrColorDetails,
      if (claim.contentsInside != null) 'contentsInside': claim.contentsInside,
      if (claim.lockCodeOrPasscode != null) 'lockCodeOrPasscode': claim.lockCodeOrPasscode,
      'proofPhotoUrls': claim.proofPhotoUrls,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    data.remove('marksOrScratches');
    data.remove('brandOrColorDetails');
    data.remove('contentsInside');
    data.remove('lockCodeOrPasscode');
    data.remove('proofPhotoUrls');
    data['createdAt'] = FieldValue.serverTimestamp();
    data['updatedAt'] = FieldValue.serverTimestamp();
    final docRef = await _claimsCollection.add(data);
    try {
      await _claimsCollection
          .doc(docRef.id)
          .collection('private')
          .doc('evidence')
          .set(privateEvidence);
    } catch (_) {}

    // Advance item status to Claimed if currently reported or possibleMatch
    try {
      final itemDoc = await _itemsCollection.doc(claim.itemId).get();
      if (itemDoc.exists && itemDoc.data() != null) {
        final data = itemDoc.data() as Map<String, dynamic>;
        final currentStatus = ItemStatus.fromString(data['status'] as String?);
        if (currentStatus == ItemStatus.reported ||
            currentStatus == ItemStatus.possibleMatch ||
            currentStatus == ItemStatus.verifiedAwaitingClaim) {
          await _itemsCollection.doc(claim.itemId).update({
            'status': ItemStatus.claimed.toMap(),
            'updatedAt': Timestamp.now(),
          });
        }
      }
    } catch (_) {}

    // Send notifications
    try {
      // 1. Notify finder
      if (claim.finderUserId.isNotEmpty && claim.finderUserId != claim.claimantId) {
        await createNotification(
          userId: claim.finderUserId,
          title: 'New Ownership Claim Submitted',
          body: '${claim.claimantName} submitted a claim for "${claim.itemTitle}".',
          type: NotificationType.claim,
          referenceId: docRef.id,
        );
      }
      // 2. Notify claimant
      await createNotification(
        userId: claim.claimantId,
        title: 'Claim Submitted Successfully',
        body: 'Your claim for "${claim.itemTitle}" has been submitted for review.',
        type: NotificationType.claim,
        referenceId: docRef.id,
      );
    } catch (_) {}

    return docRef.id;
  }

  Future<void> updateClaimStatus(
    String claimId,
    ClaimStatus status, {
    String? rejectionReason,
    String? verifiedById,
    String? handoverLocation,
    DateTime? handoverDateTime,
    String? itemId,
  }) async {
    final updateData = <String, dynamic>{
      'status': status.toMap(),
      'updatedAt': Timestamp.now(),
    };
    if (rejectionReason != null) {
      updateData['rejectionReason'] = rejectionReason;
    }
    if (verifiedById != null) {
      updateData['verifiedById'] = verifiedById;
    }
    if (handoverLocation != null) {
      updateData['handoverLocation'] = handoverLocation;
    }
    if (handoverDateTime != null) {
      updateData['handoverDateTime'] = Timestamp.fromDate(handoverDateTime);
    }

    await _claimsCollection.doc(claimId).update(updateData);

    // If verified, advance related item status to Verified
    if (status == ClaimStatus.verified && itemId != null) {
      try {
        await _itemsCollection.doc(itemId).update({
          'status': ItemStatus.verified.toMap(),
          'updatedAt': Timestamp.now(),
        });
      } catch (_) {}
    }

    // Send notifications on claim verification / rejection
    try {
      final claimDoc = await _claimsCollection.doc(claimId).get();
      if (claimDoc.exists && claimDoc.data() != null) {
        final c = ClaimModel.fromMap(claimDoc.data() as Map<String, dynamic>, claimDoc.id);
        if (status == ClaimStatus.verified) {
          await createNotification(
            userId: c.claimantId,
            title: 'Claim Verified!',
            body: 'Your claim for "${c.itemTitle}" was verified! Handover location: ${handoverLocation ?? "Lost & Found Office"}.',
            type: NotificationType.claim,
            referenceId: claimId,
          );
          if (c.finderUserId.isNotEmpty && c.finderUserId != c.claimantId) {
            await createNotification(
              userId: c.finderUserId,
              title: 'Claim Verified',
              body: 'The claim for "${c.itemTitle}" has been verified. Item is ready for handover.',
              type: NotificationType.claim,
              referenceId: claimId,
            );
          }
        } else if (status == ClaimStatus.rejected) {
          await createNotification(
            userId: c.claimantId,
            title: 'Claim Rejected',
            body: 'Your claim for "${c.itemTitle}" could not be verified${rejectionReason != null ? ": $rejectionReason" : "."}',
            type: NotificationType.claim,
            referenceId: claimId,
          );
        }
      }
    } catch (_) {}
  }

  /// Fetch private claim evidence (claimant, finder, or admin for office-held items).
  Future<Map<String, dynamic>?> getClaimPrivateEvidence(String claimId) async {
    try {
      final privDoc = await _claimsCollection
          .doc(claimId)
          .collection('private')
          .doc('evidence')
          .get();
      if (privDoc.exists && privDoc.data() != null) {
        return privDoc.data()!;
      }
    } catch (_) {}
    return null;
  }

  Future<ClaimModel?> getClaimById(String claimId) async {
    final doc = await _claimsCollection.doc(claimId).get();
    if (doc.exists && doc.data() != null) {
      final data = Map<String, dynamic>.from(doc.data() as Map<String, dynamic>);
      final priv = await getClaimPrivateEvidence(claimId);
      if (priv != null) {
        data['marksOrScratches'] ??= priv['marksOrScratches'];
        data['brandOrColorDetails'] ??= priv['brandOrColorDetails'];
        data['contentsInside'] ??= priv['contentsInside'];
        data['lockCodeOrPasscode'] ??= priv['lockCodeOrPasscode'];
        if ((data['proofPhotoUrls'] as List?)?.isEmpty ?? true) {
          data['proofPhotoUrls'] = priv['proofPhotoUrls'] ?? const [];
        }
      }
      return ClaimModel.fromMap(data, doc.id);
    }
    return null;
  }

  /// Marks the claimed item as Returned and automatically closes the case.
  /// Requires a return evidence photo URL for documentation.
  Future<void> markItemReturnedFromClaim(
    ClaimModel claim, {
    required String returnEvidencePhotoUrl,
  }) async {
    if (returnEvidencePhotoUrl.trim().isEmpty) {
      throw Exception('Return evidence photo is required to mark an item as Returned.');
    }

    await _claimsCollection.doc(claim.id).update({
      'returnEvidencePhotoUrl': returnEvidencePhotoUrl,
      'returnedAt': Timestamp.now(),
      'updatedAt': Timestamp.now(),
    });

    await updateItemStatus(claim.itemId, ItemStatus.returned, enforceFlow: false);
    await updateItemStatus(claim.itemId, ItemStatus.closed, enforceFlow: true);

    try {
      await createNotification(
        userId: claim.claimantId,
        title: 'Item Marked as Returned',
        body: '"${claim.itemTitle}" has been marked as returned and the case is now closed.',
        type: NotificationType.handover,
        referenceId: claim.id,
      );
    } catch (_) {}
    if (claim.finderUserId.isNotEmpty) {
      try {
        await syncUserFinderGamification(claim.finderUserId);
      } catch (_) {}
    }
  }

  /// Marks the current handover attempt as missed ("Owner did not show").
  /// - If attempts remain (< 3), schedules the next handover and notifies both sides.
  /// - If all 3 attempts are missed, expires the claim, re-opens the item for a new claim,
  ///   and notifies both sides.
  Future<int> markHandoverMissed(
    ClaimModel claim, {
    required String reason,
    required String nextLocation,
    DateTime? nextDateTime,
  }) async {
    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      throw Exception('Please provide a reason for the missed handover attempt.');
    }

    final doc = await _claimsCollection.doc(claim.id).get();
    final existingData = doc.exists && doc.data() != null
        ? doc.data() as Map<String, dynamic>
        : null;
    final currentMissed = existingData != null
        ? ((existingData['missedHandoverCount'] as num?)?.toInt() ??
            claim.missedHandoverCount)
        : claim.missedHandoverCount;
    final existingHistory = existingData != null
        ? ((existingData['handoverHistory'] as List<dynamic>?)
                ?.whereType<Map<String, dynamic>>()
                .toList() ??
            claim.handoverHistory.map((h) => h.toMap()).toList())
        : claim.handoverHistory.map((h) => h.toMap()).toList();

    final attemptRecord = HandoverAttemptRecord(
      attemptNumber: currentMissed + 1,
      location: claim.handoverLocation,
      scheduledTime: claim.handoverDateTime,
      outcome: 'Missed',
      reason: trimmedReason,
      recordedAt: DateTime.now(),
    );
    final updatedHistory = [...existingHistory, attemptRecord.toMap()];

    final newMissed = currentMissed + 1;

    if (newMissed < ClaimModel.maxHandoverAttempts) {
      await _claimsCollection.doc(claim.id).update({
        'missedHandoverCount': newMissed,
        'handoverHistory': updatedHistory,
        'handoverLocation': nextLocation,
        'handoverDateTime':
            nextDateTime != null ? Timestamp.fromDate(nextDateTime) : null,
        'updatedAt': Timestamp.now(),
      });

      final remaining = ClaimModel.maxHandoverAttempts - newMissed;
      final remainingText =
          '$remaining attempt${remaining == 1 ? '' : 's'} remaining';

      try {
        await createNotification(
          userId: claim.claimantId,
          title: 'Handover Attempt Missed',
          body:
              'Handover attempt ${currentMissed + 1} for "${claim.itemTitle}" was missed ($trimmedReason). $remainingText. Next handover: $nextLocation.',
          type: NotificationType.claim,
          referenceId: claim.id,
        );
        if (claim.finderUserId.isNotEmpty &&
            claim.finderUserId != claim.claimantId) {
          await createNotification(
            userId: claim.finderUserId,
            title: 'Handover Attempt Marked Missed',
            body:
                'Handover attempt ${currentMissed + 1} of ${ClaimModel.maxHandoverAttempts} for "${claim.itemTitle}" was missed ($trimmedReason). $remainingText.',
            type: NotificationType.claim,
            referenceId: claim.id,
          );
        }
      } catch (_) {}
    } else {
      await _claimsCollection.doc(claim.id).update({
        'missedHandoverCount': newMissed,
        'handoverHistory': updatedHistory,
        'status': ClaimStatus.expired.toMap(),
        'updatedAt': Timestamp.now(),
      });

      // Re-open the item so the owner can submit a new claim (match returns to Possible matches)
      try {
        await _itemsCollection.doc(claim.itemId).update({
          'status': ItemStatus.possibleMatch.toMap(),
          'updatedAt': Timestamp.now(),
        });
      } catch (_) {}

      try {
        await createNotification(
          userId: claim.claimantId,
          title: 'All 3 Handover Attempts Used Up',
          body:
              'All 3 handover attempts for "${claim.itemTitle}" were missed. This claim has ended — you can submit a new claim from Matches.',
          type: NotificationType.claim,
          referenceId: claim.id,
        );
        if (claim.finderUserId.isNotEmpty &&
            claim.finderUserId != claim.claimantId) {
          await createNotification(
            userId: claim.finderUserId,
            title: 'All 3 Handover Attempts Used Up',
            body:
                'All 3 handover attempts for "${claim.itemTitle}" were missed. Choose to keep holding the item or turn it over to the office.',
            type: NotificationType.claim,
            referenceId: claim.id,
          );
        }
      } catch (_) {}
    }

    return newMissed;
  }

  /// Finder chooses to keep holding the item after 3 missed handover attempts.
  Future<void> chooseKeepHoldingAfterExpiry(ClaimModel claim) async {
    await _claimsCollection.doc(claim.id).update({
      'postExpiryCustody': 'kept_by_finder',
      'updatedAt': Timestamp.now(),
    });
  }

  /// Stage 1: Finder requests to turn the item over to the office after 3 missed attempts.
  /// Admin must accept before the finder can bring the item and upload turnover evidence.
  Future<void> requestTurnoverToOffice(
    ClaimModel claim, {
    required String finderName,
  }) async {
    await _claimsCollection.doc(claim.id).update({
      'turnoverStatus': TurnoverStatus.requested.toMap(),
      'turnoverRequestedAt': Timestamp.now(),
      'updatedAt': Timestamp.now(),
    });

    try {
      final adminsSnap =
          await _usersCollection.where('role', isEqualTo: 'admin').get();
      for (final adminDoc in adminsSnap.docs) {
        await createNotification(
          userId: adminDoc.id,
          title: 'Turnover Request to Office',
          body:
              '$finderName requested to turn over "${claim.itemTitle}" to the office after 3 missed handover attempts.',
          type: NotificationType.claim,
          referenceId: claim.id,
        );
      }
    } catch (_) {}
  }

  /// Stage 2a: Admin accepts the turnover request so the finder can bring the item.
  Future<void> acceptTurnoverRequest(ClaimModel claim) async {
    await _claimsCollection.doc(claim.id).update({
      'turnoverStatus': TurnoverStatus.accepted.toMap(),
      'turnoverAcceptedAt': Timestamp.now(),
      'updatedAt': Timestamp.now(),
    });

    if (claim.finderUserId.isNotEmpty) {
      try {
        await createNotification(
          userId: claim.finderUserId,
          title: 'Turnover Request Accepted',
          body:
              'The office accepted your turnover request for "${claim.itemTitle}". Hand the item to the office — the office will attach the proof photo when they receive it.',
          type: NotificationType.claim,
          referenceId: claim.id,
        );
      } catch (_) {}
    }
  }

  /// Stage 2b: Admin declines the turnover request; turnover is cancelled and finder keeps holding.
  Future<void> declineTurnoverRequest(ClaimModel claim) async {
    await _claimsCollection.doc(claim.id).update({
      'turnoverStatus': TurnoverStatus.declined.toMap(),
      'postExpiryCustody': 'kept_by_finder',
      'updatedAt': Timestamp.now(),
    });

    if (claim.finderUserId.isNotEmpty) {
      try {
        await createNotification(
          userId: claim.finderUserId,
          title: 'Turnover Request Declined',
          body:
              'The office declined the turnover request for "${claim.itemTitle}". You remain the holder of the item.',
          type: NotificationType.claim,
          referenceId: claim.id,
        );
      } catch (_) {}
    }
  }

  /// Stages 3 & 4: Office admin attaches turnover proof photo and completes turnover.
  /// Custody passes to the office admin for all future claims on this item.
  Future<void> completeTurnoverToOffice(
    ClaimModel claim, {
    required String turnoverEvidencePhotoUrl,
    required String finderName,
  }) async {
    if (turnoverEvidencePhotoUrl.trim().isEmpty) {
      throw Exception('Turnover evidence photo is required to complete turnover.');
    }

    await _claimsCollection.doc(claim.id).update({
      'turnoverStatus': TurnoverStatus.completed.toMap(),
      'turnoverEvidencePhotoUrl': turnoverEvidencePhotoUrl,
      'turnoverCompletedAt': Timestamp.now(),
      'postExpiryCustody': 'turned_over_to_office',
      'updatedAt': Timestamp.now(),
    });

    await _itemsCollection.doc(claim.itemId).update({
      'isHoldingOffice': true,
      'updatedAt': Timestamp.now(),
    });

    if (claim.finderUserId.isNotEmpty) {
      try {
        await createNotification(
          userId: claim.finderUserId,
          title: 'Turnover Completed by Office',
          body:
              'The office received "${claim.itemTitle}", attached the proof photo, and completed the turnover.',
          type: NotificationType.claim,
          referenceId: claim.id,
        );
      } catch (_) {}
      try {
        await syncUserFinderGamification(claim.finderUserId);
      } catch (_) {}
    }
  }

  // ==================== ITEM-LEVEL OFFICE TURNOVER ====================

  /// Notifies admins when a finder requests office turnover from a Found Item Report.
  Future<void> notifyAdminsOfItemTurnoverRequest({
    required String itemId,
    required String itemTitle,
    required String finderName,
  }) async {
    try {
      final adminsSnap =
          await _usersCollection.where('role', isEqualTo: 'admin').get();
      for (final adminDoc in adminsSnap.docs) {
        await createNotification(
          userId: adminDoc.id,
          title: 'Turnover Request to Office',
          body:
              '$finderName requested to turn over found item "$itemTitle" to the office.',
          type: NotificationType.match,
          referenceId: itemId,
        );
      }
    } catch (_) {}
  }

  /// Stage 2a (item post): Admin accepts the turnover request so the finder can bring the item.
  Future<void> acceptItemTurnoverRequest(ItemModel item) async {
    await _itemsCollection.doc(item.id).update({
      'turnoverStatus': TurnoverStatus.accepted.toMap(),
      'turnoverAcceptedAt': Timestamp.now(),
      'updatedAt': Timestamp.now(),
    });

    if (item.userId.isNotEmpty) {
      try {
        await createNotification(
          userId: item.userId,
          title: 'Turnover Request Accepted',
          body:
              'The office accepted your turnover request for "${item.title}". Hand the item to the office — the office will attach the proof photo when they receive it.',
          type: NotificationType.match,
          referenceId: item.id,
        );
      } catch (_) {}
    }
  }

  /// Stage 2b (item post): Admin declines the turnover request; finder keeps holding the item.
  Future<void> declineItemTurnoverRequest(ItemModel item) async {
    await _itemsCollection.doc(item.id).update({
      'turnoverStatus': TurnoverStatus.declined.toMap(),
      'isHoldingOffice': false,
      'updatedAt': Timestamp.now(),
    });

    if (item.userId.isNotEmpty) {
      try {
        await createNotification(
          userId: item.userId,
          title: 'Turnover Request Declined',
          body:
              'The office declined the turnover request for "${item.title}". You remain the holder of the item.',
          type: NotificationType.match,
          referenceId: item.id,
        );
      } catch (_) {}
    }
  }

  /// Stages 3 & 4 (item post): Office admin attaches turnover proof photo and completes turnover.
  /// Automatically updates the post to show it is at the office and passes custody to admin.
  Future<void> completeItemTurnoverToOffice(
    ItemModel item, {
    required String turnoverEvidencePhotoUrl,
    required String finderName,
  }) async {
    if (turnoverEvidencePhotoUrl.trim().isEmpty) {
      throw Exception('Turnover evidence photo is required to complete turnover.');
    }

    await _itemsCollection.doc(item.id).update({
      'turnoverStatus': TurnoverStatus.completed.toMap(),
      'turnoverEvidencePhotoUrl': turnoverEvidencePhotoUrl,
      'turnoverCompletedAt': Timestamp.now(),
      'isHoldingOffice': true,
      'updatedAt': Timestamp.now(),
    });

    if (item.userId.isNotEmpty) {
      try {
        await createNotification(
          userId: item.userId,
          title: 'Turnover Completed by Office',
          body:
              'The office received "${item.title}", attached the proof photo, and completed the turnover.',
          type: NotificationType.match,
          referenceId: item.id,
        );
      } catch (_) {}
      try {
        await syncUserFinderGamification(item.userId);
      } catch (_) {}
    }
  }

  // ==================== NOTIFICATIONS ====================

  Stream<List<NotificationModel>> streamUserNotifications(String userId) {
    return _notificationsCollection
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs.map((doc) {
        return NotificationModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  Stream<int> streamUnreadNotificationCount(String userId) {
    return _notificationsCollection
        .where('userId', isEqualTo: userId)
        .where('isRead', isEqualTo: false)
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }

  Future<void> markNotificationAsRead(String notificationId) async {
    await _notificationsCollection.doc(notificationId).update({'isRead': true});
  }

  // ==================== ADMIN: USERS ====================

  Stream<List<UserModel>> streamAllUsers() {
    return _usersCollection
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return UserModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  Future<void> updateUserActiveStatus(String userId, bool isActive) async {
    await _usersCollection.doc(userId).update({
      'isActive': isActive,
    });
  }

  Future<void> updateUserRole(String userId, UserRole role) async {
    await _usersCollection.doc(userId).update({
      'role': role.toMap(),
    });
  }

  Future<UserModel?> getUserById(String userId) async {
    final doc = await _usersCollection.doc(userId).get();
    if (doc.exists && doc.data() != null) {
      return UserModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
    }
    return null;
  }

  Future<int> countUserItems(String userId) async {
    final snapshot = await _itemsCollection
        .where('userId', isEqualTo: userId)
        .count()
        .get();
    return snapshot.count ?? 0;
  }

  Future<int> countUserClaims(String userId) async {
    final snapshot = await _claimsCollection
        .where('claimantId', isEqualTo: userId)
        .count()
        .get();
    return snapshot.count ?? 0;
  }

  /// Stream items for a specific user (for admin user-detail activity view).
  /// Strips privateDetails for privacy.
  Stream<List<ItemModel>> streamUserItems(String userId) {
    return _itemsCollection
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        data.remove('privateDetails');
        data.remove('lockScreenDetails');
        return ItemModel.fromMap(data, doc.id);
      }).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  // ==================== CHATS & MESSAGES ====================

  /// Get an existing conversation or create a new one between two participants.
  /// Generates a deterministic canonical ID per pair of users so all messages
  /// between two people live in one conversation regardless of which item,
  /// match, or claim they started from.
  Future<ChatConversationModel> getOrCreateConversation({
    required String currentUserId,
    required String currentUserName,
    required String otherUserId,
    required String otherUserName,
    String? itemId,
    String? itemTitle,
    String? itemPhoto,
    String? claimId,
  }) async {
    final canonicalId = ChatConversationModel.canonicalChatId(currentUserId, otherUserId);
    final docRef = _chatsCollection.doc(canonicalId);

    // Merge any legacy per-item duplicate threads for this user pair into canonicalId.
    await mergeDuplicateConversationsForPair(
      userA: currentUserId,
      userB: otherUserId,
      userAName: currentUserName,
      userBName: otherUserName,
    );

    final doc = await docRef.get();

    if (doc.exists && doc.data() != null) {
      final existing = ChatConversationModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      if (itemId != null && itemId.isNotEmpty && existing.relatedItemId != itemId) {
        await docRef.update({
          'relatedItemId': itemId,
          if (itemTitle != null) 'relatedItemTitle': itemTitle,
          if (itemPhoto != null) 'relatedItemPhoto': itemPhoto,
          if (claimId != null) 'relatedClaimId': claimId,
        });
        return ChatConversationModel(
          id: existing.id,
          participantIds: existing.participantIds,
          participantNames: existing.participantNames,
          lastMessageText: existing.lastMessageText,
          lastMessageTime: existing.lastMessageTime,
          lastMessageSenderId: existing.lastMessageSenderId,
          relatedItemId: itemId,
          relatedItemTitle: itemTitle ?? existing.relatedItemTitle,
          relatedItemPhoto: itemPhoto ?? existing.relatedItemPhoto,
          relatedClaimId: claimId ?? existing.relatedClaimId,
          isReportedForAbuse: existing.isReportedForAbuse,
          reportedByUserId: existing.reportedByUserId,
          reportReason: existing.reportReason,
          reportedAt: existing.reportedAt,
          unreadCounts: existing.unreadCounts,
          createdAt: existing.createdAt,
        );
      }
      return existing;
    }

    final newConversation = ChatConversationModel(
      id: canonicalId,
      participantIds: [currentUserId, otherUserId],
      participantNames: {
        currentUserId: currentUserName,
        otherUserId: otherUserName,
      },
      lastMessageText: '',
      lastMessageTime: DateTime.now(),
      lastMessageSenderId: '',
      relatedItemId: itemId,
      relatedItemTitle: itemTitle,
      relatedItemPhoto: itemPhoto,
      relatedClaimId: claimId,
      isReportedForAbuse: false,
      unreadCounts: {
        currentUserId: 0,
        otherUserId: 0,
      },
      createdAt: DateTime.now(),
    );

    await docRef.set(newConversation.toMap());
    return newConversation;
  }

  /// Merges any duplicate/legacy per-item threads between [userA] and [userB]
  /// into the single canonical `chat_<u1>_<u2>` conversation, preserving all
  /// messages in time order with their item context and combining unread counts.
  Future<void> mergeDuplicateConversationsForPair({
    required String userA,
    required String userB,
    String? userAName,
    String? userBName,
  }) async {
    if (userA.isEmpty || userB.isEmpty) return;
    final canonicalId = ChatConversationModel.canonicalChatId(userA, userB);

    try {
      final snap = await _chatsCollection
          .where('participantIds', arrayContains: userA)
          .get();

      final matching = snap.docs
          .map((d) => ChatConversationModel.fromMap(d.data() as Map<String, dynamic>, d.id))
          .where((c) => c.participantIds.contains(userB))
          .toList();

      final duplicates = matching.where((c) => c.id != canonicalId).toList();
      if (duplicates.isEmpty) return;

      final canonicalRef = _chatsCollection.doc(canonicalId);
      final canonicalSnap = await canonicalRef.get();
      ChatConversationModel? canonical = canonicalSnap.exists && canonicalSnap.data() != null
          ? ChatConversationModel.fromMap(canonicalSnap.data() as Map<String, dynamic>, canonicalSnap.id)
          : null;

      final combinedUnread = <String, int>{
        userA: canonical?.unreadCounts[userA] ?? 0,
        userB: canonical?.unreadCounts[userB] ?? 0,
      };
      final combinedNames = <String, String>{
        if (userAName != null && userAName.isNotEmpty) userA: userAName,
        if (userBName != null && userBName.isNotEmpty) userB: userBName,
        ...?canonical?.participantNames,
      };

      String lastMessageText = canonical?.lastMessageText ?? '';
      DateTime lastMessageTime = canonical?.lastMessageTime ?? DateTime.fromMillisecondsSinceEpoch(0);
      String lastMessageSenderId = canonical?.lastMessageSenderId ?? '';
      String? relatedItemId = canonical?.relatedItemId;
      String? relatedItemTitle = canonical?.relatedItemTitle;
      String? relatedItemPhoto = canonical?.relatedItemPhoto;
      String? relatedClaimId = canonical?.relatedClaimId;
      bool isReported = canonical?.isReportedForAbuse ?? false;
      String? reportedBy = canonical?.reportedByUserId;
      String? reportReason = canonical?.reportReason;
      DateTime? reportedAt = canonical?.reportedAt;
      DateTime createdAt = canonical?.createdAt ?? DateTime.now();

      for (final dup in duplicates) {
        if (dup.createdAt.isBefore(createdAt)) createdAt = dup.createdAt;
        for (final entry in dup.unreadCounts.entries) {
          combinedUnread[entry.key] = (combinedUnread[entry.key] ?? 0) + entry.value;
        }
        for (final entry in dup.participantNames.entries) {
          if (entry.value.trim().isNotEmpty && !combinedNames.containsKey(entry.key)) {
            combinedNames[entry.key] = entry.value;
          }
        }
        if (dup.isReportedForAbuse) {
          isReported = true;
          reportedBy ??= dup.reportedByUserId;
          reportReason ??= dup.reportReason;
          reportedAt ??= dup.reportedAt;
        }
        if (dup.lastMessageText.trim().isNotEmpty &&
            (lastMessageText.trim().isEmpty || dup.lastMessageTime.isAfter(lastMessageTime))) {
          lastMessageText = dup.lastMessageText;
          lastMessageTime = dup.lastMessageTime;
          lastMessageSenderId = dup.lastMessageSenderId;
          relatedItemId = dup.relatedItemId ?? relatedItemId;
          relatedItemTitle = dup.relatedItemTitle ?? relatedItemTitle;
          relatedItemPhoto = dup.relatedItemPhoto ?? relatedItemPhoto;
          relatedClaimId = dup.relatedClaimId ?? relatedClaimId;
        }

        // Copy messages from duplicate thread to canonical thread
        final dupMsgsRef = _chatsCollection.doc(dup.id).collection('messages');
        final dupMsgs = await dupMsgsRef.get();
        for (final msgDoc in dupMsgs.docs) {
          final msg = MessageModel.fromMap(msgDoc.data(), msgDoc.id);
          final migrated = MessageModel(
            id: msg.id,
            chatId: canonicalId,
            senderId: msg.senderId,
            senderName: msg.senderName,
            text: msg.text,
            attachmentUrl: msg.attachmentUrl,
            relatedItemId: msg.relatedItemId ?? dup.relatedItemId,
            relatedItemTitle: msg.relatedItemTitle ?? dup.relatedItemTitle,
            isRead: msg.isRead,
            createdAt: msg.createdAt,
          );
          await canonicalRef.collection('messages').doc(msgDoc.id).set(migrated.toMap());
          await msgDoc.reference.delete();
        }
        await _chatsCollection.doc(dup.id).delete();
      }

      if (lastMessageTime.millisecondsSinceEpoch == 0) {
        lastMessageTime = createdAt;
      }

      final mergedModel = ChatConversationModel(
        id: canonicalId,
        participantIds: [userA, userB],
        participantNames: combinedNames,
        lastMessageText: lastMessageText,
        lastMessageTime: lastMessageTime,
        lastMessageSenderId: lastMessageSenderId,
        relatedItemId: relatedItemId,
        relatedItemTitle: relatedItemTitle,
        relatedItemPhoto: relatedItemPhoto,
        relatedClaimId: relatedClaimId,
        isReportedForAbuse: isReported,
        reportedByUserId: reportedBy,
        reportReason: reportReason,
        reportedAt: reportedAt,
        unreadCounts: combinedUnread,
        createdAt: createdAt,
      );

      await canonicalRef.set(mergedModel.toMap(), SetOptions(merge: true));
    } catch (_) {
      // Best-effort background merge
    }
  }

  /// Stream a single conversation by ID
  Stream<ChatConversationModel?> streamConversationById(String chatId) {
    return _chatsCollection.doc(chatId).snapshots().map((doc) {
      if (doc.exists && doc.data() != null) {
        return ChatConversationModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }
      return null;
    });
  }

  /// Stream conversations for a specific user (one conversation per person),
  /// sorted by last message time. Also triggers a background merge if legacy
  /// per-item duplicates exist.
  Stream<List<ChatConversationModel>> streamUserConversations(String userId) {
    return _chatsCollection
        .where('participantIds', arrayContains: userId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => ChatConversationModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
          .toList();

      // Trigger background merge for any user pair with >1 thread or non-canonical ID.
      final countsByOther = <String, int>{};
      for (final c in list) {
        final otherId = c.getOtherParticipantId(userId);
        if (otherId.isNotEmpty) {
          countsByOther[otherId] = (countsByOther[otherId] ?? 0) + 1;
        }
      }
      for (final entry in countsByOther.entries) {
        if (entry.value > 1) {
          mergeDuplicateConversationsForPair(userA: userId, userB: entry.key);
        }
      }

      return ChatConversationModel.deduplicateByPerson(list, userId);
    });
  }

  /// Stream conversations reported for abuse (Admin moderation queue)
  Stream<List<ChatConversationModel>> streamAdminReportedConversations() {
    return _chatsCollection
        .where('isReportedForAbuse', isEqualTo: true)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => ChatConversationModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
          .toList();
      list.sort((a, b) => b.lastMessageTime.compareTo(a.lastMessageTime));
      return list;
    });
  }

  /// Stream messages inside a specific conversation
  Stream<List<MessageModel>> streamMessages(String chatId) {
    return _chatsCollection
        .doc(chatId)
        .collection('messages')
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => MessageModel.fromMap(doc.data(), doc.id))
          .toList();
    });
  }

  /// Send a chat message and update the parent conversation summary
  Future<void> sendMessage({
    required String chatId,
    required String senderId,
    required String senderName,
    required String text,
    String? attachmentUrl,
    String? relatedItemId,
    String? relatedItemTitle,
    required String recipientId,
  }) async {
    final now = DateTime.now();
    final message = MessageModel(
      id: '',
      chatId: chatId,
      senderId: senderId,
      senderName: senderName,
      text: text,
      attachmentUrl: attachmentUrl,
      relatedItemId: relatedItemId,
      relatedItemTitle: relatedItemTitle,
      isRead: false,
      createdAt: now,
    );

    final chatDocRef = _chatsCollection.doc(chatId);

    // Add message to subcollection
    await chatDocRef.collection('messages').add(message.toMap());

    // Update parent conversation summary
    final previewText = text.trim().isNotEmpty
        ? text.trim()
        : (attachmentUrl != null ? '📷 [Photo]' : '');

    await chatDocRef.update({
      'lastMessageText': previewText,
      'lastMessageTime': Timestamp.fromDate(now),
      'lastMessageSenderId': senderId,
      'unreadCounts.$recipientId': FieldValue.increment(1),
    });

    // Send in-app notification to the recipient
    try {
      await createNotification(
        userId: recipientId,
        title: 'New message from $senderName',
        body: previewText,
        type: NotificationType.message,
        referenceId: chatId,
      );
    } catch (_) {}
  }

  /// Mark messages as read for a given user in a conversation
  Future<void> markMessagesAsRead(String chatId, String currentUserId) async {
    try {
      final chatDocRef = _chatsCollection.doc(chatId);

      // Reset unread count for current user
      await chatDocRef.update({
        'unreadCounts.$currentUserId': 0,
      });

      // Update unread messages sent by others
      final unreadMessages = await chatDocRef
          .collection('messages')
          .where('senderId', isNotEqualTo: currentUserId)
          .where('isRead', isEqualTo: false)
          .get();

      if (unreadMessages.docs.isNotEmpty) {
        final docs = unreadMessages.docs;
        const chunkSize = 450;
        for (var i = 0; i < docs.length; i += chunkSize) {
          final end = (i + chunkSize < docs.length) ? i + chunkSize : docs.length;
          final chunk = docs.sublist(i, end);
          final batch = _firestore.batch();
          for (final doc in chunk) {
            batch.update(doc.reference, {'isRead': true});
          }
          await batch.commit();
        }
      }
    } catch (_) {
      // Best-effort read receipt update
    }
  }

  /// Report a chat conversation for abuse (allows Admin review)
  Future<void> reportChatForAbuse({
    required String chatId,
    required String reportedByUserId,
    required String reason,
  }) async {
    await _chatsCollection.doc(chatId).update({
      'isReportedForAbuse': true,
      'reportedByUserId': reportedByUserId,
      'reportReason': reason,
      'reportedAt': Timestamp.now(),
    });
  }

  /// Stream total unread message count for a user across all active conversations
  Stream<int> streamUnreadTotalCount(String userId) {
    return _chatsCollection
        .where('participantIds', arrayContains: userId)
        .snapshots()
        .map((snapshot) {
      int total = 0;
      for (final doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>?;
        if (data != null && data['unreadCounts'] is Map) {
          final unreadMap = data['unreadCounts'] as Map;
          final userUnread = unreadMap[userId];
          if (userUnread is num) {
            total += userUnread.toInt();
          }
        }
      }
      return total;
    });
  }

  // ==================== AUDIT LOG ====================

  /// Record an administrative action for accountability
  Future<void> recordAuditLog({
    required String adminId,
    required String adminName,
    required AuditAction action,
    required String targetId,
    required String targetName,
    String? details,
  }) async {
    try {
      final log = AuditLogModel(
        id: '',
        adminId: adminId,
        adminName: adminName,
        action: action,
        targetId: targetId,
        targetName: targetName,
        details: details,
        createdAt: DateTime.now(),
      );
      await _auditLogsCollection.add(log.toMap());
    } catch (e) {
      // Best effort audit logging, ensure it doesn't crash critical caller flows
    }
  }

  /// Stream audit logs with optional filters and limit
  Stream<List<AuditLogModel>> streamAuditLogs({
    String? adminId,
    String? targetId,
    int? limit,
  }) {
    Query query = _auditLogsCollection;
    if (adminId != null && adminId.isNotEmpty) {
      query = query.where('adminId', isEqualTo: adminId);
    }
    if (targetId != null && targetId.isNotEmpty) {
      query = query.where('targetId', isEqualTo: targetId);
    }

    return query.snapshots().map((snapshot) {
      var logs = snapshot.docs.map((doc) {
        return AuditLogModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();

      logs.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      if (limit != null && limit > 0 && logs.length > limit) {
        logs = logs.take(limit).toList();
      }

      return logs;
    });
  }

  // ==================== NOTIFICATIONS HELPER ====================

  Future<void> createNotification({
    required String userId,
    required String title,
    required String body,
    NotificationType type = NotificationType.system,
    String? referenceId,
  }) async {
    try {
      if (type == NotificationType.match && referenceId != null && referenceId.isNotEmpty) {
        // Prevent sending duplicate notifications for the same match to the same user
        final existing = await _notificationsCollection
            .where('userId', isEqualTo: userId)
            .where('type', isEqualTo: type.toMap())
            .where('referenceId', isEqualTo: referenceId)
            .limit(1)
            .get();
        if (existing.docs.isNotEmpty) {
          return;
        }
      }

      final notif = NotificationModel(
        id: '',
        userId: userId,
        title: title,
        body: body,
        type: type,
        referenceId: referenceId,
        isRead: false,
        createdAt: DateTime.now(),
      );
      await _notificationsCollection.add(notif.toMap());
      try {
        final userDoc = await _usersCollection.doc(userId).get();
        final data = userDoc.data() as Map<String, dynamic>?;
        final tokens = (data?['fcmTokens'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList();
        if (tokens.isNotEmpty) {
          await _pushQueueCollection.add({
            'userId': userId,
            'tokens': tokens,
            'title': title,
            'body': body,
            'type': type.name,
            'referenceId': referenceId,
            'createdAt': Timestamp.now(),
            'status': 'pending',
          });
        }
      } catch (_) {}
    } catch (_) {}
  }

  Future<void> markAllNotificationsAsRead(String userId) async {
    final snapshot = await _notificationsCollection
        .where('userId', isEqualTo: userId)
        .where('isRead', isEqualTo: false)
        .get();
    if (snapshot.docs.isEmpty) return;
    final docs = snapshot.docs;
    const chunkSize = 450;
    for (var i = 0; i < docs.length; i += chunkSize) {
      final end = (i + chunkSize < docs.length) ? i + chunkSize : docs.length;
      final chunk = docs.sublist(i, end);
      final batch = _firestore.batch();
      for (final doc in chunk) {
        batch.update(doc.reference, {'isRead': true});
      }
      await batch.commit();
    }
  }

  // ==================== GAMIFICATION ====================

  /// Recompute and persist a finder's reunionsHelped count and earnedBadges
  /// in users/{userId}, preserving existing earnedAt timestamps and actions.
  Future<void> syncUserFinderGamification(String userId) async {
    if (userId.isEmpty) return;
    final itemsSnap = await _itemsCollection.where('userId', isEqualTo: userId).get();
    final claimsSnap = await _claimsCollection.where('finderUserId', isEqualTo: userId).get();
    final userDoc = await _usersCollection.doc(userId).get();

    final ownItems = itemsSnap.docs
        .map((d) => ItemModel.fromMap(d.data() as Map<String, dynamic>, d.id))
        .toList();
    final reviewClaims = claimsSnap.docs
        .map((d) => ClaimModel.fromMap(d.data() as Map<String, dynamic>, d.id))
        .toList();

    final existingUser = userDoc.exists && userDoc.data() != null
        ? UserModel.fromMap(userDoc.data() as Map<String, dynamic>, userDoc.id)
        : null;
    final existingBadges = existingUser?.earnedBadges ?? const <String, EarnedBadgeRecord>{};

    final returnedByItem = <String, ({DateTime date, String title})>{};
    for (final c in reviewClaims) {
      if (c.returnedAt != null) {
        final existing = returnedByItem[c.itemId];
        if (existing == null || c.returnedAt!.isBefore(existing.date)) {
          returnedByItem[c.itemId] = (
            date: c.returnedAt!,
            title: c.itemTitle.isNotEmpty ? c.itemTitle : 'an item',
          );
        }
      }
    }
    for (final i in ownItems) {
      if (i.isFound && i.status == ItemStatus.returned) {
        returnedByItem.putIfAbsent(
          i.id,
          () => (
            date: i.updatedAt ?? i.createdAt,
            title: i.title.isNotEmpty ? i.title : 'an item',
          ),
        );
      }
    }
    final sortedReturns = returnedByItem.values.toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final reunionsHelped = sortedReturns.length;

    final foundItems = ownItems.where((i) => i.isFound).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final completedTurnovers = <({DateTime date, String title})>[
      for (final i in ownItems)
        if (i.isFound && i.turnoverStatus == TurnoverStatus.completed)
          (
            date: i.turnoverCompletedAt ?? i.updatedAt ?? i.createdAt,
            title: i.title.isNotEmpty ? i.title : 'an item',
          ),
      for (final c in reviewClaims)
        if (c.turnoverStatus == TurnoverStatus.completed)
          (
            date: c.turnoverCompletedAt ?? c.updatedAt ?? c.createdAt,
            title: c.itemTitle.isNotEmpty ? c.itemTitle : 'an item',
          ),
    ]..sort((a, b) => a.date.compareTo(b.date));

    final updatedBadges = Map<String, EarnedBadgeRecord>.from(existingBadges);

    if (reunionsHelped >= 1 && !updatedBadges.containsKey('first_return')) {
      final first = sortedReturns.first;
      updatedBadges['first_return'] = EarnedBadgeRecord(
        id: 'first_return',
        earnedAt: first.date,
        earnedAction: 'you returned ${first.title} to its owner',
      );
    }
    if (reunionsHelped >= 5 && !updatedBadges.containsKey('five_reunited')) {
      final fifth = sortedReturns[4];
      updatedBadges['five_reunited'] = EarnedBadgeRecord(
        id: 'five_reunited',
        earnedAt: fifth.date,
        earnedAction: 'you returned ${fifth.title} (5th reunion)',
      );
    }
    if (foundItems.length >= 3 && !updatedBadges.containsKey('community_helper')) {
      final third = foundItems[2];
      updatedBadges['community_helper'] = EarnedBadgeRecord(
        id: 'community_helper',
        earnedAt: third.createdAt,
        earnedAction: 'you reported ${third.title} (3rd found report)',
      );
    }
    if (completedTurnovers.isNotEmpty && !updatedBadges.containsKey('office_partner')) {
      final firstTurn = completedTurnovers.first;
      updatedBadges['office_partner'] = EarnedBadgeRecord(
        id: 'office_partner',
        earnedAt: firstTurn.date,
        earnedAction:
            'you completed a turnover of ${firstTurn.title} to the Lost & Found Office',
      );
    }

    final persistedCount = existingUser?.reunionsHelped ?? 0;
    final finalReunionsHelped = reunionsHelped > persistedCount ? reunionsHelped : persistedCount;

    await _usersCollection.doc(userId).set({
      'reunionsHelped': finalReunionsHelped,
      'earnedBadges': updatedBadges.map((k, v) => MapEntry(k, v.toMap())),
      'updatedAt': Timestamp.now(),
    }, SetOptions(merge: true));
  }
}
