import '../models/claim_model.dart';
import '../repositories/claim_repository.dart';
import 'firestore_service.dart';

/// Business logic for ownership claims, verification/rejection, handover attempts, and returns.
class ClaimService {
  final ClaimRepository _claimRepository;
  final FirestoreService _firestoreService;

  ClaimService({
    ClaimRepository? claimRepository,
    FirestoreService? firestoreService,
  })  : _claimRepository = claimRepository ?? ClaimRepository(),
        _firestoreService = firestoreService ?? FirestoreService();

  Stream<List<ClaimModel>> streamClaims({
    String? claimantId,
    String? finderUserId,
    String? itemId,
  }) =>
      _claimRepository.streamClaims(
        claimantId: claimantId,
        finderUserId: finderUserId,
        itemId: itemId,
      );

  Stream<ClaimModel?> streamClaimById(String claimId) =>
      _claimRepository.streamClaimById(claimId);

  Future<ClaimModel?> getClaimById(String claimId) =>
      _claimRepository.getClaimById(claimId);

  Future<String> submitClaim(ClaimModel claim) =>
      _claimRepository.submitClaim(claim);

  Future<void> updateClaimStatus(
    String claimId,
    ClaimStatus status, {
    String? rejectionReason,
    String? verifiedById,
    String? handoverLocation,
    DateTime? handoverDateTime,
    String? itemId,
  }) =>
      _firestoreService.updateClaimStatus(
        claimId,
        status,
        rejectionReason: rejectionReason,
        verifiedById: verifiedById,
        handoverLocation: handoverLocation,
        handoverDateTime: handoverDateTime,
        itemId: itemId,
      );

  Future<void> markItemReturnedFromClaim(
    ClaimModel claim, {
    required String returnEvidencePhotoUrl,
  }) =>
      _firestoreService.markItemReturnedFromClaim(
        claim,
        returnEvidencePhotoUrl: returnEvidencePhotoUrl,
      );

  Future<int> recordMissedHandover(
    ClaimModel claim, {
    required String reason,
    required String nextLocation,
    DateTime? nextDateTime,
  }) =>
      _firestoreService.markHandoverMissed(
        claim,
        reason: reason,
        nextLocation: nextLocation,
        nextDateTime: nextDateTime,
      );
}
