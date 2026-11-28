import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/item_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../items/item_details_screen.dart';
import '../post/post_item_screen.dart';
import '../../widgets/app_image.dart';
import '../../widgets/serial_badge.dart';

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
              child: Padding(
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

  @override
  Widget build(BuildContext context) {
    return Column(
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

              // Type Filters: All, Lost, Found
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
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.primary),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: AppSpacing.sm),

              // Categories Horizontal Scroll
              SizedBox(
                height: 32,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: categories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (context, idx) {
                    final cat = categories[idx];
                    final isSelected = _selectedCategory == cat;
                    return GestureDetector(
                      onTap: () => setState(() => _selectedCategory = cat),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: isSelected ? AppColors.primary : AppColors.surfaceVariant,
                          borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
                        ),
                        child: Text(
                          cat,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: isSelected ? AppColors.surfaceWhite : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.xs),

              // Location & Date Filter Chips
              SizedBox(
                height: 28,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    // Date Filter Pill
                    PopupMenuButton<String>(
                      onSelected: (val) => setState(() => _selectedDateFilter = val),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
                      itemBuilder: (ctx) => dateFilters.map((df) {
                        return PopupMenuItem(value: df, child: Text(df));
                      }).toList(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: _selectedDateFilter != 'All Time' ? AppColors.primarySurface : Colors.transparent,
                          borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
                          border: Border.all(
                            color: _selectedDateFilter != 'All Time' ? AppColors.primary : AppColors.borderLight,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.calendar_today_outlined,
                              size: 11,
                              color: _selectedDateFilter != 'All Time' ? AppColors.primary : AppColors.inactiveGrey,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _selectedDateFilter,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: _selectedDateFilter != 'All Time' ? FontWeight.w700 : FontWeight.w500,
                                color: _selectedDateFilter != 'All Time' ? AppColors.primary : AppColors.textSecondary,
                              ),
                            ),
                            const Icon(Icons.arrow_drop_down, size: 14, color: AppColors.inactiveGrey),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),

                    // Location Filter Chips
                    ...locations.map((loc) {
                      final isSelected = _selectedLocation == loc;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: GestureDetector(
                          onTap: () => setState(() => _selectedLocation = loc),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: isSelected ? AppColors.primaryDark : Colors.transparent,
                              borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
                              border: Border.all(
                                color: isSelected ? AppColors.primaryDark : AppColors.borderLight,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (loc != 'All') ...[
                                  Icon(
                                    Icons.place_outlined,
                                    size: 11,
                                    color: isSelected ? AppColors.surfaceWhite : AppColors.inactiveGrey,
                                  ),
                                  const SizedBox(width: 3),
                                ],
                                Text(
                                  loc == 'All' ? 'All Locations' : loc,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                    color: isSelected ? AppColors.surfaceWhite : AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),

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

              return ListView.separated(
                padding: const EdgeInsets.all(AppSpacing.md),
                itemCount: filteredItems.length,
                separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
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
              );
            },
          ),
        ),
      ],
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

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: AppColors.borderLight),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Thumbnail Image or Category Icon
            ClipRRect(
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              child: Container(
                width: 76,
                height: 76,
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
                          size: 32,
                        ),
                      )
                    : Icon(
                        item.isLost ? Icons.search_rounded : Icons.inventory_2_rounded,
                        color: item.isLost ? AppColors.danger : AppColors.primary,
                        size: 32,
                      ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),

            // Item Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Badges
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
                            letterSpacing: 0.5,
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
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: statusColor,
                          ),
                        ),
                      ),
                      if (item.matchedCount > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF7048E8).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.auto_awesome_rounded, size: 10, color: Color(0xFF7048E8)),
                              const SizedBox(width: 2),
                              Text(
                                '${item.matchedCount} match${item.matchedCount > 1 ? 'es' : ''}',
                                style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: Color(0xFF7048E8)),
                              ),
                            ],
                          ),
                        ),
                      if (item.isHoldingOffice)
                        const Icon(Icons.business_center_rounded, size: 12, color: AppColors.primary),
                    ],
                  ),
                  const SizedBox(height: 4),

                  // Title
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textHeading,
                    ),
                  ),
                  if (item.isFound && (item.serialNumber?.isNotEmpty ?? false)) ...[
                    const SizedBox(height: 3),
                    SerialBadge(serialNumber: item.serialNumber, compact: true),
                  ],
                  const SizedBox(height: 2),

                  // Category
                  Text(
                    item.category,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 4),

                  // Location & Date
                  Row(
                    children: [
                      const Icon(Icons.place_outlined, size: 12, color: AppColors.inactiveGrey),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          item.location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11, color: AppColors.inactiveGrey),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        dateFormat.format(item.incidentDateTime),
                        style: const TextStyle(fontSize: 11, color: AppColors.inactiveGrey),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
