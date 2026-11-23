import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../models/claim_model.dart';
import '../../models/audit_log_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../chat/chat_screen.dart';
import '../items/item_details_screen.dart';
import '../../widgets/app_image.dart';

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
  bool _isProcessing = false;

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
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to open chat: $e')),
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
    }
  }

  Future<void> _handleVerifyClaim(ClaimModel claim) async {
    final locationController = TextEditingController(
      text: claim.isHoldingOffice ? 'Lost & Found Office Desk (Room 204)' : 'Student Center Main Lobby',
    );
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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Claim approved and verified! Handover coordinates sent.'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error approving claim: $e'), backgroundColor: AppColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _handleRejectClaim(ClaimModel claim) async {
    final reasonController = TextEditingController();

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
          SnackBar(content: Text('Error rejecting claim: $e'), backgroundColor: AppColors.danger),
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

        final canVerifyOrReject = claim.status == ClaimStatus.pending &&
            ((currentUser?.id == claim.finderUserId && !claim.isHoldingOffice) ||
             (isAdmin && claim.isHoldingOffice));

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

                // Verified Handover Info
                if (claim.status == ClaimStatus.verified) ...[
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
                        const Row(
                          children: [
                            Icon(Icons.check_circle_rounded, color: AppColors.success, size: 20),
                            SizedBox(width: AppSpacing.sm),
                            Text(
                              'Handover Coordination',
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.success),
                            ),
                          ],
                        ),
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
                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                                ),
                                Text(
                                  '${claim.itemCategory} • ${claim.itemLocation}',
                                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                ),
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
                            Text(
                              'Confidential Ownership Evidence',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.primaryDark),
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
                        if (claim.lockCodeOrPasscode != null) ...[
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
                const SizedBox(height: AppSpacing.lg),

                // Message Button to connect parties directly
                OutlinedButton.icon(
                  onPressed: () => _handleOpenChat(claim),
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                  label: Text(isClaimant ? 'Message Finder' : 'Message Claimant'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 46),
                  ),
                ),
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
