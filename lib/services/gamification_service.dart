import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/badge_model.dart';
import '../models/claim_model.dart';
import '../models/item_model.dart';
import '../models/user_model.dart';
import '../repositories/user_repository.dart';
import '../widgets/admin/admin_design_tokens.dart';

/// Recognition-only finder statistics and badge state.
class UserFinderStats {
  final int reunionsHelped;
  final int foundPostsCount;
  final int lostPostsCount;
  final int turnoversCompleted;
  final int verifiedByFinderCount;
  final List<FinderBadge> badges;

  const UserFinderStats({
    required this.reunionsHelped,
    required this.foundPostsCount,
    required this.lostPostsCount,
    required this.turnoversCompleted,
    required this.verifiedByFinderCount,
    required this.badges,
  });

  int get earnedCount => badges.where((b) => b.earned).length;

  static UserFinderStats compute({
    required List<ItemModel> ownItems,
    required List<ClaimModel> reviewClaims,
    int persistedReunionsHelped = 0,
    Map<String, EarnedBadgeRecord> persistedBadges = const {},
  }) =>
      GamificationService.computeFinderStats(
        ownItems: ownItems,
        reviewClaims: reviewClaims,
        persistedReunionsHelped: persistedReunionsHelped,
        persistedBadges: persistedBadges,
      );
}

/// Business logic for badge awarding, finder stats calculation, and Firestore persistence.
class GamificationService {
  final UserRepository _userRepository;

  GamificationService({UserRepository? userRepository})
      : _userRepository = userRepository ?? UserRepository();

  Future<void> syncUserFinderGamification(String userId) =>
      _userRepository.syncUserFinderGamification(userId);

  static UserFinderStats computeFinderStats({
    required List<ItemModel> ownItems,
    required List<ClaimModel> reviewClaims,
    int persistedReunionsHelped = 0,
    Map<String, EarnedBadgeRecord> persistedBadges = const {},
  }) {
    final dateFmt = DateFormat('MMM d, yyyy');

    final returnedByItem = <String, ({DateTime date, String title})>{};
    for (final c in reviewClaims) {
      if (c.returnedAt != null) {
        final existing = returnedByItem[c.itemId];
        if (existing == null || c.returnedAt!.isBefore(existing.date)) {
          returnedByItem[c.itemId] = (
            date: c.returnedAt!,
            title: c.itemTitle.isNotEmpty ? c.itemTitle : 'an item',
          );
        }
      }
    }
    for (final i in ownItems) {
      if (i.isFound && i.status == ItemStatus.returned) {
        returnedByItem.putIfAbsent(
          i.id,
          () => (
            date: i.updatedAt ?? i.createdAt,
            title: i.title.isNotEmpty ? i.title : 'an item',
          ),
        );
      }
    }
    final sortedReturns = returnedByItem.values.toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    final reunionsHelped = sortedReturns.length > persistedReunionsHelped
        ? sortedReturns.length
        : persistedReunionsHelped;

    final foundItems = ownItems.where((i) => i.isFound).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final foundPostsCount = foundItems.length;
    final lostPostsCount = ownItems.where((i) => i.isLost).length;

    final completedTurnovers = <({DateTime date, String title})>[
      for (final i in ownItems)
        if (i.isFound && i.turnoverStatus == TurnoverStatus.completed)
          (
            date: i.turnoverCompletedAt ?? i.updatedAt ?? i.createdAt,
            title: i.title.isNotEmpty ? i.title : 'an item',
          ),
      for (final c in reviewClaims)
        if (c.turnoverStatus == TurnoverStatus.completed)
          (
            date: c.turnoverCompletedAt ?? c.updatedAt ?? c.createdAt,
            title: c.itemTitle.isNotEmpty ? c.itemTitle : 'an item',
          ),
    ]..sort((a, b) => a.date.compareTo(b.date));

    final turnoversCompleted = completedTurnovers.length;
    final verifiedByFinderCount = reviewClaims
        .where((c) => c.status == ClaimStatus.verified || c.returnedAt != null)
        .length;

    final firstReturnRecord = persistedBadges['first_return'];
    final fiveReunitedRecord = persistedBadges['five_reunited'];
    final communityHelperRecord = persistedBadges['community_helper'];
    final officePartnerRecord = persistedBadges['office_partner'];

    final firstReturnEarned = reunionsHelped >= 1 || firstReturnRecord != null;
    final fiveReunitedEarned = reunionsHelped >= 5 || fiveReunitedRecord != null;
    final communityHelperEarned = foundPostsCount >= 3 || communityHelperRecord != null;
    final officePartnerEarned = turnoversCompleted >= 1 || officePartnerRecord != null;

    final badges = [
      FinderBadge(
        id: 'first_return',
        title: 'First Return',
        description:
            'Awarded for your very first successful reunion of a found item with its rightful owner.',
        condition: 'Help return 1 found item to its owner',
        icon: Icons.handshake_rounded,
        color: AdminTokens.success,
        earned: firstReturnEarned,
        earnedDetails: firstReturnRecord != null
            ? 'Earned on ${dateFmt.format(firstReturnRecord.earnedAt)} — ${firstReturnRecord.earnedAction}'
            : (sortedReturns.isNotEmpty
                ? 'Earned on ${dateFmt.format(sortedReturns.first.date)} — you returned ${sortedReturns.first.title} to its owner'
                : (firstReturnEarned ? 'Earned by helping reunite a found item with its owner' : null)),
        currentProgress: (firstReturnEarned ? 1 : reunionsHelped).clamp(0, 1),
        targetProgress: 1,
        progressUnit: 'item reunited',
      ),
      FinderBadge(
        id: 'five_reunited',
        title: '5 Items Reunited',
        description:
            'Recognizes dedicated finders who have helped return five lost belongings to people on campus.',
        condition: 'Help reunite 5 items with their owners',
        icon: Icons.celebration_rounded,
        color: AdminTokens.primary,
        earned: fiveReunitedEarned,
        earnedDetails: fiveReunitedRecord != null
            ? 'Earned on ${dateFmt.format(fiveReunitedRecord.earnedAt)} — ${fiveReunitedRecord.earnedAction}'
            : (sortedReturns.length >= 5
                ? 'Earned on ${dateFmt.format(sortedReturns[4].date)} — you returned ${sortedReturns[4].title} (5th reunion)'
                : (fiveReunitedEarned ? 'Earned by helping reunite 5 items with their owners' : null)),
        currentProgress: (fiveReunitedEarned ? 5 : reunionsHelped).clamp(0, 5),
        targetProgress: 5,
        progressUnit: 'items reunited',
      ),
      FinderBadge(
        id: 'community_helper',
        title: 'Community Helper',
        description:
            'Celebrates proactive community members who report found items so owners can discover them.',
        condition: 'Report 3 found items for campus owners',
        icon: Icons.volunteer_activism_rounded,
        color: AdminTokens.teal,
        earned: communityHelperEarned,
        earnedDetails: communityHelperRecord != null
            ? 'Earned on ${dateFmt.format(communityHelperRecord.earnedAt)} — ${communityHelperRecord.earnedAction}'
            : (foundItems.length >= 3
                ? 'Earned on ${dateFmt.format(foundItems[2].createdAt)} — you reported ${foundItems[2].title} (3rd found report)'
                : (communityHelperEarned ? 'Earned by reporting 3 found items for campus owners' : null)),
        currentProgress: (communityHelperEarned ? 3 : foundPostsCount).clamp(0, 3),
        targetProgress: 3,
        progressUnit: 'found items reported',
      ),
      FinderBadge(
        id: 'office_partner',
        title: 'Office Partner',
        description:
            'Recognizes finders who safely turn found items over to the Lost & Found Office for safekeeping.',
        condition: 'Complete 1 turnover to the Lost & Found Office',
        icon: Icons.business_center_rounded,
        color: AdminTokens.purple,
        earned: officePartnerEarned,
        earnedDetails: officePartnerRecord != null
            ? 'Earned on ${dateFmt.format(officePartnerRecord.earnedAt)} — ${officePartnerRecord.earnedAction}'
            : (completedTurnovers.isNotEmpty
                ? 'Earned on ${dateFmt.format(completedTurnovers.first.date)} — you completed a turnover of ${completedTurnovers.first.title} to the Lost & Found Office'
                : (officePartnerEarned ? 'Earned by completing a turnover to the Lost & Found Office' : null)),
        currentProgress: (officePartnerEarned ? 1 : turnoversCompleted).clamp(0, 1),
        targetProgress: 1,
        progressUnit: 'turnover completed',
      ),
    ];

    return UserFinderStats(
      reunionsHelped: reunionsHelped,
      foundPostsCount: foundPostsCount,
      lostPostsCount: lostPostsCount,
      turnoversCompleted: turnoversCompleted,
      verifiedByFinderCount: verifiedByFinderCount,
      badges: badges,
    );
  }
}
