import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../data/app_database.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../utils/validators.dart';

IconData iconForCategory(String name) {
  switch (name) {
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
      return Icons.wifi_outlined;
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
      return Icons.warning_amber_outlined;
    case 'payments':
      return Icons.payments_outlined;
    case 'laptop':
      return Icons.laptop_outlined;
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
    default:
      return Icons.credit_card_outlined;
  }
}

class CategoryAvatar extends StatelessWidget {
  const CategoryAvatar({
    super.key,
    required this.icon,
    required this.colorIndex,
    this.size = 42,
    this.foreground,
  });

  final String icon;
  final int colorIndex;
  final double size;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.colorAt(colorIndex);
    return SizedBox(
      width: size,
      height: size,
      child: Material(
        color: color.withAlpha(36),
        shape: ContinuousRectangleBorder(
          borderRadius: BorderRadius.circular(size * 0.72),
        ),
        child: Icon(
          iconForCategory(icon),
          size: size * 0.48,
          color: foreground ?? color,
        ),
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

  final TransactionModel transaction;
  final CategoryModel? category;
  final String? accountName;
  final bool showDate;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isIncome = transaction.type == TxType.income;
    final d = transaction.transactionDate;
    final subParts = <String>[];
    if (transaction.description != null && transaction.description!.trim().isNotEmpty) {
      subParts.add(transaction.description!.trim());
    }
    if (accountName != null && accountName!.isNotEmpty) {
      subParts.add(accountName!);
    }
    if (showDate) {
      subParts.add('${d.day}/${d.month}/${d.year}');
    }

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CategoryAvatar(
                  icon: category?.icon ?? 'category',
                  colorIndex: category?.colorIndex ?? 6,
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        category?.name ?? 'Lainnya',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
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
                      '${isIncome ? '+' : '-'}${Format.rupiah(transaction.amount)}',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: isIncome ? AppColors.income : AppColors.expense,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isIncome ? 'Uang masuk' : 'Keluar',
                      style: const TextStyle(fontSize: 11, color: AppColors.textTertiary),
                    ),
                  ],
                ),
              ],
            ),
            if (transaction.items.isNotEmpty) ...[
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(left: 55),
                child: _TransactionItemsTable(items: transaction.items),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TransactionItemsTable extends StatelessWidget {
  const _TransactionItemsTable({required this.items});

  final List<TransactionItem> items;

  @override
  Widget build(BuildContext context) {
    final totalItems = items.fold<int>(0, (sum, item) => sum + item.price);

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border, width: 0.9),
        ),
        child: Table(
          columnWidths: const {
            0: FlexColumnWidth(3),
            1: IntrinsicColumnWidth(),
          },
          border: const TableBorder(
            horizontalInside: BorderSide(color: AppColors.border, width: 0.7),
          ),
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          children: [
            const TableRow(
              decoration: BoxDecoration(color: AppColors.surfaceMuted),
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Text(
                    'Detail barang',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textSecondary,
                      letterSpacing: 0.1,
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Text(
                    'Harga',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textSecondary,
                      letterSpacing: 0.1,
                    ),
                  ),
                ),
              ],
            ),
            for (final item in items)
              TableRow(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
                    child: Text(
                      item.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
                    child: Text(
                      Format.rupiah(item.price),
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                  ),
                ],
              ),
            if (items.length > 1)
              TableRow(
                decoration: BoxDecoration(color: AppColors.primarySoft.withAlpha(110)),
                children: [
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
                    child: Text(
                      'Total rincian',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.onPrimaryContainer,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
                    child: Text(
                      Format.rupiah(totalItems),
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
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

class TransactionItemRowControllers {
  TransactionItemRowControllers({String name = '', int? price})
      : nameCtrl = TextEditingController(text: name),
        priceCtrl = TextEditingController(
          text: price != null && price > 0 ? '$price' : '',
        );

  final TextEditingController nameCtrl;
  final TextEditingController priceCtrl;

  TransactionItem toItem() => TransactionItem(
        name: nameCtrl.text.trim(),
        price: Validators.parseAmountInt(priceCtrl.text) ?? 0,
      );

  void dispose() {
    nameCtrl.dispose();
    priceCtrl.dispose();
  }
}

/// Reusable editor for itemized transaction details (e.g. "Barang A - Rp 15.000").
class TransactionItemsEditor extends StatelessWidget {
  const TransactionItemsEditor({
    super.key,
    required this.rows,
    required this.onAddRow,
    required this.onRemoveRow,
    required this.onChanged,
    this.onApplyTotal,
  });

  final List<TransactionItemRowControllers> rows;
  final VoidCallback onAddRow;
  final ValueChanged<int> onRemoveRow;
  final VoidCallback onChanged;
  final ValueChanged<int>? onApplyTotal;

  @override
  Widget build(BuildContext context) {
    final totalItems = rows.fold<int>(
      0,
      (sum, r) => sum + (Validators.parseAmountInt(r.priceCtrl.text) ?? 0),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Detail barang / rincian (opsional)',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: onAddRow,
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text('Tambah'),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              ),
            ),
          ],
        ),
        if (rows.isNotEmpty) ...[
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border, width: 1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    color: AppColors.surfaceMuted,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: const Row(
                      children: [
                        SizedBox(
                          width: 24,
                          child: Text(
                            '#',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 5,
                          child: Text(
                            'Nama barang',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          flex: 4,
                          child: Text(
                            'Harga',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                        SizedBox(width: 34),
                      ],
                    ),
                  ),
                  for (var i = 0; i < rows.length; i++) ...[
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 24,
                            child: Text(
                              '${i + 1}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textTertiary,
                                fontFeatures: AppTheme.tabularFigures,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 5,
                            child: TextField(
                              controller: rows[i].nameCtrl,
                              onChanged: (_) => onChanged(),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                              decoration: const InputDecoration(
                                hintText: 'Nama item',
                                isDense: true,
                                filled: true,
                                fillColor: AppColors.surface,
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 9,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.all(Radius.circular(10)),
                                  borderSide: BorderSide(color: AppColors.border),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.all(Radius.circular(10)),
                                  borderSide: BorderSide(color: AppColors.border),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 4,
                            child: TextField(
                              controller: rows[i].priceCtrl,
                              onChanged: (_) => onChanged(),
                              keyboardType: TextInputType.number,
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                                fontFeatures: AppTheme.tabularFigures,
                              ),
                              decoration: const InputDecoration(
                                prefixText: 'Rp ',
                                prefixStyle: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textTertiary,
                                ),
                                hintText: '0',
                                isDense: true,
                                filled: true,
                                fillColor: AppColors.surface,
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 9,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.all(Radius.circular(10)),
                                  borderSide: BorderSide(color: AppColors.border),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.all(Radius.circular(10)),
                                  borderSide: BorderSide(color: AppColors.border),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 34,
                            child: IconButton(
                              onPressed: () => onRemoveRow(i),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 17,
                                color: AppColors.textTertiary,
                              ),
                              tooltip: 'Hapus rincian',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (totalItems > 0) ...[
                    const Divider(height: 1),
                    Container(
                      color: AppColors.primarySoft.withAlpha(110),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Total: ${Format.rupiah(totalItems)}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.onPrimaryContainer,
                                fontFeatures: AppTheme.tabularFigures,
                              ),
                            ),
                          ),
                          if (onApplyTotal != null)
                            TextButton(
                              onPressed: () => onApplyTotal!(totalItems),
                              style: TextButton.styleFrom(
                                minimumSize: Size.zero,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text(
                                'Pakai jadi nominal',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
