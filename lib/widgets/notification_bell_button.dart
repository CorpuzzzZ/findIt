import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/firestore_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

class NotificationBellButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Stream<int>? unreadCountStream;

  const NotificationBellButton({
    super.key,
    this.onPressed,
    this.unreadCountStream,
  });

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;

    return StreamBuilder<int>(
      stream: unreadCountStream ??
          (user != null
              ? FirestoreService().streamUnreadNotificationCount(user.id)
              : Stream.value(0)),
      initialData: 0,
      builder: (context, snapshot) {
        final count = snapshot.data ?? 0;

        return Stack(
          alignment: Alignment.center,
          children: [
            IconButton(
              tooltip: 'Notifications',
              icon: const Icon(
                Icons.notifications_none_rounded,
                color: AppColors.textHeading,
                size: 26,
              ),
              onPressed: onPressed ?? () {
                Navigator.of(context).pushNamed('/notifications');
              },
            ),
            if (count > 0)
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.xs / 2),
                  constraints: const BoxConstraints(
                    minWidth: 18,
                    minHeight: 18,
                  ),
                  decoration: const BoxDecoration(
                    color: AppColors.danger,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    count > 9 ? '9+' : '$count',
                    style: const TextStyle(
                      color: AppColors.surfaceWhite,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      height: 1.0,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
