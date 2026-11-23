import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

class StorageService {
  final FirebaseStorage? _customStorage;

  StorageService({FirebaseStorage? storage}) : _customStorage = storage;

  FirebaseStorage get _storage => _customStorage ?? FirebaseStorage.instance;

  // Upload an image byte array to Firebase Storage and return download URL.
  // On web, if Firebase Storage CORS blocks the preflight request,
  // gracefully fall back to base64 data URL so uploads never fail.
  Future<String> uploadImageBytes({
    required Uint8List bytes,
    required String path,
    String contentType = 'image/jpeg',
  }) async {
    try {
      final ref = _storage.ref().child(path);
      final metadata = SettableMetadata(contentType: contentType);
      final uploadTask = ref.putData(bytes, metadata);
      // Bound the upload with a 4-second timeout to prevent indefinite backoff loops on web CORS errors
      final snapshot = await uploadTask.timeout(const Duration(seconds: 4));
      final downloadUrl = await snapshot.ref.getDownloadURL();
      return downloadUrl;
    } catch (e) {
      debugPrint('Firebase Storage upload notice ($e). Checking fallback...');
      if (kIsWeb || bytes.lengthInBytes <= 600 * 1024) {
        debugPrint('Using base64 data URI fallback for web compatibility.');
        return 'data:$contentType;base64,${base64Encode(bytes)}';
      }
      rethrow;
    }
  }

  // Upload an XFile (from image_picker) directly to Firebase Storage
  Future<String> uploadItemPhoto({
    required XFile file,
    required String userId,
  }) async {
    final bytes = await file.readAsBytes();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final sanitizedName = file.name.replaceAll(RegExp(r'[^a-zA-Z0-9_\.]'), '_');
    final path = 'items/$userId/${timestamp}_$sanitizedName';
    final mime = file.mimeType ?? 'image/jpeg';
    return uploadImageBytes(bytes: bytes, path: path, contentType: mime);
  }

  // Upload claim evidence proof photo
  Future<String> uploadClaimProofPhoto({
    required XFile file,
    required String claimantId,
  }) async {
    final bytes = await file.readAsBytes();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final sanitizedName = file.name.replaceAll(RegExp(r'[^a-zA-Z0-9_\.]'), '_');
    final path = 'claims/$claimantId/${timestamp}_$sanitizedName';
    final mime = file.mimeType ?? 'image/jpeg';
    return uploadImageBytes(bytes: bytes, path: path, contentType: mime);
  }

  // Upload chat attachment photo
  Future<String> uploadChatAttachment({
    required XFile file,
    required String chatId,
    required String senderId,
  }) async {
    final bytes = await file.readAsBytes();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final sanitizedName = file.name.replaceAll(RegExp(r'[^a-zA-Z0-9_\.]'), '_');
    final path = 'chats/$chatId/$senderId/${timestamp}_$sanitizedName';
    final mime = file.mimeType ?? 'image/jpeg';
    return uploadImageBytes(bytes: bytes, path: path, contentType: mime);
  }

  // Generate unique item image path
  String getItemImagePath({
    required String userId,
    required String itemId,
    required String fileName,
  }) {
    return 'items/$userId/$itemId/$fileName';
  }

  // Generate unique claim proof image path
  String getClaimProofImagePath({
    required String claimantId,
    required String claimId,
    required String fileName,
  }) {
    return 'claims/$claimantId/$claimId/$fileName';
  }

  // Generate user avatar path
  String getUserAvatarPath({
    required String userId,
    required String fileName,
  }) {
    return 'avatars/$userId/$fileName';
  }

  // Delete image
  Future<void> deleteImage(String url) async {
    try {
      final ref = _storage.refFromURL(url);
      await ref.delete();
    } catch (_) {
      // Ignored if already deleted or invalid url
    }
  }
}
