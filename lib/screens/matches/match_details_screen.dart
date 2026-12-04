import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../models/claim_model.dart';
import '../../models/match_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/firestore_service.dart';
import '../../services/matching_engine_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../claims/submit_claim_screen.dart';
import '../chat/chat_screen.dart';
import '../items/item_details_screen.dart';
import '../../widgets/admin/admin_design_tokens.dart';
import '../../widgets/app_image.dart';
import '../../widgets/async_state_view.dart';
import '../../widgets/claim_status_banner.dart';
import '../../widgets/serial_badge.dart';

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
  String? _claimsStreamUserId;
  Stream<List<ClaimModel>>? _userClaimsStream;

  Stream<List<ClaimModel>> _getUserClaimsStream(String userId) {
    if (_claimsStreamUserId != userId || _userClaimsStream == null) {
      _claimsStreamUserId = userId;
      _userClaimsStream = _firestoreService.streamClaims(claimantId: userId);
    }
    return _userClaimsStream!;
  }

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
        SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Unable to load item details. Please try again.'))),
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
            contextItemId: isLostUser ? widget.match.foundItemId : widget.match.lostItemId,
            contextItemTitle: isLostUser ? widget.match.foundItemTitle : widget.match.lostItemTitle,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Unable to open chat. Please try again.'))),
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
          SnackBar(
            content: Text(friendlyErrorMessage(e, fallback: 'Unable to dismiss match. Please try again.')),
            backgroundColor: AppColors.danger,
          ),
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
      backgroundColor: AdminTokens.canvas,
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: AppColors.primarySurface,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            '${widget.match.confidenceScore}%',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${widget.match.confidenceScore}% Match',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textHeading,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.warning.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'Possible match (Unverified)',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF92400E),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const Divider(height: 1),
                  const SizedBox(height: AppSpacing.sm),
                  const Text(
                    'Similarity Breakdown',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textHeading,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _buildSimilarityBreakdown(),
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
                    serialNumber: widget.match.foundItemSerialNumber,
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
                    final lower = reason.toLowerCase();
                    IconData icon = Icons.check_circle_outline_rounded;
                    Color color = AppColors.success;
                    if (lower.contains('photo') || lower.contains('visual') || lower.contains('image')) {
                      icon = Icons.photo_camera_outlined;
                      color = AppColors.primary;
                    } else if (lower.contains('keyword') || lower.contains('title') || lower.contains('description') || lower.contains('overlap')) {
                      icon = Icons.text_snippet_outlined;
                      color = const Color(0xFF0284C7);
                    } else if (lower.contains('category')) {
                      icon = Icons.category_outlined;
                      color = const Color(0xFF7048E8);
                    } else if (lower.contains('location')) {
                      icon = Icons.place_outlined;
                      color = const Color(0xFFD97706);
                    } else if (lower.contains('date') || lower.contains('hour') || lower.contains('day')) {
                      icon = Icons.calendar_today_outlined;
                      color = const Color(0xFF059669);
                    }
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(icon, color: color, size: 16),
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
            if (isLostUser && currentUser != null) ...[
              StreamBuilder<List<ClaimModel>>(
                stream: _getUserClaimsStream(currentUser.id),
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
                  if (claimSnap.hasError) {
                    return Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.danger.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        border: Border.all(color: AppColors.danger.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        'Unable to check existing claim status: ${claimSnap.error}',
                        style: const TextStyle(fontSize: 13, color: AppColors.danger),
                      ),
                    );
                  }
                  final activeClaim = ClaimModel.activeClaimForItem(
                    claimSnap.data ?? const [],
                    widget.match.foundItemId,
                  );
                  if (activeClaim != null) {
                    return ClaimStatusBanner(claim: activeClaim);
                  }
                  return ElevatedButton.icon(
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
                  );
                },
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
    String? serialNumber,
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
          if (!isLost && serialNumber != null && serialNumber.isNotEmpty) ...[
            const SizedBox(height: 4),
            SerialBadge(serialNumber: serialNumber, compact: true),
          ],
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

  Widget _buildSimilarityBreakdown() {
    final reasons = widget.match.matchReasons;
    final visualReasons = reasons.where((r) {
      final lower = r.toLowerCase();
      return lower.contains('photo') || lower.contains('visual') || lower.contains('image');
    }).toList();

    final textReasons = reasons.where((r) {
      final lower = r.toLowerCase();
      return lower.contains('keyword') || lower.contains('title') || lower.contains('description') || lower.contains('overlap');
    }).toList();

    final categoryReasons = reasons.where((r) {
      final lower = r.toLowerCase();
      return lower.contains('category');
    }).toList();

    final hasBothPhotos = widget.match.lostItemPhoto != null && widget.match.foundItemPhoto != null;

    return Column(
      children: [
        _buildBreakdownRow(
          icon: Icons.photo_library_outlined,
          title: 'Visual / Photo Similarity',
          subtitle: visualReasons.isNotEmpty
              ? visualReasons.first
              : (hasBothPhotos ? 'Photos could not be visually compared' : 'No photo uploaded on one/both items'),
          isMatched: visualReasons.isNotEmpty && !visualReasons.first.toLowerCase().contains('mismatch'),
          matchedColor: AppColors.primary,
        ),
        const SizedBox(height: 6),
        _buildBreakdownRow(
          icon: Icons.description_outlined,
          title: 'Description & Keywords',
          subtitle: textReasons.isNotEmpty
              ? textReasons.first
              : 'Keyword vector & bigram overlap analysis',
          isMatched: textReasons.isNotEmpty,
          matchedColor: AppColors.success,
        ),
        if (categoryReasons.isNotEmpty) ...[
          const SizedBox(height: 6),
          _buildBreakdownRow(
            icon: Icons.category_outlined,
            title: 'Category Alignment',
            subtitle: categoryReasons.first,
            isMatched: true,
            matchedColor: const Color(0xFF7048E8),
          ),
        ],
      ],
    );
  }

  Widget _buildBreakdownRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool isMatched,
    required Color matchedColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isMatched ? matchedColor.withValues(alpha: 0.06) : AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(
          color: isMatched ? matchedColor.withValues(alpha: 0.25) : AppColors.borderLight,
        ),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: isMatched ? matchedColor : AppColors.inactiveGrey),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: isMatched ? AppColors.textHeading : AppColors.textSecondary,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Icon(
            isMatched ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
            size: 16,
            color: isMatched ? matchedColor : AppColors.inactiveGrey,
          ),
        ],
      ),
    );
  }
}
