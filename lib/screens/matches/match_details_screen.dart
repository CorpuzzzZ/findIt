import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../models/match_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/firestore_service.dart';
import '../../services/matching_engine_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../claims/submit_claim_screen.dart';
import '../chat/chat_screen.dart';
import '../items/item_details_screen.dart';
import '../../widgets/app_image.dart';

class MatchDetailsScreen extends StatefulWidget {
  final MatchModel match;

  const MatchDetailsScreen({
    super.key,
    required this.match,
  });

  @override
  State<MatchDetailsScreen> createState() => _MatchDetailsScreenState();
}

class _MatchDetailsScreenState extends State<MatchDetailsScreen> {
  final MatchingEngineService _matchingService = MatchingEngineService();
  final FirestoreService _firestoreService = FirestoreService();
  bool _isDismissing = false;
  bool _isClaiming = false;

  Future<void> _handleClaimItem() async {
    setState(() => _isClaiming = true);
    try {
      final foundItem = await _firestoreService.getItemById(widget.match.foundItemId);
      if (!mounted) return;
      if (foundItem == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Found item is no longer available.')),
        );
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SubmitClaimScreen(item: foundItem),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading item details: $e')),
      );
    } finally {
      if (mounted) setState(() => _isClaiming = false);
    }
  }

  Future<void> _handleOpenChat(bool isLostUser) async {
    final currentUser = context.read<AuthProvider>().currentUser;
    if (currentUser == null) return;

    final otherUserId = isLostUser ? widget.match.foundUserId : widget.match.lostUserId;
    if (otherUserId.isEmpty || otherUserId == currentUser.id) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final otherUser = await _firestoreService.getUserById(otherUserId);
      final otherName = otherUser?.fullName ?? (isLostUser ? 'Item Finder' : 'Item Owner');

      final conversation = await _firestoreService.getOrCreateConversation(
        currentUserId: currentUser.id,
        currentUserName: currentUser.fullName,
        otherUserId: otherUserId,
        otherUserName: otherName,
        itemId: isLostUser ? widget.match.foundItemId : widget.match.lostItemId,
        itemTitle: isLostUser ? widget.match.foundItemTitle : widget.match.lostItemTitle,
        itemPhoto: isLostUser ? widget.match.foundItemPhoto : widget.match.lostItemPhoto,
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

  Future<void> _handleDismiss(bool isLostUser) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
        title: const Text('Dismiss Possible Match', style: TextStyle(fontWeight: FontWeight.w700)),
        content: const Text(
          'Are you sure you want to dismiss this match? It will no longer appear in your active matches list.',
          style: TextStyle(fontSize: 14, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.inactiveGrey,
              minimumSize: const Size(0, 40),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Dismiss'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isDismissing = true);
    try {
      await _matchingService.dismissMatch(widget.match.id, isLostUser: isLostUser);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Possible match dismissed')),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to dismiss match: $e'), backgroundColor: AppColors.danger),
        );
        setState(() => _isDismissing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = context.watch<AuthProvider>().currentUser;
    final isLostUser = currentUser?.id == widget.match.lostUserId;
    final dateFormat = DateFormat('MMM dd, yyyy • h:mm a');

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
          'Possible Match Details',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textHeading),
        ),
        centerTitle: true,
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
            // Mandatory Disclaimer Banner
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded, color: Color(0xFFD97706), size: 22),
                  SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Possible Match (Unverified)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF92400E),
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'This comparison is automatically generated based on common keywords, category, location, and dates. It is NEVER confirmed proof of ownership. Claimants must submit confidential verification details to prove ownership before handover.',
                          style: TextStyle(fontSize: 11, color: Color(0xFF78350F), height: 1.4),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Confidence Score Header Card
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.surfaceWhite,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: AppColors.primarySurface,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.auto_awesome_rounded, color: AppColors.primary, size: 28),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.match.confidenceLabel,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Rule-based correlation between community reports',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Side-by-Side Comparison
            const Text(
              'Side-by-Side Comparison',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textHeading),
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Left Column: Lost Item
                Expanded(
                  child: _buildItemColumn(
                    isLost: true,
                    title: widget.match.lostItemTitle,
                    category: widget.match.lostItemCategory,
                    location: widget.match.lostItemLocation,
                    date: dateFormat.format(widget.match.lostIncidentDate),
                    photoUrl: widget.match.lostItemPhoto,
                    itemId: widget.match.lostItemId,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                // Right Column: Found Item
                Expanded(
                  child: _buildItemColumn(
                    isLost: false,
                    title: widget.match.foundItemTitle,
                    category: widget.match.foundItemCategory,
                    location: widget.match.foundItemLocation,
                    date: dateFormat.format(widget.match.foundIncidentDate),
                    photoUrl: widget.match.foundItemPhoto,
                    itemId: widget.match.foundItemId,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),

            // Match Reasons Breakdown Card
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
                      Icon(Icons.rule_folder_outlined, color: AppColors.primary, size: 20),
                      SizedBox(width: AppSpacing.sm),
                      Text(
                        'Why this was matched',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ...widget.match.matchReasons.map((reason) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.check_circle_outline_rounded, color: AppColors.success, size: 16),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              reason,
                              style: const TextStyle(fontSize: 13, color: AppColors.textHeading),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Actions
            if (isLostUser) ...[
              ElevatedButton.icon(
                onPressed: _isClaiming ? null : _handleClaimItem,
                icon: _isClaiming
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.verified_outlined, size: 18),
                label: Text(_isClaiming ? 'Loading Item...' : 'Claim This Item (Verify Ownership)'),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],

            OutlinedButton.icon(
              onPressed: () => _handleOpenChat(isLostUser),
              icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
              label: Text(isLostUser ? 'Message Finder' : 'Message Owner'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 46),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),

            OutlinedButton.icon(
              onPressed: _isDismissing ? null : () => _handleDismiss(isLostUser),
              icon: const Icon(Icons.close_rounded, size: 18),
              label: const Text('Not a Match (Dismiss)'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 46),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }

  Widget _buildItemColumn({
    required bool isLost,
    required String title,
    required String category,
    required String location,
    required String date,
    required String? photoUrl,
    required String itemId,
  }) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(
          color: isLost ? AppColors.danger.withValues(alpha: 0.3) : AppColors.success.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Tag
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: isLost ? AppColors.danger.withValues(alpha: 0.1) : AppColors.success.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              isLost ? 'LOST REPORT' : 'FOUND REPORT',
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w800,
                color: isLost ? AppColors.danger : AppColors.success,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),

          // Photo or placeholder
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            child: Container(
              height: 100,
              width: double.infinity,
              color: isLost ? AppColors.danger.withValues(alpha: 0.06) : AppColors.primarySurface,
              child: photoUrl != null && photoUrl.isNotEmpty
                  ? AppImage(
                      url: photoUrl,
                      fit: BoxFit.cover,
                      errorWidget: Icon(
                        isLost ? Icons.search_rounded : Icons.inventory_2_rounded,
                        color: isLost ? AppColors.danger : AppColors.primary,
                        size: 32,
                      ),
                    )
                  : Icon(
                      isLost ? Icons.search_rounded : Icons.inventory_2_rounded,
                      color: isLost ? AppColors.danger : AppColors.primary,
                      size: 32,
                    ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),

          // Title
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textHeading),
          ),
          const SizedBox(height: 4),

          // Category
          Text(
            category,
            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 4),

          // Location
          Row(
            children: [
              const Icon(Icons.place_outlined, size: 12, color: AppColors.inactiveGrey),
              const SizedBox(width: 2),
              Expanded(
                child: Text(
                  location,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: AppColors.inactiveGrey),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),

          // Date
          Text(
            date,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, color: AppColors.inactiveGrey),
          ),
          const SizedBox(height: AppSpacing.sm),

          // View Full Post Link
          InkWell(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ItemDetailsScreen(itemId: itemId),
                ),
              );
            },
            child: const Text(
              'View full post ➔',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
