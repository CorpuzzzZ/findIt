import '../models/claim_model.dart';
import '../models/item_model.dart';
import 'firestore_service.dart';

/// Business logic for finder-to-office turnover requests, acceptance/decline, and proof completion.
class TurnoverService {
  final FirestoreService _firestoreService;

  TurnoverService({FirestoreService? firestoreService})
      : _firestoreService = firestoreService ?? FirestoreService();

  Future<void> requestTurnoverToOffice(
    ClaimModel claim, {
    required String finderName,
  }) =>
      _firestoreService.requestTurnoverToOffice(
        claim,
        finderName: finderName,
      );

  Future<void> acceptTurnoverToOffice(ClaimModel claim) =>
      _firestoreService.acceptTurnoverRequest(claim);

  Future<void> declineTurnoverToOffice(ClaimModel claim) =>
      _firestoreService.declineTurnoverRequest(claim);

  Future<void> completeTurnoverToOffice(
    ClaimModel claim, {
    required String turnoverEvidencePhotoUrl,
    required String finderName,
  }) =>
      _firestoreService.completeTurnoverToOffice(
        claim,
        turnoverEvidencePhotoUrl: turnoverEvidencePhotoUrl,
        finderName: finderName,
      );

  Future<void> notifyAdminsOfItemTurnoverRequest({
    required String itemId,
    required String itemTitle,
    required String finderName,
  }) =>
      _firestoreService.notifyAdminsOfItemTurnoverRequest(
        itemId: itemId,
        itemTitle: itemTitle,
        finderName: finderName,
      );

  Future<void> acceptItemTurnoverToOffice(ItemModel item) =>
      _firestoreService.acceptItemTurnoverRequest(item);

  Future<void> declineItemTurnoverToOffice(ItemModel item) =>
      _firestoreService.declineItemTurnoverRequest(item);

  Future<void> completeItemTurnoverToOffice(
    ItemModel item, {
    required String turnoverEvidencePhotoUrl,
    required String finderName,
  }) =>
      _firestoreService.completeItemTurnoverToOffice(
        item,
        turnoverEvidencePhotoUrl: turnoverEvidencePhotoUrl,
        finderName: finderName,
      );
}
