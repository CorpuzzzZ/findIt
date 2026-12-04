import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../models/claim_model.dart';
import '../../models/item_model.dart';
import '../../models/match_model.dart';
import '../../providers/app_navigation_provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/firestore_service.dart';
import '../../services/matching_engine_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../claims/submit_claim_screen.dart';
import '../chat/chat_screen.dart';
import '../matches/match_details_screen.dart';
import '../post/post_item_screen.dart';
import '../../widgets/admin/admin_celebration_overlay.dart';
import '../../widgets/async_state_view.dart';
import '../../widgets/admin/admin_design_tokens.dart';
import '../../widgets/app_image.dart';
import '../../widgets/claim_status_banner.dart';
import '../../widgets/serial_badge.dart';
import '../../widgets/turnover_progress_card.dart';

class ItemDetailsScreen extends StatefulWidget {
  final String itemId;
  final ItemModel? initialItem;

  const ItemDetailsScreen({
    super.key,
    required this.itemId,
    this.initialItem,
  });

  @override
  State<ItemDetailsScreen> createState() => _ItemDetailsScreenState();
}

class _ItemDetailsScreenState extends State<ItemDetailsScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final StorageService _storageService = StorageService();
  final ImagePicker _picker = ImagePicker();
  bool _isUpdating = false;
  XFile? _turnoverEvidenceFile;
  Uint8List? _turnoverEvidenceBytes;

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

  Future<void> _handleAcceptItemTurnover(ItemModel item) async {
    setState(() => _isUpdating = true);
    try {
      await _firestoreService.acceptItemTurnoverRequest(item);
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
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  Future<void> _handleDeclineItemTurnover(ItemModel item) async {
    setState(() => _isUpdating = true);
    try {
      await _firestoreService.declineItemTurnoverRequest(item);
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
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  Future<void> _handleCompleteItemTurnover(ItemModel item) async {
    final file = _turnoverEvidenceFile;
    if (file == null) return;

    final finderName = context.read<AuthProvider>().currentUser?.fullName ?? 'Finder';
    setState(() => _isUpdating = true);
    try {
      final url = await _storageService.uploadTurnoverEvidencePhoto(
        file: file,
        claimId: 'item_${item.id}',
      );
      await _firestoreService.completeItemTurnoverToOffice(
        item,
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
          subtitle: 'Custody passed to the office — post updated to "At the office".',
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
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  Future<void> _handleOpenChat(ItemModel item) async {
    final currentUser = context.read<AuthProvider>().currentUser;
    if (currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please log in to send messages.')),
      );
      return;
    }
    if (currentUser.id == item.userId) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final otherUser = await _firestoreService.getUserById(item.userId);
      final otherName = otherUser?.fullName ?? (item.isLost ? 'Item Owner' : 'Finder');

      final conversation = await _firestoreService.getOrCreateConversation(
        currentUserId: currentUser.id,
        currentUserName: currentUser.fullName,
        otherUserId: item.userId,
        otherUserName: otherName,
        itemId: item.id,
        itemTitle: item.title,
        itemPhoto: item.photoUrls.isNotEmpty ? item.photoUrls.first : null,
      );

      if (!mounted) return;
      Navigator.of(context).pop();

      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            chatId: conversation.id,
            initialConversation: conversation,
            contextItemId: item.id,
            contextItemTitle: item.title,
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

  Color _getStatusColor(ItemStatus status) {
    switch (status) {
      case ItemStatus.reported:
        return AppColors.primary;
      case ItemStatus.possibleMatch:
        return const Color(0xFF7048E8); // Purple
      case ItemStatus.verifiedAwaitingClaim:
        return const Color(0xFF0D9488); // Emerald Teal
      case ItemStatus.claimed:
        return AppColors.warning;
      case ItemStatus.verified:
        return const Color(0xFF1098AD); // Teal
      case ItemStatus.returned:
        return AppColors.success;
      case ItemStatus.closed:
        return AppColors.inactiveGrey;
      case ItemStatus.flagged:
        return AppColors.danger;
    }
  }

  Future<void> _handleDeletePost(ItemModel item) async {
    if (!(context.read<AuthProvider>().currentUser?.isAdmin ?? false)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
        title: const Text('Delete Post', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.danger)),
        content: const Text(
          'Are you sure you want to delete this post? This action cannot be undone and will permanently remove this report.',
          style: TextStyle(fontSize: 14, height: 1.5),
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
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isUpdating = true);
    try {
      await _firestoreService.deleteItem(item.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Post deleted successfully')),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Failed to delete post. Please try again.')), backgroundColor: AppColors.danger),
        );
        setState(() => _isUpdating = false);
      }
    }
  }

  Future<void> _handleFlagDialog(ItemModel item) async {
    final reasonController = TextEditingController();
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
          title: const Text('Flag Post for Moderation', style: TextStyle(fontWeight: FontWeight.w700)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Specify the reason for flagging this post (e.g. inappropriate content, spam, policy violation):',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: reasonController,
                decoration: const InputDecoration(
                  hintText: 'Reason for flagging',
                  isDense: true,
                ),
                maxLines: 2,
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
              child: const Text('Flag Post'),
            ),
          ],
        ),
      );

      if (confirmed != true) return;

      setState(() => _isUpdating = true);
      try {
        await _firestoreService.flagItem(item.id, reason: reasonController.text.trim());
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Post flagged for admin review')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Failed to flag post. Please try again.')), backgroundColor: AppColors.danger),
          );
        }
      } finally {
        if (mounted) setState(() => _isUpdating = false);
      }
    } finally {
      reasonController.dispose();
    }
  }

  Future<void> _handleUnflag(ItemModel item) async {
    setState(() => _isUpdating = true);
    try {
      await _firestoreService.unflagItem(item.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Post unflagged and restored')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Failed to unflag. Please try again.')), backgroundColor: AppColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final currentUser = authProvider.currentUser;
    final isAdmin = authProvider.isAdmin;

    return StreamBuilder<ItemModel?>(
      stream: _firestoreService.streamItemById(widget.itemId),
      initialData: widget.initialItem,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            backgroundColor: AdminTokens.canvas,
            appBar: AppBar(title: const Text('Item Details')),
            body: AsyncErrorState(
              title: 'Unable to load item details',
              message: friendlyErrorMessage(snapshot.error),
              onRetry: () => setState(() {}),
            ),
          );
        }
        final item = snapshot.data;

        if (snapshot.connectionState == ConnectionState.waiting && item == null) {
          return const Scaffold(
            backgroundColor: AdminTokens.canvas,
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (item == null) {
          return Scaffold(
            backgroundColor: AdminTokens.canvas,
            appBar: AppBar(title: const Text('Item Not Found')),
            body: const Center(
              child: Text(
                'This item report no longer exists or was removed by moderation.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
          );
        }

        final isOwner = currentUser?.id == item.userId;
        final dateFormat = DateFormat('MMMM dd, yyyy • h:mm a');

        return Scaffold(
          backgroundColor: AdminTokens.canvas,
          appBar: AppBar(
            backgroundColor: AppColors.surfaceWhite,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: AppColors.textHeading),
              onPressed: () => Navigator.of(context).pop(),
            ),
            title: Text(
              item.isLost ? 'Lost Item Report' : 'Found Item Report',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.textHeading,
              ),
            ),
            centerTitle: true,
            actions: [
              if ((isOwner && item.canFinderEdit) || isAdmin)
                PopupMenuButton<String>(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
                  icon: const Icon(Icons.more_vert_rounded, color: AppColors.textHeading),
                  onSelected: (val) {
                    if (val == 'edit') {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => PostItemScreen(editItem: item),
                        ),
                      );
                    } else if (val == 'delete') {
                      _handleDeletePost(item);
                    } else if (val == 'flag') {
                      _handleFlagDialog(item);
                    } else if (val == 'unflag') {
                      _handleUnflag(item);
                    }
                  },
                  itemBuilder: (ctx) => [
                    if (isOwner && item.canFinderEdit)
                      const PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(Icons.edit_outlined, size: 20, color: AppColors.primary),
                            SizedBox(width: 8),
                            Text('Edit Post'),
                          ],
                        ),
                      ),
                    if (isAdmin && !item.isFlagged)
                      const PopupMenuItem(
                        value: 'flag',
                        child: Row(
                          children: [
                            Icon(Icons.flag_outlined, size: 20, color: AppColors.warning),
                            SizedBox(width: 8),
                            Text('Flag Post'),
                          ],
                        ),
                      ),
                    if (isAdmin && item.isFlagged)
                      const PopupMenuItem(
                        value: 'unflag',
                        child: Row(
                          children: [
                            Icon(Icons.outlined_flag_rounded, size: 20, color: AppColors.success),
                            SizedBox(width: 8),
                            Text('Restore / Clear Flag'),
                          ],
                        ),
                      ),
                    if (isAdmin)
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete_outline_rounded, size: 20, color: AppColors.danger),
                            SizedBox(width: 8),
                            Text('Delete Post', style: TextStyle(color: AppColors.danger)),
                          ],
                        ),
                      ),
                  ],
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
                // Flag Banner if flagged
                if (item.isFlagged) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.danger.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      border: Border.all(color: AppColors.danger.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.warning_amber_rounded, color: AppColors.danger, size: 22),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Post Flagged for Moderation',
                                style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.danger, fontSize: 13),
                              ),
                              if (item.flagReason != null && item.flagReason!.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  'Reason: ${item.flagReason}',
                                  style: const TextStyle(fontSize: 12, color: AppColors.textHeading),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                // Photos Carousel / Gallery
                if (item.photoUrls.isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                    child: Container(
                      height: 250,
                      color: AppColors.surfaceVariant,
                      child: PageView.builder(
                        itemCount: item.photoUrls.length,
                        itemBuilder: (context, idx) {
                          return AppImage(
                            url: item.photoUrls[idx],
                            fit: BoxFit.cover,
                            width: double.infinity,
                            errorWidget: const Center(
                              child: Icon(Icons.broken_image_rounded, size: 48, color: AppColors.inactiveGrey),
                            ),
                          );
                        },
                      ),
                    ),
                  )
                else
                  Container(
                    height: 160,
                    decoration: BoxDecoration(
                      color: item.isLost ? AppColors.danger.withValues(alpha: 0.06) : AppColors.primarySurface,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            item.isLost ? Icons.search_rounded : Icons.inventory_2_rounded,
                            size: 48,
                            color: item.isLost ? AppColors.danger : AppColors.primary,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            item.isLost ? 'No photo provided for lost item' : 'No photo uploaded',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: AppSpacing.md),

                // Badges Row
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    // Type Badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: item.isLost ? AppColors.danger.withValues(alpha: 0.12) : AppColors.success.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
                      ),
                      child: Text(
                        item.isLost ? 'LOST' : 'FOUND',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: item.isLost ? AppColors.danger : AppColors.success,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),

                    // Status Badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: _getStatusColor(item.status).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
                      ),
                      child: Text(
                        item.status.displayName,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: _getStatusColor(item.status),
                        ),
                      ),
                    ),

                    if (item.isHoldingOffice)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primarySurface,
                          borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.business_center_rounded, size: 13, color: AppColors.primary),
                            SizedBox(width: 4),
                            Text(
                              'At the office',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.primary),
                            ),
                          ],
                        ),
                      ),
                    if (item.isFound && (item.serialNumber?.isNotEmpty ?? false))
                      SerialBadge(serialNumber: item.serialNumber),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // Title
                Text(
                  item.title,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textHeading,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),

                // Category & Location & Date
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWhite,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Column(
                    children: [
                      _buildDetailRow(Icons.category_outlined, 'Category', item.category),
                      const Divider(height: 16),
                      _buildDetailRow(Icons.place_outlined, 'Location', item.location),
                      const Divider(height: 16),
                      _buildDetailRow(Icons.event_outlined, 'Date & Time', dateFormat.format(item.incidentDateTime)),
                      if (item.userName != null && item.userName!.isNotEmpty) ...[
                        const Divider(height: 16),
                        _buildDetailRow(Icons.person_outline_rounded, 'Reported By', item.userName!),
                      ],
                      if (item.isFound) ...[
                        const Divider(height: 16),
                        _buildDetailRow(
                          Icons.qr_code_2_rounded,
                          'Serial No.',
                          (item.serialNumber?.trim().isNotEmpty ?? false)
                              ? item.serialNumber!
                              : 'Assigning...',
                        ),
                      ],
                      if (item.isFound) ...[
                        const Divider(height: 16),
                        _buildDetailRow(
                          item.isHoldingOffice ? Icons.business_center_rounded : Icons.person_pin_circle_outlined,
                          'Held By',
                          item.isHoldingOffice ? 'Lost & Found Office (Admin)' : (item.userName ?? 'Finder'),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Description Card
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
                        'Public Description',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textHeading,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        item.description,
                        style: const TextStyle(fontSize: 14, color: AppColors.textHeading, height: 1.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Status Lifecycle Stepper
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
                        'Resolution Flow',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textHeading,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      const Text(
                        'Status progression follows the verified recovery lifecycle:',
                        style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _buildFlowStepper(item.status, item.type),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Possible Matches Section for this item
                StreamBuilder<List<MatchModel>>(
                  stream: MatchingEngineService().streamMatchesForItem(item.id),
                  builder: (context, matchSnap) {
                    final itemMatches = matchSnap.data ?? [];
                    if (itemMatches.isEmpty) return const SizedBox.shrink();

                    return Container(
                      margin: const EdgeInsets.only(bottom: AppSpacing.md),
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: const Color(0xFF7048E8).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        border: Border.all(color: const Color(0xFF7048E8).withValues(alpha: 0.3)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.auto_awesome_rounded, color: Color(0xFF7048E8), size: 20),
                              const SizedBox(width: AppSpacing.sm),
                              Text(
                                '${itemMatches.length} Possible Match${itemMatches.length > 1 ? 'es' : ''} Found',
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Color(0xFF5F3DC4)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Always labeled "Possible match" — matches indicate similarity, never proof of ownership.',
                            style: TextStyle(fontSize: 11, color: Color(0xFF5F3DC4)),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          ...itemMatches.map((m) {
                            final otherTitle = item.isLost ? m.foundItemTitle : m.lostItemTitle;
                            final otherLoc = item.isLost ? m.foundItemLocation : m.lostItemLocation;

                            return Card(
                              elevation: 0,
                              margin: const EdgeInsets.only(bottom: 6),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                                side: const BorderSide(color: AppColors.borderLight),
                              ),
                              child: ListTile(
                                dense: true,
                                title: Text(otherTitle, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                subtitle: Text('$otherLoc • ${m.confidenceLabel}', style: const TextStyle(fontSize: 11)),
                                trailing: const Icon(Icons.chevron_right_rounded, size: 18),
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(builder: (_) => MatchDetailsScreen(match: m)),
                                  );
                                },
                              ),
                            );
                          }),
                        ],
                      ),
                    );
                  },
                ),

                // Private Details Card (PRIVACY ENFORCEMENT)
                if (isOwner) ...[
                  // Owner viewing their own private details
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
                              'Your Confidential Details',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryDark,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        const Text(
                          'These identifying details are kept strictly hidden from public listings. They are only used by the office to verify ownership.',
                          style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          item.privateDetails != null && item.privateDetails!.isNotEmpty
                              ? item.privateDetails!
                              : 'No private identifying details provided.',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textHeading,
                          ),
                        ),
                        if (item.category.trim().toLowerCase() == 'electronics' &&
                            item.lockScreenDetails != null &&
                            item.lockScreenDetails!.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.sm),
                          const Text(
                            'Lock Screen Wallpaper or Passcode Pattern:',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primaryDark),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.lockScreenDetails!,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textHeading,
                            ),
                          ),
                        ],
                        if (item.contactDetails != null && item.contactDetails!.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            'Private Contact: ${item.contactDetails}',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ],
                      ],
                    ),
                  ),
                ] else ...[
                  // Public user / Non-owner viewing: Privacy shield banner
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.lock_outline_rounded, color: AppColors.inactiveGrey, size: 20),
                        SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Private identifying details (scratches, lock codes, secret marks) are protected and hidden from public view.',
                            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),

                if (item.status == ItemStatus.verifiedAwaitingClaim) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0D9488).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      border: Border.all(color: const Color(0xFF0D9488).withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.verified_user_rounded, color: Color(0xFF0D9488), size: 20),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Verified — awaiting claim',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF0F766E)),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.verifiedHolderLabel,
                                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                if (item.isFound && item.turnoverStatus != null && (isOwner || isAdmin)) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0D9488).withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      border: Border.all(color: const Color(0xFF0D9488).withValues(alpha: 0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TurnoverProgressCard(status: item.turnoverStatus!),
                        const SizedBox(height: AppSpacing.sm),
                        if (item.turnoverStatus == TurnoverStatus.requested) ...[
                          Text(
                            isAdmin
                                ? 'The finder requested to turn this found item over to the office. Accept to allow the finder to bring the item, or decline.'
                                : 'Turnover requested. Waiting for the office admin to accept your request before you bring the item.',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
                          ),
                          if (isAdmin) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: _isUpdating ? null : () => _handleDeclineItemTurnover(item),
                                    child: const Text('Decline'),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0D9488)),
                                    onPressed: _isUpdating ? null : () => _handleAcceptItemTurnover(item),
                                    child: const Text('Accept Turnover'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ] else if (item.turnoverStatus == TurnoverStatus.accepted) ...[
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
                                        onPressed: _isUpdating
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
                                    onPressed: _isUpdating
                                        ? null
                                        : () => _pickTurnoverEvidence(ImageSource.camera),
                                    icon: const Icon(Icons.photo_camera_outlined, size: 18),
                                    label: const Text('Camera', overflow: TextOverflow.ellipsis),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: _isUpdating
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
                              onPressed: (_isUpdating || _turnoverEvidenceFile == null)
                                  ? null
                                  : () => _handleCompleteItemTurnover(item),
                              icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                              label: Text(
                                _isUpdating ? 'Completing Turnover...' : 'Complete turnover',
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0D9488),
                                minimumSize: const Size(double.infinity, 48),
                              ),
                            ),
                          ],
                        ] else if (item.turnoverStatus == TurnoverStatus.completed) ...[
                          const Text(
                            'Turnover completed. This item is now at the Lost & Found Office.',
                            style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
                          ),
                          if (item.turnoverEvidencePhotoUrl != null &&
                              item.turnoverEvidencePhotoUrl!.isNotEmpty) ...[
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
                                  url: item.turnoverEvidencePhotoUrl!,
                                  fit: BoxFit.cover,
                                  errorWidget: const Center(
                                    child: Icon(Icons.broken_image_rounded, color: AppColors.inactiveGrey),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ] else if (item.turnoverStatus == TurnoverStatus.declined) ...[
                          const Text(
                            'Turnover request declined by the office. You remain the holder of this item.',
                            style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                // Action Buttons
                if (isOwner || isAdmin) ...[
                  if (isOwner && item.canFinderEdit) ...[
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => PostItemScreen(editItem: item),
                          ),
                        );
                      },
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Edit Post'),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  if (item.isLost) ...[
                    // Lost item reports never advance to "Verified — awaiting claim".
                    // If a possible match exists, direct the owner to Matches to claim the found item.
                    StreamBuilder<List<MatchModel>>(
                      stream: MatchingEngineService().streamMatchesForItem(item.id),
                      builder: (context, matchSnap) {
                        final itemMatches = matchSnap.data ?? [];
                        final hasMatch = itemMatches.isNotEmpty || item.status == ItemStatus.possibleMatch;
                        if (!hasMatch || item.status == ItemStatus.closed || item.status == ItemStatus.returned) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: ElevatedButton.icon(
                            onPressed: () {
                              final topMatch = itemMatches.isNotEmpty ? itemMatches.first : null;
                              context.read<AppNavigationProvider>().setUserTabIndex(1);
                              Navigator.of(context).popUntil((route) => route.isFirst);
                              if (topMatch != null) {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => MatchDetailsScreen(match: topMatch),
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                            label: const Text('Go to Matches to submit a claim'),
                          ),
                        );
                      },
                    ),
                  ],
                ] else ...[
                  // Public visitor action
                  if (item.status == ItemStatus.returned || item.status == ItemStatus.closed)
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceVariant,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_rounded, color: AppColors.inactiveGrey),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              'This item has already been resolved (${item.status.displayName}).',
                              style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                            ),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    Builder(
                      builder: (context) {
                        Widget buildClaimButton() => ElevatedButton.icon(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => SubmitClaimScreen(item: item),
                                  ),
                                );
                              },
                              icon: Icon(item.isLost ? Icons.volunteer_activism_rounded : Icons.verified_outlined, size: 18),
                              label: Text(item.isLost ? 'I Found This Item (Contact / Claim)' : 'Claim This Item'),
                            );

                        if (currentUser == null) return buildClaimButton();

                        return StreamBuilder<List<ClaimModel>>(
                          stream: _firestoreService.streamClaims(claimantId: currentUser.id),
                          builder: (context, claimSnap) {
                            if (claimSnap.connectionState == ConnectionState.waiting && !claimSnap.hasData) {
                              return const Center(
                                child: Padding(
                                  padding: EdgeInsets.symmetric(vertical: 12),
                                  child: SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  ),
                                ),
                              );
                            }
                            final activeClaim = ClaimModel.activeClaimForItem(
                              claimSnap.data ?? const [],
                              item.id,
                            );
                            if (activeClaim != null) {
                              return ClaimStatusBanner(claim: activeClaim);
                            }
                            return buildClaimButton();
                          },
                        );
                      },
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    OutlinedButton.icon(
                      onPressed: () => _handleOpenChat(item),
                      icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                      label: Text(item.isLost ? 'Message Item Owner' : 'Message Finder'),
                    ),
                  ],
                ],
                const SizedBox(height: AppSpacing.xl),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.inactiveGrey),
        const SizedBox(width: AppSpacing.sm),
        Text(
          label,
          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        const Spacer(),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textHeading),
          ),
        ),
      ],
    );
  }

  Widget _buildFlowStepper(ItemStatus currentStatus, ItemType itemType) {
    final steps = ItemStatus.flowForType(itemType);
    final currentIdx = steps.indexOf(currentStatus);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: List.generate(steps.length, (idx) {
          final step = steps[idx];
          final isPast = currentIdx != -1 && idx < currentIdx;
          final isCurrent = currentIdx == idx;
          final color = isCurrent
              ? _getStatusColor(step)
              : isPast
                  ? AppColors.success
                  : AppColors.inactiveGrey.withValues(alpha: 0.4);

          return Row(
            children: [
              Column(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: isCurrent || isPast ? color : AppColors.surfaceVariant,
                      shape: BoxShape.circle,
                      border: Border.all(color: color, width: 2),
                    ),
                    child: Center(
                      child: isPast
                          ? const Icon(Icons.check, size: 14, color: AppColors.surfaceWhite)
                          : Text(
                              '${idx + 1}',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: isCurrent ? AppColors.surfaceWhite : AppColors.inactiveGrey,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    step.displayName,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                      color: isCurrent ? AppColors.textHeading : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              if (idx < steps.length - 1)
                Container(
                  width: 28,
                  height: 2,
                  margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
                  color: isPast ? AppColors.success : AppColors.borderLight,
                ),
            ],
          );
        }),
      ),
    );
  }
}
