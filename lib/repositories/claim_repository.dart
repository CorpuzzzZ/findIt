import '../models/claim_model.dart';
import '../services/firestore_service.dart';

/// Data-access repository for ownership claims, private evidence, and handover/turnover records.
class ClaimRepository {
  final FirestoreService _firestoreService;

  ClaimRepository({FirestoreService? firestoreService})
      : _firestoreService = firestoreService ?? FirestoreService();

  Stream<List<ClaimModel>> streamClaims({
    String? claimantId,
    String? finderUserId,
    String? itemId,
  }) =>
      _firestoreService.streamClaims(
        claimantId: claimantId,
        finderUserId: finderUserId,
        itemId: itemId,
      );

  Stream<ClaimModel?> streamClaimById(String claimId) =>
      _firestoreService.streamClaimById(claimId);

  Future<ClaimModel?> getClaimById(String claimId) =>
      _firestoreService.getClaimById(claimId);

  Future<String> submitClaim(ClaimModel claim) =>
      _firestoreService.submitClaim(claim);
}
