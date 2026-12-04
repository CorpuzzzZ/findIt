import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/claim_model.dart';
import '../../models/item_model.dart';
import '../../models/match_model.dart';
import '../../providers/app_navigation_provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/firestore_service.dart';
import '../../services/matching_engine_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../items/item_details_screen.dart';
import '../post/post_item_screen.dart';
import '../../widgets/admin/admin_design_tokens.dart';
import '../../widgets/admin/admin_tactile.dart';
import '../../widgets/app_image.dart';

class UserHomePlaceholder extends StatefulWidget {
  const UserHomePlaceholder({super.key});

  /// Home feed shows only open posts made by other users.
  static bool shouldShowInHomeFeed(ItemModel item, String? currentUserId) {
    if (item.isFinished) return false;
    if (currentUserId != null &&
        currentUserId.isNotEmpty &&
        item.userId == currentUserId) {
      return false;
    }
    return true;
  }

  @override
  State<UserHomePlaceholder> createState() => _UserHomePlaceholderState();
}

class _UserHomePlaceholderState extends State<UserHomePlaceholder> {
  final FirestoreService _firestoreService = FirestoreService();
  final TextEditingController _searchController = TextEditingController();

  String _searchQuery = '';
  ItemType? _selectedType; // null = All, ItemType.lost, ItemType.found
  String _selectedCategory = 'All';
  String _selectedLocation = 'All';
  String _selectedDateFilter = 'All Time'; // 'All Time', 'Today', 'Past 7 Days', 'Past 30 Days'

  static const List<String> categories = [
    'All',
    'Electronics',
    'Wallets & Bags',
    'Cards & IDs',
    'Keys',
    'Books & Stationery',
    'Clothing',
    'Accessories',
    'Other',
  ];

  static const List<String> locations = [
    'All',
    'Library',
    'Canteen',
    'Gym',
    'Registrar',
  ];

  static const List<String> dateFilters = [
    'All Time',
    'Today',
    'Past 7 Days',
    'Past 30 Days',
  ];

  @override
  void dispose() {
    _searchController.dispose();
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

  int get _activeFilterCount {
    int count = 0;
    if (_selectedType != null) count++;
    if (_selectedCategory != 'All') count++;
    if (_selectedLocation != 'All') count++;
    if (_selectedDateFilter != 'All Time') count++;
    return count;
  }

  void _resetFilters() {
    setState(() {
      _selectedType = null;
      _selectedCategory = 'All';
      _selectedLocation = 'All';
      _selectedDateFilter = 'All Time';
      _searchController.clear();
      _searchQuery = '';
    });
  }

  List<ItemModel> _filterItems(List<ItemModel> items, {String? currentUserId}) {
    final now = DateTime.now();

    return items.where((item) {
      // Home feed shows only open posts from other users
      if (!UserHomePlaceholder.shouldShowInHomeFeed(item, currentUserId)) {
        return false;
      }
      // Type filter
      if (_selectedType != null && item.type != _selectedType) {
        return false;
      }
      // Category filter
      if (_selectedCategory != 'All') {
        if (_selectedCategory == 'Other') {
          const standardCategories = [
            'electronics',
            'wallets & bags',
            'cards & ids',
            'keys',
            'books & stationery',
            'clothing',
            'accessories',
          ];
          final catLower = item.category.toLowerCase();
          if (catLower != 'other' && standardCategories.contains(catLower)) {
            return false;
          }
        } else if (item.category.toLowerCase() != _selectedCategory.toLowerCase()) {
          return false;
        }
      }
      // Location filter
      if (_selectedLocation != 'All' && !item.location.toLowerCase().contains(_selectedLocation.toLowerCase())) {
        return false;
      }
      // Date filter (UC-05)
      if (_selectedDateFilter == 'Today') {
        final sameDay = item.incidentDateTime.year == now.year &&
            item.incidentDateTime.month == now.month &&
            item.incidentDateTime.day == now.day;
        if (!sameDay) return false;
      } else if (_selectedDateFilter == 'Past 7 Days') {
        if (now.difference(item.incidentDateTime).inDays > 7) return false;
      } else if (_selectedDateFilter == 'Past 30 Days') {
        if (now.difference(item.incidentDateTime).inDays > 30) return false;
      }
      // Search query filter (UC-05 keywords across title, description, location, category, serial)
      if (_searchQuery.isNotEmpty) {
        final query = _searchQuery.toLowerCase();
        final matchesTitle = item.title.toLowerCase().contains(query);
        final matchesDesc = item.description.toLowerCase().contains(query);
        final matchesLoc = item.location.toLowerCase().contains(query);
        final matchesCat = item.category.toLowerCase().contains(query);
        final matchesSerial = (item.serialNumber ?? '').toLowerCase().contains(query);
        if (!matchesTitle && !matchesDesc && !matchesLoc && !matchesCat && !matchesSerial) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  void _showFilterBottomSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusLg)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Filter Items',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                        ),
                        TextButton(
                          onPressed: () {
                            _resetFilters();
                            Navigator.of(ctx).pop();
                          },
                          child: const Text('Reset All'),
                        ),
                      ],
                    ),
                    const Divider(),
                    const SizedBox(height: AppSpacing.sm),

                    // Item Type
                    const Text('Item Type', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('All Items'),
                          selected: _selectedType == null,
                          onSelected: (_) {
                            setState(() => _selectedType = null);
                            setSheetState(() {});
                          },
                        ),
                        ChoiceChip(
                          label: const Text('Lost Items'),
                          selected: _selectedType == ItemType.lost,
                          onSelected: (_) {
                            setState(() => _selectedType = ItemType.lost);
                            setSheetState(() {});
                          },
                        ),
                        ChoiceChip(
                          label: const Text('Found Items'),
                          selected: _selectedType == ItemType.found,
                          onSelected: (_) {
                            setState(() => _selectedType = ItemType.found);
                            setSheetState(() {});
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Category
                    const Text('Category', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: categories.map((cat) {
                        return ChoiceChip(
                          label: Text(cat),
                          selected: _selectedCategory == cat,
                          onSelected: (_) {
                            setState(() => _selectedCategory = cat);
                            setSheetState(() {});
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Date Range
                    const Text('Date Reported / Incident', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: 8,
                      children: dateFilters.map((df) {
                        return ChoiceChip(
                          label: Text(df),
                          selected: _selectedDateFilter == df,
                          onSelected: (_) {
                            setState(() => _selectedDateFilter = df);
                            setSheetState(() {});
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Location
                    const Text('Location', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: 8,
                      children: locations.map((loc) {
                        return ChoiceChip(
                          label: Text(loc == 'All' ? 'All Locations' : loc),
                          selected: _selectedLocation == loc,
                          onSelected: (_) {
                            setState(() => _selectedLocation = loc);
                            setSheetState(() {});
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    ElevatedButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('Apply Filters'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildOwnerHighlightBanner(String? userId) {
    if (userId == null || userId.isEmpty) return const SizedBox.shrink();
    return StreamBuilder<List<ClaimModel>>(
      stream: _firestoreService.streamClaims(claimantId: userId),
      builder: (context, claimsSnap) {
        final readyCount = (claimsSnap.data ?? const <ClaimModel>[])
            .where((c) => c.status == ClaimStatus.verified && c.returnedAt == null)
            .length;
        return StreamBuilder<List<MatchModel>>(
          stream: MatchingEngineService().streamMatchesForUser(userId),
          builder: (context, matchSnap) {
            final matchCount = (matchSnap.data ?? const <MatchModel>[])
                .where((m) => m.lostUserId == userId)
                .length;
            if (readyCount == 0 && matchCount == 0) {
              return const SizedBox.shrink();
            }
            final isReady = readyCount > 0;
            final accent = isReady ? AdminTokens.success : AdminTokens.primary;
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: AdminTactile(
                onTap: () {
                  try {
                    context.read<AppNavigationProvider>().setUserTabIndex(1);
                  } catch (_) {}
                },
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: accent.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: accent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          isReady ? Icons.verified_rounded : Icons.auto_awesome_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isReady
                                  ? '$readyCount item${readyCount == 1 ? '' : 's'} ready to claim!'
                                  : '$matchCount possible match${matchCount == 1 ? '' : 'es'} found',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: accent,
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Tap to view in Matches and coordinate handover',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AdminTokens.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: accent),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = context.watch<AuthProvider>().currentUser?.id;
    return Container(
      color: AdminTokens.canvas,
      child: Column(
      children: [
        // Top Filter & Search Section (UC-05)
        Container(
          color: AppColors.surfaceWhite,
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Search Field with Filter Action Button
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (v) => setState(() => _searchQuery = v),
                      decoration: InputDecoration(
                        hintText: 'Search by keyword, brand, location...',
                        prefixIcon: const Icon(Icons.search_rounded, color: AppColors.inactiveGrey),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear_rounded, size: 20),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  // Filter Button with Badge
                  Stack(
                    children: [
                      IconButton.filledTonal(
                        onPressed: _showFilterBottomSheet,
                        icon: const Icon(Icons.tune_rounded, size: 20),
                        tooltip: 'Filter options',
                      ),
                      if (_activeFilterCount > 0)
                        Positioned(
                          top: 4,
                          right: 4,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '$_activeFilterCount',
                              style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),

              // Type Filters: All Items, Lost, Found (single visible filter row)
              Row(
                children: [
                  _buildTypeTab('All Items', null),
                  const SizedBox(width: 8),
                  _buildTypeTab('Lost', ItemType.lost),
                  const SizedBox(width: 8),
                  _buildTypeTab('Found', ItemType.found),
                  if (_activeFilterCount > 0) ...[
                    const Spacer(),
                    GestureDetector(
                      onTap: _resetFilters,
                      child: const Text(
                        'Clear all',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AdminTokens.primary),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: AdminTokens.border),
        _buildOwnerHighlightBanner(currentUserId),

        // Real-Time Feed
        Expanded(
          child: StreamBuilder<List<ItemModel>>(
            stream: _firestoreService.streamItems(
              type: _selectedType,
              category: _selectedCategory == 'All' ? null : _selectedCategory,
              excludeFlagged: true,
            ),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Text(
                      'Error loading items:\n${snapshot.error}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.danger),
                    ),
                  ),
                );
              }

              final currentUserId = context.watch<AuthProvider>().currentUser?.id;
              final allItems = snapshot.data ?? [];
              final filteredItems = _filterItems(allItems, currentUserId: currentUserId);

              if (filteredItems.isEmpty) {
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
                          child: const Icon(Icons.inventory_2_outlined, size: 34, color: AppColors.primary),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          _searchQuery.isNotEmpty || _activeFilterCount > 0
                              ? 'No matching items found'
                              : 'No items reported yet',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          _searchQuery.isNotEmpty || _activeFilterCount > 0
                              ? 'Try adjusting your search keywords, location, date, or category filters.'
                              : 'Be the first to report a lost or found item in the community.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        if (_activeFilterCount > 0)
                          OutlinedButton.icon(
                            onPressed: _resetFilters,
                            icon: const Icon(Icons.clear_all_rounded, size: 18),
                            label: const Text('Reset All Filters'),
                          )
                        else
                          ElevatedButton.icon(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => const PostItemScreen()),
                              );
                            },
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('Report an Item'),
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(160, 42),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              }

              return RefreshIndicator(
                color: AdminTokens.primary,
                onRefresh: () async => setState(() {}),
                child: GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.56,
                  ),
                  itemCount: filteredItems.length,
                  itemBuilder: (context, index) {
                    final item = filteredItems[index];
                    return _ItemFeedCard(
                      item: item,
                      statusColor: _getStatusColor(item.status),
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
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    ),
    );
  }

  Widget _buildTypeTab(String label, ItemType? type) {
    final isSelected = _selectedType == type;
    final color = type == ItemType.lost
        ? AppColors.danger
        : type == ItemType.found
            ? AppColors.success
            : AppColors.primary;

    return GestureDetector(
      onTap: () => setState(() => _selectedType = type),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? color : AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? AppColors.surfaceWhite : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _ItemFeedCard extends StatelessWidget {
  final ItemModel item;
  final Color statusColor;
  final VoidCallback onTap;

  const _ItemFeedCard({
    required this.item,
    required this.statusColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('MMM dd, yyyy');
    final isPossibleMatch = item.status == ItemStatus.possibleMatch;

    return AdminTactile(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AdminTokens.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AdminTokens.border),
          boxShadow: [
            BoxShadow(
              color: AdminTokens.textPrimary.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Dominant Photo at fixed aspect ratio with LOST/FOUND chip on top corner
            AspectRatio(
              aspectRatio: 1.05,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    color: item.isLost
                        ? AdminTokens.dangerTint.withValues(alpha: 0.45)
                        : AdminTokens.primaryTint,
                    child: item.photoUrls.isNotEmpty
                        ? AppImage(
                            url: item.photoUrls.first,
                            fit: BoxFit.cover,
                            errorWidget: Icon(
                              item.isLost
                                  ? Icons.search_rounded
                                  : Icons.inventory_2_outlined,
                              color: item.isLost
                                  ? AdminTokens.danger
                                  : AdminTokens.primary,
                              size: 36,
                            ),
                          )
                        : Icon(
                            item.isLost
                                ? Icons.search_rounded
                                : Icons.inventory_2_outlined,
                            color: item.isLost
                                ? AdminTokens.danger
                                : AdminTokens.primary,
                            size: 36,
                          ),
                  ),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: item.isLost
                            ? AdminTokens.danger
                            : AdminTokens.success,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        item.isLost ? 'LOST' : 'FOUND',
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ),
                  if (item.isHoldingOffice)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: AdminTokens.surface.withValues(alpha: 0.92),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.business_center_rounded,
                          size: 13,
                          color: AdminTokens.primary,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Card Details: Title -> Category & Location -> Date -> Badges
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 9, 10, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AdminTokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${item.category} • ${item.location}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AdminTokens.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      dateFormat.format(item.incidentDateTime),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: AdminTokens.textMuted,
                      ),
                    ),
                    const Spacer(),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        if (isPossibleMatch)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AdminTokens.purpleTint,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: const Text(
                              'Possible match',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: AdminTokens.purple,
                              ),
                            ),
                          ),
                        if (item.matchedCount > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AdminTokens.purpleTint,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.auto_awesome_rounded,
                                  size: 9.5,
                                  color: AdminTokens.purple,
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  '${item.matchedCount} match${item.matchedCount > 1 ? 'es' : ''}',
                                  style: const TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    color: AdminTokens.purple,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
