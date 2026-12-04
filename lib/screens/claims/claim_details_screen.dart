import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../models/claim_model.dart';
import '../../models/item_model.dart';
import '../../models/audit_log_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/firestore_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../chat/chat_screen.dart';
import '../items/item_details_screen.dart';
import '../../widgets/admin/admin_celebration_overlay.dart';
import '../../widgets/admin/admin_design_tokens.dart';
import '../../widgets/app_image.dart';
import '../../widgets/async_state_view.dart';
import '../../widgets/claim_status_banner.dart';
import '../../widgets/serial_badge.dart';
import '../../widgets/turnover_progress_card.dart';

class ClaimDetailsScreen extends StatefulWidget {
  final String claimId;
  final ClaimModel? initialClaim;

  const ClaimDetailsScreen({
    super.key,
    required this.claimId,
    this.initialClaim,
  });

  @override
  State<ClaimDetailsScreen> createState() => _ClaimDetailsScreenState();
}

class _ClaimDetailsScreenState extends State<ClaimDetailsScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final StorageService _storageService = StorageService();
  final ImagePicker _picker = ImagePicker();
  bool _isProcessing = false;
  XFile? _returnEvidenceFile;
  Uint8List? _returnEvidenceBytes;
  XFile? _turnoverEvidenceFile;
  Uint8List? _turnoverEvidenceBytes;

  Future<void> _handleOpenChat(ClaimModel claim) async {
    final currentUser = context.read<AuthProvider>().currentUser;
    if (currentUser == null) return;

    final isClaimant = currentUser.id == claim.claimantId;
    final otherUserId = isClaimant ? claim.finderUserId : claim.claimantId;
    final otherUserName = isClaimant ? 'Finder' : claim.claimantName;

    if (otherUserId.isEmpty || otherUserId == currentUser.id) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final otherUser = await _firestoreService.getUserById(otherUserId);
      final displayName = otherUser?.fullName ?? otherUserName;

      final conversation = await _firestoreService.getOrCreateConversation(
        currentUserId: currentUser.id,
        currentUserName: currentUser.fullName,
        otherUserId: otherUserId,
        otherUserName: displayName,
        itemId: claim.itemId,
        itemTitle: claim.itemTitle,
        itemPhoto: claim.itemPhoto,
        claimId: claim.id,
      );

      if (!mounted) return;
      Navigator.of(context).pop();

      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            chatId: conversation.id,
            initialConversation: conversation,
            contextItemId: claim.itemId,
            contextItemTitle: claim.itemTitle,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Failed to open chat. Please try again.'))),
      );
    }
  }

  Color _getStatusColor(ClaimStatus status) {
    switch (status) {
      case ClaimStatus.pending:
        return AppColors.warning;
      case ClaimStatus.verified:
        return AppColors.success;
      case ClaimStatus.rejected:
        return AppColors.danger;
      case ClaimStatus.expired:
        return AppColors.inactiveGrey;
    }
  }

  Future<void> _handleVerifyClaim(ClaimModel claim) async {
    final locationController = TextEditingController(
      text: claim.isHoldingOffice ? 'Lost & Found Office Desk (Room 204)' : 'Student Center Main Lobby',
    );
    try {
      DateTime? selectedDateTime = DateTime.now().add(const Duration(hours: 4));

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (context, setDialogState) {
            final dateFormat = DateFormat('MMM dd, yyyy • h:mm a');

            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
              title: const Text('Approve & Verify Ownership', style: TextStyle(fontWeight: FontWeight.w700)),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Confirm that the evidence provided matches the item. Specify the physical handover arrangement:',
                      style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const Text('Handover Location *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    TextField(
                      controller: locationController,
                      decoration: const InputDecoration(hintText: 'e.g. Office Desk Room 204', isDense: true),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const Text('Scheduled Handover Time (Optional)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    InkWell(
                      onTap: () async {
                        final date = await showDatePicker(
                          context: context,
                          initialDate: selectedDateTime ?? DateTime.now(),
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(const Duration(days: 30)),
                        );
                        if (date != null && ctx.mounted) {
                          final time = await showTimePicker(
                            context: context,
                            initialTime: TimeOfDay.fromDateTime(selectedDateTime ?? DateTime.now()),
                          );
                          if (time != null) {
                            setDialogState(() {
                              selectedDateTime = DateTime(date.year, date.month, date.day, time.hour, time.minute);
                            });
                          }
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceVariant,
                          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.calendar_today_outlined, size: 16, color: AppColors.primary),
                            const SizedBox(width: 8),
                            Text(
                              selectedDateTime != null ? dateFormat.format(selectedDateTime!) : 'Pick time',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                    minimumSize: const Size(0, 40),
                  ),
                  onPressed: () {
                    if (locationController.text.trim().isNotEmpty) {
                      Navigator.of(ctx).pop(true);
                    }
                  },
                  child: const Text('Confirm Verification'),
                ),
              ],
            );
          },
        ),
      );

      if (confirmed != true) return;
      if (!mounted) return;

      setState(() => _isProcessing = true);
      final user = context.read<AuthProvider>().currentUser;

      try {
        await _firestoreService.updateClaimStatus(
          claim.id,
          ClaimStatus.verified,
          verifiedById: user?.id,
          handoverLocation: locationController.text.trim(),
          handoverDateTime: selectedDateTime,
          itemId: claim.itemId,
        );

        // Record audit log for verification
        if (user != null) {
          await _firestoreService.recordAuditLog(
            adminId: user.id,
            adminName: user.fullName,
            action: AuditAction.claimVerified,
            targetId: claim.id,
            targetName: 'Claim: ${claim.itemTitle} (by ${claim.claimantName})',
            details: 'Handover location: ${locationController.text.trim()}',
          );
        }

        if (mounted) {
          if (user?.isAdmin ?? false) {
            AdminCelebrationFeedback.show(
              context,
              title: 'Claim Verified!',
              subtitle: 'Handover coordinates sent to ${claim.claimantName}.',
              color: AdminTokens.success,
            );
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Claim approved and verified! Handover coordinates sent.'),
                backgroundColor: AppColors.success,
              ),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Error approving claim. Please try again.')), backgroundColor: AppColors.danger),
          );
        }
      } finally {
        if (mounted) setState(() => _isProcessing = false);
      }
    } finally {
      locationController.dispose();
    }
  }

  Future<void> _handleRejectClaim(ClaimModel claim) async {
    final reasonController = TextEditingController();
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
          title: const Text('Reject Claim', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.danger)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Please provide a reason why this claim could not be verified (e.g. details do not match item features):',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: reasonController,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'e.g. Scratches, brand model, and contents do not match item.',
                  isDense: true,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.danger,
                minimumSize: const Size(0, 40),
              ),
              onPressed: () {
                if (reasonController.text.trim().isNotEmpty) {
                  Navigator.of(ctx).pop(true);
                }
              },
              child: const Text('Reject Claim'),
            ),
          ],
        ),
      );

      if (confirmed != true) return;
      if (!mounted) return;

      setState(() => _isProcessing = true);
      final user = context.read<AuthProvider>().currentUser;

      try {
        await _firestoreService.updateClaimStatus(
          claim.id,
          ClaimStatus.rejected,
          rejectionReason: reasonController.text.trim(),
          itemId: claim.itemId,
        );

        // Record audit log for rejection
        if (user != null) {
          await _firestoreService.recordAuditLog(
            adminId: user.id,
            adminName: user.fullName,
            action: AuditAction.claimRejected,
            targetId: claim.id,
            targetName: 'Claim: ${claim.itemTitle} (by ${claim.claimantName})',
            details: 'Reason: ${reasonController.text.trim()}',
          );
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Claim rejected.')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Error rejecting claim. Please try again.')), backgroundColor: AppColors.danger),
          );
        }
      } finally {
        if (mounted) setState(() => _isProcessing = false);
      }
    } finally {
      reasonController.dispose();
    }
  }

  Future<void> _pickReturnEvidence(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 70,
        maxWidth: 1200,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _returnEvidenceFile = picked;
        _returnEvidenceBytes = bytes;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Failed to select photo. Please try again.')), backgroundColor: AppColors.danger),
      );
    }
  }

  Future<void> _handleMarkAsReturned(ClaimModel claim) async {
    final evidenceFile = _returnEvidenceFile;
    if (evidenceFile == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
        title: const Text('Confirm Item Return', style: TextStyle(fontWeight: FontWeight.w700)),
        content: Text(
          'Confirm that "${claim.itemTitle}" has been physically returned to ${claim.claimantName}? '
          'The return evidence photo will be saved, the item will be marked as Returned, and the case will be closed.',
          style: const TextStyle(fontSize: 14, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0D9488),
              minimumSize: const Size(0, 40),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Mark as Returned'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isProcessing = true);
    try {
      final evidenceUrl = await _storageService.uploadReturnEvidencePhoto(
        file: evidenceFile,
        claimId: claim.id,
      );
      await _firestoreService.markItemReturnedFromClaim(
        claim,
        returnEvidencePhotoUrl: evidenceUrl,
      );
      if (mounted) {
        setState(() {
          _returnEvidenceFile = null;
          _returnEvidenceBytes = null;
        });
        AdminCelebrationFeedback.show(
          context,
          title: 'Item Reunited!',
          subtitle: '"${claim.itemTitle}" has been returned to ${claim.claimantName}.',
          color: AdminTokens.success,
          icon: Icons.celebration_rounded,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Error marking as returned. Please try again.')), backgroundColor: AppColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _handleMarkHandoverMissed(ClaimModel claim) async {
    final isFinalAttempt = claim.missedHandoverCount + 1 >= ClaimModel.maxHandoverAttempts;
    final reasonController = TextEditingController();
    final locationController = TextEditingController(
      text: claim.handoverLocation ??
          (claim.isHoldingOffice ? 'Lost & Found Office Desk (Room 204)' : 'Student Center Main Lobby'),
    );
    DateTime? nextDateTime = DateTime.now().add(const Duration(days: 1));
    final remainingAfterThis = ClaimModel.maxHandoverAttempts - (claim.missedHandoverCount + 1);
    const presetReasons = [
      'Owner did not show up',
      'Owner asked to reschedule',
      'Finder could not make it',
    ];
    String? validationError;

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (context, setDialogState) {
            final dateFormat = DateFormat('MMM dd, yyyy • h:mm a');
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
              title: Text(
                isFinalAttempt ? 'Final Handover Missed' : 'Mark Attempt Missed & Reschedule',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isFinalAttempt
                          ? 'This is attempt 3 of ${ClaimModel.maxHandoverAttempts}. Marking it missed will end this claim and move "${claim.itemTitle}" back to Possible matches for the owner.'
                          : 'Mark ${claim.handoverAttemptLabel} as missed ($remainingAfterThis attempt${remainingAfterThis == 1 ? '' : 's'} remaining) and schedule the next handover.',
                      style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const Text('Reason for Missed Handover *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: presetReasons.map((preset) {
                        return ActionChip(
                          label: Text(preset, style: const TextStyle(fontSize: 11)),
                          onPressed: () {
                            setDialogState(() {
                              reasonController.text = preset;
                              validationError = null;
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: reasonController,
                      maxLines: 2,
                      onChanged: (_) {
                        if (validationError != null) {
                          setDialogState(() => validationError = null);
                        }
                      },
                      decoration: InputDecoration(
                        hintText: 'Enter reason or short note...',
                        errorText: validationError,
                        border: const OutlineInputBorder(),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                    ),
                    if (!isFinalAttempt) ...[
                      const SizedBox(height: AppSpacing.md),
                      const Text('Next Handover Location *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      TextField(
                        controller: locationController,
                        decoration: const InputDecoration(
                          hintText: 'e.g. Library Main Counter',
                          border: OutlineInputBorder(),
                          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      const Text('Next Scheduled Handover Time', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      InkWell(
                        onTap: () async {
                          final pickedDate = await showDatePicker(
                            context: context,
                            initialDate: nextDateTime ?? DateTime.now().add(const Duration(days: 1)),
                            firstDate: DateTime.now(),
                            lastDate: DateTime.now().add(const Duration(days: 30)),
                          );
                          if (pickedDate != null && context.mounted) {
                            final pickedTime = await showTimePicker(
                              context: context,
                              initialTime: TimeOfDay.fromDateTime(nextDateTime ?? DateTime.now()),
                            );
                            if (pickedTime != null) {
                              setDialogState(() {
                                nextDateTime = DateTime(
                                  pickedDate.year,
                                  pickedDate.month,
                                  pickedDate.day,
                                  pickedTime.hour,
                                  pickedTime.minute,
                                );
                              });
                            }
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            border: Border.all(color: AppColors.borderLight),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.calendar_today_outlined, size: 16, color: AppColors.primary),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  nextDateTime != null ? dateFormat.format(nextDateTime!) : 'Select date & time',
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isFinalAttempt ? AppColors.danger : null,
                    minimumSize: const Size(0, 40),
                  ),
                  onPressed: () {
                    if (reasonController.text.trim().isEmpty) {
                      setDialogState(() => validationError = 'Please enter a reason.');
                      return;
                    }
                    if (!isFinalAttempt && locationController.text.trim().isEmpty) {
                      setDialogState(() => validationError = 'Please enter the next handover location.');
                      return;
                    }
                    Navigator.of(ctx).pop(true);
                  },
                  child: Text(isFinalAttempt ? 'Confirm Missed' : 'Save Next Handover'),
                ),
              ],
            );
          },
        ),
      );

      if (confirmed != true) return;
      setState(() => _isProcessing = true);
      try {
        await _firestoreService.markHandoverMissed(
          claim,
          reason: reasonController.text.trim(),
          nextLocation: locationController.text.trim(),
          nextDateTime: isFinalAttempt ? null : nextDateTime,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isFinalAttempt
                    ? 'All 3 handover attempts used up. Choose to keep holding or turn over to the office.'
                    : 'Attempt marked missed. Next handover scheduled ($remainingAfterThis remaining).',
              ),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Error updating handover. Please try again.')), backgroundColor: AppColors.danger),
          );
        }
      } finally {
        if (mounted) setState(() => _isProcessing = false);
      }
    } finally {
      reasonController.dispose();
      locationController.dispose();
    }
  }

  Future<void> _handleKeepHolding(ClaimModel claim) async {
    setState(() => _isProcessing = true);
    try {
      await _firestoreService.chooseKeepHoldingAfterExpiry(claim);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('You chose to keep holding the item.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Error. Please try again.')), backgroundColor: AppColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _pickTurnoverEvidence(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 70,
        maxWidth: 1200,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _turnoverEvidenceFile = picked;
        _turnoverEvidenceBytes = bytes;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Failed to select photo. Please try again.')), backgroundColor: AppColors.danger),
      );
    }
  }

  Future<void> _handleTurnOverToOffice(ClaimModel claim) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
        title: const Text('Request Turnover to Office', style: TextStyle(fontWeight: FontWeight.w700)),
        content: Text(
          'Send a turnover request for "${claim.itemTitle}" to the Lost & Found Office? '
          'Wait for the office admin to accept the request before bringing the item.',
          style: const TextStyle(fontSize: 14, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0D9488),
              minimumSize: const Size(0, 40),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Send Turnover Request'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final finderName = context.read<AuthProvider>().currentUser?.fullName ?? 'Finder';
    setState(() => _isProcessing = true);
    try {
      await _firestoreService.requestTurnoverToOffice(claim, finderName: finderName);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Turnover request sent to the office. Waiting for admin acceptance.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Error requesting turnover. Please try again.')), backgroundColor: AppColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _handleAcceptTurnover(ClaimModel claim) async {
    setState(() => _isProcessing = true);
    try {
      await _firestoreService.acceptTurnoverRequest(claim);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Turnover request accepted. Finder notified to bring the item.'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Error accepting turnover. Please try again.')), backgroundColor: AppColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _handleDeclineTurnover(ClaimModel claim) async {
    setState(() => _isProcessing = true);
    try {
      await _firestoreService.declineTurnoverRequest(claim);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Turnover request declined. Finder keeps holding the item.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Error declining turnover. Please try again.')), backgroundColor: AppColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _handleCompleteTurnover(ClaimModel claim) async {
    final file = _turnoverEvidenceFile;
    if (file == null) return;

    final finderName = context.read<AuthProvider>().currentUser?.fullName ?? 'Finder';
    setState(() => _isProcessing = true);
    try {
      final url = await _storageService.uploadTurnoverEvidencePhoto(
        file: file,
        claimId: claim.id,
      );
      await _firestoreService.completeTurnoverToOffice(
        claim,
        turnoverEvidencePhotoUrl: url,
        finderName: finderName,
      );
      if (mounted) {
        setState(() {
          _turnoverEvidenceFile = null;
          _turnoverEvidenceBytes = null;
        });
        AdminCelebrationFeedback.show(
          context,
          title: 'Turnover Completed!',
          subtitle: 'Custody has passed to the Lost & Found Office.',
          color: AdminTokens.teal,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Error completing turnover. Please try again.')), backgroundColor: AppColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final currentUser = authProvider.currentUser;
    final isAdmin = authProvider.isAdmin;

    return StreamBuilder<ClaimModel?>(
      stream: _firestoreService.streamClaimById(widget.claimId),
      initialData: widget.initialClaim,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            backgroundColor: AppColors.background,
            appBar: AppBar(title: const Text('Claim Details')),
            body: AsyncErrorState(
              title: 'Unable to load claim details',
              message: friendlyErrorMessage(snapshot.error),
              onRetry: () => setState(() {}),
            ),
          );
        }
        final claim = snapshot.data;

        if (snapshot.connectionState == ConnectionState.waiting && claim == null) {
          return const Scaffold(
            backgroundColor: AppColors.background,
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (claim == null) {
          return Scaffold(
            backgroundColor: AppColors.background,
            appBar: AppBar(title: const Text('Claim Not Found')),
            body: const Center(
              child: Text('This claim does not exist or was removed.', style: TextStyle(color: AppColors.textSecondary)),
            ),
          );
        }

        final dateFormat = DateFormat('MMM dd, yyyy • h:mm a');
        final statusColor = _getStatusColor(claim.status);
        final isClaimant = currentUser?.id == claim.claimantId;

        // Strict Privacy Authorization Rule
        final canViewEvidence = claim.canViewPrivateEvidence(
          currentUserId: currentUser?.id ?? '',
          isAdmin: isAdmin,
        );

        final isVerifier = (currentUser?.id == claim.finderUserId && !claim.isHoldingOffice) ||
            (isAdmin && claim.isHoldingOffice);
        final canVerifyOrReject = claim.status == ClaimStatus.pending && isVerifier;

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: AppColors.surfaceWhite,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: AppColors.textHeading),
              onPressed: () => Navigator.of(context).pop(),
            ),
            title: const Text(
              'Claim Details',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textHeading),
            ),
            centerTitle: true,
            actions: [
              IconButton(
                icon: const Icon(Icons.chat_bubble_outline_rounded, color: AppColors.primary),
                tooltip: isClaimant ? 'Message Finder' : 'Message Claimant',
                onPressed: () => _handleOpenChat(claim),
              ),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(color: AppColors.borderLight, height: 1),
            ),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Status Header Card
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWhite,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    border: Border.all(color: statusColor.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          claim.status == ClaimStatus.verified
                              ? Icons.verified_rounded
                              : claim.status == ClaimStatus.rejected
                                  ? Icons.cancel_outlined
                                  : Icons.pending_actions_rounded,
                          color: statusColor,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              claim.status.displayName,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: statusColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Submitted on ${dateFormat.format(claim.createdAt)}',
                              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                ClaimStatusBanner(
                  claim: claim,
                  showJourneySteps: true,
                  tappable: false,
                ),
                const SizedBox(height: AppSpacing.md),

                // Verified Handover Info & Attempt History
                if (claim.status == ClaimStatus.verified || claim.handoverHistory.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 20),
                            const SizedBox(width: AppSpacing.sm),
                            const Expanded(
                              child: Text(
                                'Handover Coordination',
                                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.success),
                              ),
                            ),
                            if (claim.status == ClaimStatus.verified)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppColors.success.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  claim.handoverAttemptLabel,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.success,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        if (claim.status == ClaimStatus.verified) ...[
                          const SizedBox(height: AppSpacing.xs),
                          if (claim.handoverLocation != null) ...[
                            Text(
                              'Location: ${claim.handoverLocation}',
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.textHeading),
                            ),
                          ],
                          if (claim.handoverDateTime != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Scheduled Time: ${dateFormat.format(claim.handoverDateTime!)}',
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            ),
                          ],
                          const SizedBox(height: 6),
                          const Text(
                            'Please present your institutional/community ID upon collection.',
                            style: TextStyle(fontSize: 11, color: AppColors.textSecondary, fontStyle: FontStyle.italic),
                          ),
                        ],
                        if (claim.handoverHistory.isNotEmpty) ...[
                          const Divider(height: 18),
                          const Text(
                            'Handover Attempt History',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textHeading,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ...claim.handoverHistory.map((attempt) {
                            return Container(
                              width: double.infinity,
                              margin: const EdgeInsets.only(bottom: 6),
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceWhite,
                                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                                border: Border.all(color: AppColors.borderLight),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        'Attempt ${attempt.attemptNumber} of ${ClaimModel.maxHandoverAttempts}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textHeading,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppColors.warning.withValues(alpha: 0.14),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          attempt.outcome,
                                          style: const TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.warning,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Reason: ${attempt.reason}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textHeading,
                                    ),
                                  ),
                                  if (attempt.location != null && attempt.location!.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      'Place: ${attempt.location}',
                                      style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                    ),
                                  ],
                                  if (attempt.scheduledTime != null) ...[
                                    const SizedBox(height: 1),
                                    Text(
                                      'Scheduled: ${dateFormat.format(attempt.scheduledTime!)}',
                                      style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          }),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                // Rejected Reason Info
                if (claim.status == ClaimStatus.rejected && claim.rejectionReason != null) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.danger.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      border: Border.all(color: AppColors.danger.withValues(alpha: 0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.info_outline_rounded, color: AppColors.danger, size: 20),
                            SizedBox(width: AppSpacing.sm),
                            Text(
                              'Rejection Reason',
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.danger),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          claim.rejectionReason!,
                          style: const TextStyle(fontSize: 13, color: AppColors.textHeading),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                // Related Item Card
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWhite,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Claimed Item',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                            child: Container(
                              width: 50,
                              height: 50,
                              color: AppColors.primarySurface,
                              child: claim.itemPhoto != null
                                  ? AppImage(
                                      url: claim.itemPhoto!,
                                      fit: BoxFit.cover,
                                      errorWidget: const Icon(Icons.inventory_2_rounded, color: AppColors.primary),
                                    )
                                  : const Icon(Icons.inventory_2_rounded, color: AppColors.primary),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  claim.itemTitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                                ),
                                Text(
                                  '${claim.itemCategory} • ${claim.itemLocation}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                ),
                                if (claim.itemSerialNumber != null && claim.itemSerialNumber!.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  SerialBadge(serialNumber: claim.itemSerialNumber, compact: true),
                                ],
                                if (claim.isHoldingOffice) ...[
                                  const SizedBox(height: 2),
                                  const Text(
                                    'Deposited at Office Desk',
                                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.primary),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => ItemDetailsScreen(itemId: claim.itemId),
                                ),
                              );
                            },
                            child: const Text('View Item', style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Claim Description Card
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWhite,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Claimant Statement',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'By ${claim.claimantName} (${claim.claimantEmail ?? ''})',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                      if (claim.claimantContact != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Contact: ${claim.claimantContact!}',
                          style: const TextStyle(fontSize: 12, color: AppColors.primary),
                        ),
                      ],
                      const Divider(height: 16),
                      Text(
                        claim.claimDescription,
                        style: const TextStyle(fontSize: 13, color: AppColors.textHeading, height: 1.4),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Private Evidence Section (STRICT ACCESS CONTROL)
                if (canViewEvidence) ...[
                  // Authorized: Claimant, Finder, or Office Admin if isHoldingOffice
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.primarySurface.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.shield_outlined, color: AppColors.primary, size: 20),
                            SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                'Confidential Ownership Evidence',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.primaryDark),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Visible only to authorized parties: claimant, item finder, or office administrator (if at desk).',
                          style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                        ),
                        const Divider(height: 16),

                        if (claim.marksOrScratches != null) ...[
                          _buildEvidenceItem('Distinguishing Marks & Scratches', claim.marksOrScratches!),
                          const SizedBox(height: AppSpacing.sm),
                        ],
                        if (claim.brandOrColorDetails != null) ...[
                          _buildEvidenceItem('Brand / Color / Specifications', claim.brandOrColorDetails!),
                          const SizedBox(height: AppSpacing.sm),
                        ],
                        if (claim.contentsInside != null) ...[
                          _buildEvidenceItem('Contents Inside Pockets/Slots', claim.contentsInside!),
                          const SizedBox(height: AppSpacing.sm),
                        ],
                        if (claim.itemCategory.trim().toLowerCase() == 'electronics' &&
                            claim.lockCodeOrPasscode != null &&
                            claim.lockCodeOrPasscode!.isNotEmpty) ...[
                          _buildEvidenceItem('Wallpaper / Lock Passcode', claim.lockCodeOrPasscode!),
                          const SizedBox(height: AppSpacing.sm),
                        ],

                        // Proof Photos
                        if (claim.proofPhotoUrls.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          const Text(
                            'Uploaded Proof Documentation:',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 80,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: claim.proofPhotoUrls.length,
                              separatorBuilder: (_, _) => const SizedBox(width: 8),
                              itemBuilder: (context, idx) {
                                return ClipRRect(
                                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                                  child: Container(
                                    width: 80,
                                    height: 80,
                                    color: AppColors.surfaceVariant,
                                    child: AppImage(
                                      url: claim.proofPhotoUrls[idx],
                                      fit: BoxFit.cover,
                                      errorWidget: const Icon(Icons.broken_image_rounded),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (isVerifier) ...[
                    const SizedBox(height: AppSpacing.md),
                    StreamBuilder<ItemModel?>(
                      stream: _firestoreService.streamItemById(claim.itemId),
                      builder: (context, itemSnap) {
                        final item = itemSnap.data;
                        if (item == null) return const SizedBox.shrink();
                        final hasPriv = item.privateDetails != null && item.privateDetails!.isNotEmpty;
                        final hasLock = item.category.trim().toLowerCase() == 'electronics' &&
                            item.lockScreenDetails != null &&
                            item.lockScreenDetails!.isNotEmpty;
                        if (!hasPriv && !hasLock) return const SizedBox.shrink();

                        return Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceWhite,
                            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                            border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                children: [
                                  Icon(Icons.fact_check_outlined, color: AppColors.primary, size: 18),
                                  SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Text(
                                      'Recorded Item Private Details (Verifier Only)',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.primaryDark),
                                    ),
                                  ),
                                ],
                              ),
                              const Divider(height: 14),
                              if (hasPriv) ...[
                                _buildEvidenceItem('Private Identifying Details', item.privateDetails!),
                                if (hasLock) const SizedBox(height: AppSpacing.sm),
                              ],
                              if (hasLock)
                                _buildEvidenceItem('Lock Screen Wallpaper or Passcode Pattern', item.lockScreenDetails!),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ] else ...[
                  // Unauthorized: Privacy blocked
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.lock_outline_rounded, color: AppColors.inactiveGrey, size: 20),
                        SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Confidential Claim Evidence Hidden',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Under community privacy regulations, private evidence (secret marks, contents, lock patterns, receipts) is visible strictly to the claimant, the finder holding the item, and the office administrator (only when the item is deposited at the office desk).',
                                style: TextStyle(fontSize: 11, color: AppColors.textSecondary, height: 1.4),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),

                // Review & Verification Actions
                if (canVerifyOrReject) ...[
                  const Text(
                    'Verification Decision',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _isProcessing ? null : () => _handleRejectClaim(claim),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: AppColors.danger),
                            minimumSize: const Size(0, 48),
                          ),
                          child: const Text('Reject Claim', style: TextStyle(color: AppColors.danger, fontWeight: FontWeight.w700)),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _isProcessing ? null : () => _handleVerifyClaim(claim),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.success,
                            minimumSize: const Size(0, 48),
                          ),
                          child: const Text('Approve & Verify', style: TextStyle(fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ],
                  ),
                ],
                if (claim.returnEvidencePhotoUrl != null &&
                    claim.returnEvidencePhotoUrl!.isNotEmpty &&
                    claim.canViewReturnEvidence(
                      currentUserId: currentUser?.id ?? '',
                      isAdmin: isAdmin,
                    )) ...[
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWhite,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      border: Border.all(color: AppColors.success.withValues(alpha: 0.35)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.verified_user_rounded, color: AppColors.success, size: 18),
                            SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                'Return Evidence (Private Documentation)',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textHeading,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (claim.returnedAt != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Returned on ${dateFormat.format(claim.returnedAt!)}',
                            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.sm),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                          child: SizedBox(
                            width: double.infinity,
                            height: 180,
                            child: AppImage(
                              url: claim.returnEvidencePhotoUrl!,
                              fit: BoxFit.cover,
                              errorWidget: const Center(
                                child: Icon(Icons.broken_image_rounded, color: AppColors.inactiveGrey),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (claim.status == ClaimStatus.verified && isVerifier) ...[
                  const SizedBox(height: AppSpacing.md),
                  StreamBuilder<ItemModel?>(
                    stream: _firestoreService.streamItemById(claim.itemId),
                    builder: (context, itemSnap) {
                      final item = itemSnap.data;
                      if (item == null) return const SizedBox.shrink();
                      if (item.isFinished) {
                        return Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceVariant,
                            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.check_circle_rounded, color: AppColors.success, size: 20),
                              SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  'Item returned — case closed',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textHeading,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceWhite,
                              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                              border: Border.all(color: AppColors.borderLight),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Row(
                                  children: [
                                    Icon(Icons.camera_alt_outlined, color: Color(0xFF0D9488), size: 18),
                                    SizedBox(width: AppSpacing.sm),
                                    Expanded(
                                      child: Text(
                                        'Return Evidence (Required)',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textHeading,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                const Text(
                                  'Take a photo or upload an image showing the item being handed to the owner. This is for documentation and proof that the item was returned to the owner.',
                                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                if (_returnEvidenceBytes != null) ...[
                                  Stack(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                                        child: Image.memory(
                                          _returnEvidenceBytes!,
                                          width: double.infinity,
                                          height: 180,
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                      Positioned(
                                        top: 8,
                                        right: 8,
                                        child: Material(
                                          color: Colors.black54,
                                          shape: const CircleBorder(),
                                          child: IconButton(
                                            icon: const Icon(Icons.close_rounded, color: Colors.white, size: 18),
                                            tooltip: 'Remove photo',
                                            onPressed: _isProcessing
                                                ? null
                                                : () => setState(() {
                                                      _returnEvidenceFile = null;
                                                      _returnEvidenceBytes = null;
                                                    }),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                ],
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: _isProcessing
                                            ? null
                                            : () => _pickReturnEvidence(ImageSource.camera),
                                        icon: const Icon(Icons.photo_camera_outlined, size: 18),
                                        label: const Text('Camera', overflow: TextOverflow.ellipsis),
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: _isProcessing
                                            ? null
                                            : () => _pickReturnEvidence(ImageSource.gallery),
                                        icon: const Icon(Icons.photo_library_outlined, size: 18),
                                        label: const Text('Gallery', overflow: TextOverflow.ellipsis),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          ElevatedButton.icon(
                            onPressed: (_isProcessing || _returnEvidenceFile == null)
                                ? null
                                : () => _handleMarkAsReturned(claim),
                            icon: const Icon(Icons.assignment_turned_in_rounded, size: 18),
                            label: Text(
                              _isProcessing ? 'Saving Return Evidence...' : 'Mark as Returned',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0D9488),
                              minimumSize: const Size(double.infinity, 50),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          OutlinedButton.icon(
                            onPressed: _isProcessing ? null : () => _handleMarkHandoverMissed(claim),
                            icon: const Icon(Icons.event_busy_rounded, size: 18, color: AppColors.warning),
                            label: Text(
                              'Owner Did Not Show (${claim.handoverAttemptLabel})',
                              style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.warning),
                              overflow: TextOverflow.ellipsis,
                            ),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: AppColors.warning),
                              minimumSize: const Size(double.infinity, 46),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
                if (claim.status == ClaimStatus.expired ||
                    claim.missedHandoverCount >= ClaimModel.maxHandoverAttempts ||
                    claim.turnoverStatus != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      border: Border.all(color: AppColors.warning.withValues(alpha: 0.35)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.event_busy_rounded, color: AppColors.warning, size: 20),
                            SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                'All 3 Handover Attempts Used Up',
                                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        if (claim.turnoverStatus != null) ...[
                          TurnoverProgressCard(status: claim.turnoverStatus!),
                          const SizedBox(height: AppSpacing.sm),
                          if (claim.turnoverStatus == TurnoverStatus.requested) ...[
                            Text(
                              isAdmin
                                  ? 'The finder requested to turn this item over to the office. Accept to allow the finder to bring the item, or decline.'
                                  : 'Turnover requested. Waiting for the office admin to accept your request before you bring the item.',
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
                            ),
                            if (isAdmin) ...[
                              const SizedBox(height: AppSpacing.sm),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: _isProcessing ? null : () => _handleDeclineTurnover(claim),
                                      child: const Text('Decline'),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: ElevatedButton(
                                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0D9488)),
                                      onPressed: _isProcessing ? null : () => _handleAcceptTurnover(claim),
                                      child: const Text('Accept Turnover'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ] else if (claim.turnoverStatus == TurnoverStatus.accepted) ...[
                            Text(
                              isAdmin
                                  ? 'Turnover accepted. When the finder hands the item over, take or upload a proof photo of the item received at the office to complete the turnover.'
                                  : 'Accepted by the office — hand the item to the office. The office will attach the proof photo when they receive it.',
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
                            ),
                            if (isAdmin) ...[
                              const SizedBox(height: AppSpacing.sm),
                              if (_turnoverEvidenceBytes != null) ...[
                                Stack(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                                      child: Image.memory(
                                        _turnoverEvidenceBytes!,
                                        width: double.infinity,
                                        height: 160,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                    Positioned(
                                      top: 8,
                                      right: 8,
                                      child: Material(
                                        color: Colors.black54,
                                        shape: const CircleBorder(),
                                        child: IconButton(
                                          icon: const Icon(Icons.close_rounded, color: Colors.white, size: 18),
                                          onPressed: _isProcessing
                                              ? null
                                              : () => setState(() {
                                                    _turnoverEvidenceFile = null;
                                                    _turnoverEvidenceBytes = null;
                                                  }),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.sm),
                              ],
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: _isProcessing
                                          ? null
                                          : () => _pickTurnoverEvidence(ImageSource.camera),
                                      icon: const Icon(Icons.photo_camera_outlined, size: 18),
                                      label: const Text('Camera', overflow: TextOverflow.ellipsis),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: _isProcessing
                                          ? null
                                          : () => _pickTurnoverEvidence(ImageSource.gallery),
                                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                                      label: const Text('Gallery', overflow: TextOverflow.ellipsis),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              ElevatedButton.icon(
                                onPressed: (_isProcessing || _turnoverEvidenceFile == null)
                                    ? null
                                    : () => _handleCompleteTurnover(claim),
                                icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                                label: Text(
                                  _isProcessing ? 'Completing Turnover...' : 'Complete turnover',
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF0D9488),
                                  minimumSize: const Size(double.infinity, 48),
                                ),
                              ),
                            ],
                          ] else if (claim.turnoverStatus == TurnoverStatus.completed) ...[
                            const Text(
                              'Turnover completed. Custody has passed to the Lost & Found Office.',
                              style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
                            ),
                            if (claim.turnoverEvidencePhotoUrl != null &&
                                claim.turnoverEvidencePhotoUrl!.isNotEmpty &&
                                claim.canViewReturnEvidence(
                                  currentUserId: currentUser?.id ?? '',
                                  isAdmin: isAdmin,
                                )) ...[
                              const SizedBox(height: AppSpacing.sm),
                              const Text(
                                'Turnover Evidence (Private Documentation)',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                              ),
                              const SizedBox(height: 6),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                                child: SizedBox(
                                  width: double.infinity,
                                  height: 160,
                                  child: AppImage(
                                    url: claim.turnoverEvidencePhotoUrl!,
                                    fit: BoxFit.cover,
                                    errorWidget: const Center(
                                      child: Icon(Icons.broken_image_rounded, color: AppColors.inactiveGrey),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ] else ...[
                          Text(
                            isClaimant
                                ? 'All 3 scheduled handover attempts were missed. You can submit a new claim from Possible matches.'
                                : claim.postExpiryCustody == 'turned_over_to_office' || claim.isHoldingOffice
                                    ? 'This item was turned over to the Lost & Found Office. Admin will handle future claims.'
                                    : claim.postExpiryCustody == 'kept_by_finder'
                                        ? 'You chose to keep holding this item. Any new claim will come to you for review.'
                                        : 'The owner missed all 3 handover attempts. Choose whether to keep holding this item or turn it over to the office.',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
                          ),
                          if (currentUser?.id == claim.finderUserId &&
                              claim.postExpiryCustody == null &&
                              !claim.isHoldingOffice) ...[
                            const SizedBox(height: AppSpacing.md),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: _isProcessing ? null : () => _handleKeepHolding(claim),
                                    child: const Text('Keep Holding Item', textAlign: TextAlign.center),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF0D9488),
                                    ),
                                    onPressed: _isProcessing ? null : () => _handleTurnOverToOffice(claim),
                                    child: const Text('Turn Over to Office', textAlign: TextAlign.center),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildEvidenceItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textHeading)),
      ],
    );
  }
}
