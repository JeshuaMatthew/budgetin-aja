import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';
import '../../state/notification_providers.dart';

Future<void> showNotificationSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _NotificationSheet(),
  );
}

class _NotificationSheet extends ConsumerWidget {
  const _NotificationSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<AppNotificationItem> items =
        ref.watch(appNotificationsProvider);
    final Set<String> readIds = ref.watch(readNotificationIdsProvider);
    final int unread = ref.watch(unreadNotificationCountProvider);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Notifikasi',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                if (unread > 0)
                  TextButton(
                    onPressed: () => ref
                        .read(notificationControllerProvider)
                        .markAllAsRead(),
                    child: const Text('Tandai dibaca'),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              items.isEmpty
                  ? 'Semua aman terkontrol'
                  : '$unread belum dibaca dari ${items.length} peringatan',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            if (items.isEmpty)
              const EmptyState(
                icon: Icons.check_circle_outline,
                title: 'Tidak ada notifikasi',
                message:
                    'Semua saldo akun dan pemakaian budget kamu saat ini dalam kondisi aman dan terkontrol.',
              )
            else
              for (final AppNotificationItem item in items) ...[
                _NotificationCard(
                  item: item,
                  isRead: readIds.contains(item.id),
                  onTap: () {
                    ref
                        .read(notificationControllerProvider)
                        .markAsRead(item.id);
                    if (item.route != null) {
                      Navigator.of(context).pop();
                      context.go(item.route!);
                    }
                  },
                ),
                const SizedBox(height: 10),
              ],
          ],
        ),
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({
    required this.item,
    required this.isRead,
    required this.onTap,
  });

  final AppNotificationItem item;
  final bool isRead;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color mainColor = switch (item.type) {
      AppNotificationType.risk => AppColors.risk,
      AppNotificationType.warning => AppColors.warning,
      AppNotificationType.info => AppColors.primary,
    };
    final Color softColor = switch (item.type) {
      AppNotificationType.risk => AppColors.riskSoft,
      AppNotificationType.warning => AppColors.warningSoft,
      AppNotificationType.info => AppColors.primarySoft,
    };
    final IconData icon = switch (item.type) {
      AppNotificationType.risk => Icons.error_outline_rounded,
      AppNotificationType.warning => Icons.warning_amber_rounded,
      AppNotificationType.info => Icons.info_outline_rounded,
    };

    return AppCard(
      color: isRead ? AppColors.surface : softColor,
      borderColor:
          isRead ? AppColors.border : mainColor.withValues(alpha: 0.35),
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: mainColor.withValues(alpha: 0.25)),
            ),
            child: Icon(icon, size: 18, color: mainColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: isRead ? AppColors.textPrimary : mainColor,
                        ),
                      ),
                    ),
                    if (!isRead)
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: mainColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  item.message,
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: AppColors.textSecondary,
                  ),
                ),
                if (item.actionLabel != null) ...[
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        item.actionLabel!,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: mainColor,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.arrow_forward_rounded, size: 14, color: mainColor),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
