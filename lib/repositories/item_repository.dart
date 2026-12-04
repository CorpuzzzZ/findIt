import '../models/item_model.dart';
import '../services/firestore_service.dart';

/// Data-access repository for items, confidential item details, and serial numbers.
class ItemRepository {
  final FirestoreService _firestoreService;

  ItemRepository({FirestoreService? firestoreService})
      : _firestoreService = firestoreService ?? FirestoreService();

  Future<String> createItem(ItemModel item) => _firestoreService.createItem(item);

  Future<void> updateItem(ItemModel item) => _firestoreService.updateItem(item);

  Future<void> updateItemStatus(
    String itemId,
    ItemStatus targetStatus, {
    bool enforceFlow = true,
  }) =>
      _firestoreService.updateItemStatus(
        itemId,
        targetStatus,
        enforceFlow: enforceFlow,
      );

  Future<ItemModel?> getItemById(String itemId) =>
      _firestoreService.getItemById(itemId);

  Stream<ItemModel?> streamItemById(String itemId) =>
      _firestoreService.streamItemById(itemId);

  Stream<List<ItemModel>> streamItems({ItemType? type, String? category}) =>
      _firestoreService.streamItems(type: type, category: category);

  Stream<List<ItemModel>> streamUserOwnItems(String userId) =>
      _firestoreService.streamUserOwnItems(userId);

  Stream<List<ItemModel>> streamAdminReports() =>
      _firestoreService.streamAdminReports();

  Stream<List<ItemModel>> streamFlaggedItems() =>
      _firestoreService.streamFlaggedItems();

  Future<void> deleteItem(String itemId) => _firestoreService.deleteItem(itemId);

  Future<void> flagItem(String itemId, {required String reason}) =>
      _firestoreService.flagItem(itemId, reason: reason);

  Future<void> unflagItem(
    String itemId, {
    ItemStatus restoreStatus = ItemStatus.reported,
  }) =>
      _firestoreService.unflagItem(itemId, restoreStatus: restoreStatus);
}
