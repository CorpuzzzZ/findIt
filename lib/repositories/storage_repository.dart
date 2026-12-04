import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import '../services/storage_service.dart';

/// Data-access repository for Firebase Storage media uploads.
class StorageRepository {
  final StorageService _storageService;

  StorageRepository({StorageService? storageService})
      : _storageService = storageService ?? StorageService();

  Future<String> uploadItemPhoto({
    required XFile file,
    required String userId,
  }) =>
      _storageService.uploadItemPhoto(file: file, userId: userId);

  Future<String> uploadClaimProofPhoto({
    required XFile file,
    required String claimantId,
    String? finderUserId,
    bool isHoldingOffice = false,
  }) =>
      _storageService.uploadClaimProofPhoto(
        file: file,
        claimantId: claimantId,
        finderUserId: finderUserId,
        isHoldingOffice: isHoldingOffice,
      );

  Future<String> uploadReturnEvidencePhoto({
    required XFile file,
    required String claimId,
  }) =>
      _storageService.uploadReturnEvidencePhoto(file: file, claimId: claimId);

  Future<String> uploadTurnoverEvidencePhoto({
    required XFile file,
    required String claimId,
  }) =>
      _storageService.uploadTurnoverEvidencePhoto(file: file, claimId: claimId);

  Future<String> uploadChatAttachment({
    required XFile file,
    required String chatId,
    required String senderId,
  }) =>
      _storageService.uploadChatAttachment(
        file: file,
        chatId: chatId,
        senderId: senderId,
      );

  Future<String> uploadImageBytes({
    required Uint8List bytes,
    required String path,
    String contentType = 'image/jpeg',
    Map<String, String>? customMetadata,
  }) =>
      _storageService.uploadImageBytes(
        bytes: bytes,
        path: path,
        contentType: contentType,
        customMetadata: customMetadata,
      );
}
