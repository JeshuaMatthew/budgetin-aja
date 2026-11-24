import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../data/app_database.dart';
import '../../data/providers.dart';
import '../../services/sync/bank_statement_parser.dart';
import '../../services/sync/notification_parser.dart';
import '../../state/dashboard_providers.dart';
import '../../state/sync_providers.dart';

class SyncHubScreen extends ConsumerStatefulWidget {
  const SyncHubScreen({super.key});

  @override
  ConsumerState<SyncHubScreen> createState() => _SyncHubScreenState();
}

class _SyncHubScreenState extends ConsumerState<SyncHubScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  final TextEditingController _simTitleController = TextEditingController(
    text: 'DANA',
  );
  final TextEditingController _simBodyController = TextEditingController(
    text: 'Kamu telah membayar Rp25.000 ke Kopi Kenangan',
  );

  final TextEditingController _statementTextController =
      TextEditingController();
  List<ParsedStatementItem> _parsedStatementItems = <ParsedStatementItem>[];
  int? _selectedImportAccountId;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _simTitleController.dispose();
    _simBodyController.dispose();
    _statementTextController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final SyncSettings settings = ref.watch(syncSettingsProvider);
    final List<PendingTransaction> pendingList =
        ref.watch(pendingTransactionsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sinkronisasi E-Wallet & Bank'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textSecondary,
          indicatorColor: AppColors.primary,
          tabs: const <Widget>[
            Tab(
                icon: Icon(Icons.notifications_active_outlined),
                text: 'Notifikasi Otomatis'),
            Tab(icon: Icon(Icons.upload_file_outlined), text: 'Impor Mutasi'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildNotificationTab(settings, pendingList),
          _buildStatementTab(),
        ],
      ),
    );
  }

  Widget _buildNotificationTab(
    SyncSettings settings,
    List<PendingTransaction> pendingList,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 40),
      children: [
        AppCard(
          color:
              settings.enabled ? AppColors.primarySoft : AppColors.surfaceMuted,
          borderColor: settings.enabled
              ? AppColors.primary.withValues(alpha: 0.3)
              : AppColors.border,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: settings.enabled ? AppColors.primary : Colors.grey,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.sync_rounded,
                        color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Deteksi Notifikasi Transaksi',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          settings.enabled
                              ? 'Aktif memindai notifikasi'
                              : 'Nonaktif',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: settings.enabled
                                ? AppColors.primary
                                : AppColors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch.adaptive(
                    value: settings.enabled,
                    onChanged: (bool v) {
                      ref.read(syncSettingsProvider.notifier).setEnabled(v);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Mendeteksi pengeluaran & pemasukan otomatis saat ada notifikasi dari DANA, GoPay, ShopeePay, OVO, BCA, Mandiri, BRI, BNI, dan QRIS.',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Simpan otomatis tanpa konfirmasi',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            subtitle: const Text(
              'Jika aktif, transaksi terdeteksi langsung masuk pencatatan tanpa perlu konfirmasi manual.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            value: settings.autoSave,
            onChanged: (bool v) {
              ref.read(syncSettingsProvider.notifier).setAutoSave(v);
            },
          ),
        ),

        if (pendingList.isNotEmpty) ...[
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Transaksi Menunggu Konfirmasi (${pendingList.length})',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              TextButton(
                onPressed: () =>
                    ref.read(pendingTransactionsProvider.notifier).clearAll(),
                child: const Text('Hapus Semua'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final PendingTransaction item in pendingList)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _PendingTransactionCard(item: item),
            ),
        ],

        const SizedBox(height: 20),

        SectionHeader(
          title: 'Uji Coba Deteksi Notifikasi',
          actionLabel: 'Reset',
          onAction: () {
            _simTitleController.text = 'DANA';
            _simBodyController.text =
                'Kamu telah membayar Rp25.000 ke Kopi Kenangan';
          },
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Coba salah satu contoh notifikasi di bawah ini untuk melihat cara kerja deteksi otomatis:',
                style:
                    TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _SampleChip(
                    label: 'DANA: Rp25.000 (Kopi)',
                    onTap: () => _setSample(
                      'DANA',
                      'Kamu telah membayar Rp25.000 ke Kopi Kenangan',
                    ),
                  ),
                  _SampleChip(
                    label: 'GoPay: Rp18.000 (Chatime)',
                    onTap: () => _setSample(
                      'GoPay',
                      'Pembayaran Rp18.000 ke Chatime berhasil!',
                    ),
                  ),
                  _SampleChip(
                    label: 'BCA: QRIS Rp35.000',
                    onTap: () => _setSample(
                      'BCA Mobile',
                      'QRIS: Berhasil transaksi Rp35.000 di Indomaret Point',
                    ),
                  ),
                  _SampleChip(
                    label: 'Transfer Masuk: Rp500.000',
                    onTap: () => _setSample(
                      'BCA Mobile',
                      'Dana masuk: Berhasil menerima transfer Rp500.000 dari MAMA',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _simTitleController,
                decoration: const InputDecoration(
                  labelText: 'Judul Notifikasi / Nama Aplikasi',
                  hintText: 'DANA / GoPay / BCA',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _simBodyController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Isi Teks Notifikasi',
                  hintText: 'Kamu telah membayar Rp...',
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _testDetectNotification,
                icon: const Icon(Icons.flash_on_rounded),
                label: const Text('Simulasikan Deteksi Notifikasi'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(double.infinity, 46),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        AppCard(
          color: AppColors.surface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.info_outline_rounded,
                      color: AppColors.primary, size: 20),
                  const SizedBox(width: 8),
                  Text('Panduan Izin Akses Android',
                      style: Theme.of(context).textTheme.titleSmall),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Untuk mendeteksi notifikasi secara real-time dari aplikasi m-banking dan e-wallet di HP Android Anda:\n'
                '1. Buka Pengaturan HP (Settings) → Aplikasi.\n'
                '2. Cari menu Akses Khusus (Special app access) → Akses Notifikasi (Notification access).\n'
                '3. Aktifkan izin untuk Budgetin Aja.',
                style: TextStyle(
                    fontSize: 12.5,
                    height: 1.45,
                    color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _setSample(String title, String body) {
    setState(() {
      _simTitleController.text = title;
      _simBodyController.text = body;
    });
  }

  Future<void> _testDetectNotification() async {
    final String title = _simTitleController.text.trim();
    final String body = _simBodyController.text.trim();
    if (body.isEmpty) return;

    final ParsedNotification? parsed = NotificationParser.parse(
      title: title,
      body: body,
    );

    if (parsed == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Teks tidak mengandung format nominal uang yang dapat dikenali.'),
        ),
      );
      return;
    }

    await ref
        .read(pendingTransactionsProvider.notifier)
        .addParsedNotification(parsed);

    if (!mounted) return;
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.income,
        content: Text(
          'Berhasil mendeteksi ${parsed.sourceApp}: ${Format.rupiah(parsed.amount)} (${parsed.description})',
        ),
      ),
    );
  }

  Widget _buildStatementTab() {
    final List<Account> accounts =
        ref.watch(accountsProvider).valueOrNull ?? const <Account>[];

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 40),
      children: [
        AppCard(
          color: AppColors.surface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Impor Mutasi Rekening (CSV / Teks)',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 6),
              const Text(
                'Tempelkan teks mutasi dari e-statement, m-banking, atau CSV riwayat transaksi untuk diimpor sekaligus.',
                style:
                    TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _loadSampleStatement,
                    icon: const Icon(Icons.data_object_rounded, size: 16),
                    label: const Text('Muat Contoh Mutasi'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                  if (_statementTextController.text.isNotEmpty)
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _statementTextController.clear();
                          _parsedStatementItems = <ParsedStatementItem>[];
                        });
                      },
                      child: const Text('Bersihkan'),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _statementTextController,
                maxLines: 6,
                style: const TextStyle(fontSize: 12.5, fontFamily: 'monospace'),
                decoration: const InputDecoration(
                  hintText:
                      'Contoh format:\n12/10/2026, QRIS Kopi Kenangan, 25000, DB\n14/10/2026, Makan Siang Warteg, 15000, DB\n15/10/2026, Transfer Mama, 500000, CR',
                  labelText: 'Teks CSV / Mutasi Bank',
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _parseStatementText,
                icon: const Icon(Icons.preview_rounded),
                label: const Text('Pratinjau Mutasi'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(double.infinity, 46),
                ),
              ),
            ],
          ),
        ),

        if (_parsedStatementItems.isNotEmpty) ...[
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Pratinjau (${_parsedStatementItems.length} transaksi)',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                const Icon(Icons.account_balance_wallet_outlined,
                    color: AppColors.primary),
                const SizedBox(width: 12),
                const Text('Masukkan ke akun:',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      isExpanded: true,
                      value: _selectedImportAccountId ??
                          (accounts.isNotEmpty ? accounts.first.id : null),
                      items: accounts
                          .map(
                            (Account a) => DropdownMenuItem<int>(
                              value: a.id,
                              child: Text(a.name,
                                  overflow: TextOverflow.ellipsis),
                            ),
                          )
                          .toList(),
                      onChanged: (int? id) {
                        setState(() => _selectedImportAccountId = id);
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          for (final ParsedStatementItem item in _parsedStatementItems)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    Icon(
                      item.type == TxType.income
                          ? Icons.arrow_downward_rounded
                          : Icons.arrow_upward_rounded,
                      color: item.type == TxType.income
                          ? AppColors.income
                          : AppColors.expense,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.description,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(Format.date(item.date),
                              style: const TextStyle(
                                  fontSize: 12, color: AppColors.textTertiary)),
                        ],
                      ),
                    ),
                    Text(
                      '${item.type == TxType.income ? '+' : '-'}${Format.rupiah(item.amount)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: item.type == TxType.income
                            ? AppColors.income
                            : AppColors.expense,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          const SizedBox(height: 16),

          FilledButton.icon(
            onPressed: () => _executeImport(accounts),
            icon: const Icon(Icons.check_rounded),
            label: Text(
                'Impor ${_parsedStatementItems.length} Transaksi Sekarang'),
            style: FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
              backgroundColor: AppColors.primary,
            ),
          ),
        ],
      ],
    );
  }

  void _loadSampleStatement() {
    setState(() {
      _statementTextController.text =
          '10/10/2026, QRIS Kopi Kenangan, 25000, DB\n'
          '12/10/2026, Warteg Barokah Makan Siang, 18000, DB\n'
          '15/10/2026, Kiriman Bulanan dari Ortu, 1500000, CR\n'
          '16/10/2026, Beli Buku Kuliah Kampus, 65000, DB\n'
          '18/10/2026, Isi Bensin Motor Pertamina, 30000, DB';
    });
    _parseStatementText();
  }

  void _parseStatementText() {
    final String text = _statementTextController.text.trim();
    if (text.isEmpty) return;

    final List<ParsedStatementItem> list = BankStatementParser.parseText(text);
    setState(() {
      _parsedStatementItems = list;
    });

    if (list.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak ditemukan baris transaksi yang valid.'),
        ),
      );
    }
  }

  Future<void> _executeImport(List<Account> accounts) async {
    if (_parsedStatementItems.isEmpty) return;
    final int? userId = ref.read(currentUserProvider);
    if (userId == null) return;

    final int targetAccountId = _selectedImportAccountId ??
        (accounts.isNotEmpty ? accounts.first.id : 0);
    if (targetAccountId == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih akun tujuan terlebih dahulu.')),
      );
      return;
    }

    final List<Category> categories =
        ref.read(categoriesProvider).valueOrNull ?? const <Category>[];
    final repo = ref.read(financeRepositoryProvider);

    int count = 0;
    for (final ParsedStatementItem item in _parsedStatementItems) {
      int? catId;
      if (item.suggestedCategoryKeyword != null) {
        for (final Category c in categories) {
          if (c.name.toLowerCase().contains(item.suggestedCategoryKeyword!)) {
            catId = c.id;
            break;
          }
        }
      }
      catId ??= categories
          .firstWhere(
            (c) => c.type == (item.type == TxType.income ? 'INCOME' : 'EXPENSE'),
            orElse: () => categories.first,
          )
          .id;

      await repo.addTransaction(
        userId: userId,
        accountId: targetAccountId,
        categoryId: catId,
        type: item.type,
        amount: item.amount,
        date: item.date,
        description: item.description,
      );
      count++;
    }

    ref.invalidate(dashboardProvider);

    if (!mounted) return;
    setState(() {
      _parsedStatementItems = <ParsedStatementItem>[];
      _statementTextController.clear();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.income,
        content: Text('Berhasil mengimpor $count transaksi ke pencatatan.'),
      ),
    );
  }
}

class _SampleChip extends StatelessWidget {
  const _SampleChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      onPressed: onTap,
      label: Text(label, style: const TextStyle(fontSize: 12)),
      avatar:
          const Icon(Icons.flash_on_rounded, size: 14, color: AppColors.primary),
    );
  }
}

class _PendingTransactionCard extends ConsumerWidget {
  const _PendingTransactionCard({required this.item});

  final PendingTransaction item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<Account> accounts =
        ref.watch(accountsProvider).valueOrNull ?? const <Account>[];
    final List<Category> categories =
        ref.watch(categoriesProvider).valueOrNull ?? const <Category>[];

    final Account? acc =
        accounts.where((a) => a.id == item.suggestedAccountId).firstOrNull;
    final Category? cat =
        categories.where((c) => c.id == item.suggestedCategoryId).firstOrNull;

    return AppCard(
      color: AppColors.surface,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  item.source,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                Format.time(item.date),
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textTertiary,
                ),
              ),
              const Spacer(),
              Text(
                '${item.type == TxType.income ? '+' : '-'}${Format.rupiah(item.amount)}',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: item.type == TxType.income
                      ? AppColors.income
                      : AppColors.expense,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            item.description,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.account_balance_wallet_outlined,
                  size: 13, color: AppColors.textTertiary),
              const SizedBox(width: 4),
              Text(
                acc?.name ?? 'Akun belum dipilih',
                style: const TextStyle(
                    fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(width: 12),
              const Icon(Icons.category_outlined,
                  size: 13, color: AppColors.textTertiary),
              const SizedBox(width: 4),
              Text(
                cat?.name ?? 'Kategori otomatis',
                style: const TextStyle(
                    fontSize: 12, color: AppColors.textSecondary),
              ),
            ],
          ),
          const Divider(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () {
                  ref
                      .read(pendingTransactionsProvider.notifier)
                      .dismiss(item.id);
                },
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                  visualDensity: VisualDensity.compact,
                ),
                child: const Text('Abaikan'),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: () async {
                  await ref
                      .read(pendingTransactionsProvider.notifier)
                      .confirmAndSave(item);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: AppColors.income,
                        content: Text(
                            'Transaksi ${item.description} berhasil disimpan.'),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.check_rounded, size: 16),
                label: const Text('Simpan Transaksi'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
