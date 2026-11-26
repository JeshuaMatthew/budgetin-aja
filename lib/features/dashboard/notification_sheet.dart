import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/expressive_motion.dart';
import '../../core/widgets/common.dart';
import '../../state/notification_providers.dart';

class NotificationSheet extends ConsumerWidget {
  const NotificationSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showExpressiveModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => const NotificationSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(appNotificationsProvider);
    final readIds = ref.watch(readNotificationIdsProvider);
    final unread = ref.watch(unreadNotificationCountProvider);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SheetHandle(),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Notifikasi',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  if (unread > 0)
                    TextButton(
                      onPressed: () {
                        ref.read(readNotificationIdsProvider.notifier).state = {
                          ...readIds,
                          for (final n in items) n.id,
                        };
                      },
                      child: const Text('Tandai semua dibaca'),
                    ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: AppColors.textTertiary),
                  ),
                ],
              ),
              Text(
                items.isEmpty
                    ? 'Semua aman, belum ada kabar baru'
                    : '$unread belum dibaca dari ${items.length} info',
                style: const TextStyle(fontSize: 12.5, color: AppColors.textTertiary),
              ),
              const SizedBox(height: 14),
              if (items.isEmpty)
                const EmptyState(
                  icon: Icons.check_circle_outline,
                  title: 'Belum ada notifikasi',
                  message:
                      'Semua saldo dompet dan pemakaian budgetmu saat ini dalam kondisi aman.',
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, idx) {
                      final item = items[idx];
                      final isRead = readIds.contains(item.id);
                      final mainColor = item.type == AppNotificationType.risk
                          ? AppColors.risk
                          : item.type == AppNotificationType.warning
                              ? AppColors.warning
                              : AppColors.primary;
                      final softColor = item.type == AppNotificationType.risk
                          ? AppColors.riskSoft
                          : item.type == AppNotificationType.warning
                              ? AppColors.warningSoft
                              : AppColors.primarySoft;
                      final icon = item.type == AppNotificationType.risk
                          ? Icons.error_outline
                          : item.type == AppNotificationType.warning
                              ? Icons.warning_amber_outlined
                              : Icons.info_outline;

                      return AppCard(
                        padding: const EdgeInsets.all(15),
                        radius: 20,
                        backgroundColor: isRead ? AppColors.surfaceContainerLow : softColor,
                        onTap: () {
                          ref.read(readNotificationIdsProvider.notifier).state = {
                            ...readIds,
                            item.id,
                          };
                          if (item.route != null) {
                            Navigator.of(context).pop();
                            context.go(item.route!);
                          }
                        },
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(icon, size: 19, color: mainColor),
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
                                        Icon(Icons.arrow_forward, size: 14, color: mainColor),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
