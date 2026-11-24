import 'package:flutter/material.dart';

import '../../data/app_database.dart';
import '../theme/app_colors.dart';
import '../utils/format.dart';

class CategoryAvatar extends StatelessWidget {
  const CategoryAvatar({
    super.key,
    required this.icon,
    required this.colorIndex,
    this.size = 40,
    this.foreground,
  });

  final String icon;
  final int colorIndex;
  final double size;
  final Color? foreground;

  static IconData iconFor(String key) {
    switch (key) {
      case 'restaurant':
        return Icons.restaurant_outlined;
      case 'local_cafe':
        return Icons.local_cafe_outlined;
      case 'cookie':
        return Icons.cookie_outlined;
      case 'groups':
        return Icons.groups_outlined;
      case 'directions_bus':
        return Icons.directions_bus_outlined;
      case 'motorcycle':
        return Icons.motorcycle_outlined;
      case 'two_wheeler':
        return Icons.two_wheeler_outlined;
      case 'local_gas_station':
        return Icons.local_gas_station_outlined;
      case 'menu_book':
        return Icons.menu_book_outlined;
      case 'copy_all':
        return Icons.copy_all_outlined;
      case 'print':
        return Icons.print_outlined;
      case 'school':
        return Icons.school_outlined;
      case 'apps':
        return Icons.apps_outlined;
      case 'wifi':
        return Icons.wifi_rounded;
      case 'phone_iphone':
        return Icons.phone_iphone_outlined;
      case 'subscriptions':
        return Icons.subscriptions_outlined;
      case 'movie':
        return Icons.movie_outlined;
      case 'shopping_bag':
        return Icons.shopping_bag_outlined;
      case 'palette':
        return Icons.palette_outlined;
      case 'home':
        return Icons.home_outlined;
      case 'bolt':
        return Icons.bolt_outlined;
      case 'water_drop':
        return Icons.water_drop_outlined;
      case 'redeem':
        return Icons.redeem_outlined;
      case 'warning':
        return Icons.warning_amber_rounded;
      case 'payments':
        return Icons.payments_outlined;
      case 'laptop':
        return Icons.laptop_mac_outlined;
      case 'work':
        return Icons.work_outline;
      case 'storefront':
        return Icons.storefront_outlined;
      case 'add_circle':
        return Icons.add_circle_outline;
      case 'savings':
        return Icons.savings_outlined;
      case 'account_balance':
        return Icons.account_balance_outlined;
      case 'account_balance_wallet':
      case 'wallet':
        return Icons.account_balance_wallet_outlined;
      case 'crop_square':
        return Icons.crop_square_outlined;
      default:
        return Icons.category_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color color = AppColors.colorAt(colorIndex);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        shape: BoxShape.circle,
      ),
      child: Icon(
        iconFor(icon),
        size: size * 0.5,
        color: foreground ?? color,
      ),
    );
  }
}

class TransactionTile extends StatelessWidget {
  const TransactionTile({
    super.key,
    required this.transaction,
    this.category,
    this.accountName,
    this.showDate = true,
    this.onTap,
  });

  final Transaction transaction;
  final Category? category;
  final String? accountName;
  final bool showDate;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bool isIncome = transaction.type == TxType.income.value;
    final DateTime d = transaction.transactionDate;
    final List<String> subParts = <String>[];
    if (transaction.description != null &&
        transaction.description!.trim().isNotEmpty) {
      subParts.add(transaction.description!.trim());
    }
    if (accountName != null && accountName!.isNotEmpty) {
      subParts.add(accountName!);
    }
    if (showDate) {
      subParts.add('${d.day}/${d.month}/${d.year}');
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        child: Row(
          children: [
            CategoryAvatar(
              icon: category?.icon ?? 'category',
              colorIndex: category?.colorIndex ?? 6,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    category?.name ?? 'Tanpa kategori',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (subParts.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subParts.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${isIncome ? '+' : '-'}Rp${Format.number(transaction.amount)}',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: isIncome ? AppColors.income : AppColors.expense,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isIncome ? 'Masuk' : 'Keluar',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
