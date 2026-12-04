import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import '../providers/auth_provider.dart';

/// Maps any backend or network error into a user-friendly message.
/// Never exposes raw Firebase codes, stack traces, or exception strings.
String friendlyErrorMessage(Object? error, {String? fallback}) {
  if (error is TimeoutException) {
    return 'The request timed out. Please check your connection and try again.';
  }
  if (error is FirebaseException) {
    if (error.plugin == 'firebase_auth') {
      return AuthProvider.mapFirebaseError(error.code);
    }
    switch (error.code) {
      case 'permission-denied':
        return 'You do not have permission to access or update this record.';
      case 'unavailable':
      case 'network-request-failed':
        return 'Unable to reach the server. Please check your internet connection and try again.';
      case 'not-found':
        return 'The requested record could not be found.';
      case 'deadline-exceeded':
        return 'The request took too long. Please try again.';
      case 'unauthenticated':
        return 'Your session has expired. Please sign in again.';
      default:
        return fallback ??
            'Something went wrong while communicating with the server. Please try again.';
    }
  }
  final msg = error?.toString().toLowerCase() ?? '';
  if (msg.contains('socketexception') ||
      msg.contains('network') ||
      msg.contains('failed host lookup') ||
      msg.contains('unavailable')) {
    return 'No internet connection. Please check your network and try again.';
  }
  if (msg.contains('permission-denied')) {
    return 'You do not have permission to access or update this record.';
  }
  return fallback ?? 'Something went wrong. Please try again.';
}

/// Validates an optional contact field (phone number or email address).
String? validateOptionalContact(String? value) {
  final trimmed = value?.trim() ?? '';
  if (trimmed.isEmpty) return null;
  if (trimmed.contains('@')) {
    final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (!emailRegex.hasMatch(trimmed)) {
      return 'Please enter a valid email address';
    }
    return null;
  }
  final digitsOnly = trimmed.replaceAll(RegExp(r'\D'), '');
  if (digitsOnly.length < 7) {
    return 'Enter a valid phone number (at least 7 digits) or email';
  }
  return null;
}
