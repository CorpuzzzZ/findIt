import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../models/item_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../items/item_details_screen.dart';
import '../post/post_item_screen.dart';
import '../../widgets/app_image.dart';

class MyPostsScreen extends StatefulWidget {
  const MyPostsScreen({super.key});

  @override
  State<MyPostsScreen> createState() => _MyPostsScreenState();
}

class _MyPostsScreenState extends State<MyPostsScreen> with SingleTickerProviderStateMixin {
  final FirestoreService _firestoreService = FirestoreService();
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Color _getStatusColor(ItemStatus status) {
    switch (status) {
      case ItemStatus.reported:
        return AppColors.primary;
      case ItemStatus.possibleMatch:
        return const Color(0xFF7048E8);
      case ItemStatus.verifiedAwaitingClaim:
        return const Color(0xFF0D9488);
      case ItemStatus.claimed:
        return AppColors.warning;
      case ItemStatus.verified:
        return const Color(0xFF1098AD);
      case ItemStatus.returned:
        return AppColors.success;
      case ItemStatus.closed:
        return AppColors.inactiveGrey;
      case ItemStatus.flagged:
        return AppColors.danger;
    }
  }

  Future<void> _handleVerifyFoundItem(ItemModel item, String userId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
        title: const Text('Verify Found Item', style: TextStyle(fontWeight: FontWeight.w700)),
        content: Text(
          'Confirm that "${item.title}" is physically with you and matches its post? It will appear in the "Ready to claim" tab for its owner.',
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
            child: const Text('Confirm & Verify'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _firestoreService.verifyFoundItem(
        item.id,
        verifiedByRole: 'finder',
        verifiedById: userId,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Item verified — now listed in Ready to claim'),
            backgroundColor: Color(0xFF0D9488),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to verify item: $e'), backgroundColor: AppColors.danger),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;

    if (user == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('My Posts')),
        body: const Center(child: Text('Please log in to view your posts.')),
      );
    }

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
          'My Posts',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textHeading),
        ),
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.inactiveGrey,
          indicatorColor: AppColors.primary,
          indicatorWeight: 2.5,
          tabs: const [
            Tab(text: 'All Posts'),
            Tab(text: 'Lost Items'),
            Tab(text: 'Found Items'),
          ],
        ),
      ),
      body: StreamBuilder<List<ItemModel>>(
        stream: _firestoreService.streamUserOwnItems(user.id),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Text('Error loading posts: ${snapshot.error}', style: const TextStyle(color: AppColors.danger)),
              ),
            );
          }

          final allMyPosts = snapshot.data ?? [];
          final lostPosts = allMyPosts.where((item) => item.isLost).toList();
          final foundPosts = allMyPosts.where((item) => item.isFound).toList();

          return TabBarView(
            controller: _tabController,
            children: [
              _buildPostsList(allMyPosts, 'You have not reported any lost or found items yet.'),
              _buildPostsList(lostPosts, 'You have not reported any lost items.'),
              _buildPostsList(foundPosts, 'You have not reported any found items.'),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const PostItemScreen()),
          );
        },
        icon: const Icon(Icons.add_rounded, color: AppColors.surfaceWhite),
        label: const Text('New Report', style: TextStyle(color: AppColors.surfaceWhite, fontWeight: FontWeight.w700)),
      ),
    );
  }

  Widget _buildPostsList(List<ItemModel> items, String emptyMessage) {
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppColors.primarySurface,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.assignment_outlined, size: 32, color: AppColors.primary),
              ),
              const SizedBox(height: AppSpacing.md),
              const Text(
                'No Posts Found',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textHeading),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                emptyMessage,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      );
    }

    final dateFormat = DateFormat('MMM dd, yyyy');

    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, idx) {
        final item = items[idx];
        final statusColor = _getStatusColor(item.status);

        return Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            side: const BorderSide(color: AppColors.borderLight),
          ),
          child: InkWell(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ItemDetailsScreen(
                    itemId: item.id,
                    initialItem: item,
                  ),
                ),
              );
            },
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Thumbnail
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                        child: Container(
                          width: 60,
                          height: 60,
                          color: item.isLost
                              ? AppColors.danger.withValues(alpha: 0.08)
                              : AppColors.primarySurface,
                          child: item.photoUrls.isNotEmpty
                              ? AppImage(
                                  url: item.photoUrls.first,
                                  fit: BoxFit.cover,
                                  errorWidget: Icon(
                                    item.isLost ? Icons.search_rounded : Icons.inventory_2_rounded,
                                    color: item.isLost ? AppColors.danger : AppColors.primary,
                                  ),
                                )
                              : Icon(
                                  item.isLost ? Icons.search_rounded : Icons.inventory_2_rounded,
                                  color: item.isLost ? AppColors.danger : AppColors.primary,
                                ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),

                      // Content
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: item.isLost
                                        ? AppColors.danger.withValues(alpha: 0.1)
                                        : AppColors.success.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    item.isLost ? 'LOST' : 'FOUND',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      color: item.isLost ? AppColors.danger : AppColors.success,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: statusColor.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    item.status.displayName,
                                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: statusColor),
                                  ),
                                ),
                                if (item.isFound && item.isHoldingOffice)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.primarySurface,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.business_center_rounded, size: 10, color: AppColors.primary),
                                        SizedBox(width: 3),
                                        Text(
                                          'At the office',
                                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.primary),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${item.location} • ${dateFormat.format(item.incidentDateTime)}',
                              style: const TextStyle(fontSize: 11, color: AppColors.inactiveGrey),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: AppColors.inactiveGrey),
                    ],
                  ),
                  if (item.privateDetails != null && item.privateDetails!.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceVariant,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.lock_outline_rounded, size: 12, color: AppColors.inactiveGrey),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Private details: ${item.privateDetails}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (item.isFound &&
                          !item.isFlagged &&
                          (item.status == ItemStatus.reported || item.status == ItemStatus.possibleMatch))
                        ElevatedButton.icon(
                          onPressed: () => _handleVerifyFoundItem(item, item.userId),
                          icon: const Icon(Icons.verified_user_outlined, size: 15),
                          label: const Text('Verify Item', style: TextStyle(fontSize: 12)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0D9488),
                            minimumSize: const Size(0, 34),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                        ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => PostItemScreen(editItem: item),
                            ),
                          );
                          if (mounted) setState(() {});
                        },
                        icon: const Icon(Icons.edit_outlined, size: 14),
                        label: const Text('Edit Post', style: TextStyle(fontSize: 12)),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
