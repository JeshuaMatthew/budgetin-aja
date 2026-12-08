import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../core/utils/web_file_helper.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/expressive_shapes.dart';
import '../../data/app_database.dart';
import '../../data/providers.dart';
import '../../services/sync/android_notification_sync_service.dart';
import '../../services/sync/bank_statement_parser.dart';
import '../../services/sync/notification_parser.dart';
import '../../state/sync_providers.dart';

class SyncHubScreen extends ConsumerStatefulWidget {
  const SyncHubScreen({super.key});

  @override
  ConsumerState<SyncHubScreen> createState() => _SyncHubScreenState();
}

class _SyncHubScreenState extends ConsumerState<SyncHubScreen> {
  late String _tab;
  late final TextEditingController _notifTitleCtrl;
  late final TextEditingController _notifBodyCtrl;
  final TextEditingController _csvCtrl = TextEditingController();
  List<ParsedStatementItem> _parsedRows = const [];
  int? _targetAccountId;

  bool get _notifDisabledOnPlatform =>
      AndroidNotificationSyncService.isNotificationFeatureDisabledOnPlatform;

  @override
  void initState() {
    super.initState();
    _tab = _notifDisabledOnPlatform ? 'CSV' : 'NOTIF';
    _notifTitleCtrl = TextEditingController();
    _notifBodyCtrl = TextEditingController();
    if (AndroidNotificationSyncService.isSupported) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(androidNotificationBridgeProvider.notifier).refreshAndDrain();
        }
      });
    }
  }

  Future<void> _pickCsvFile() async {
    final content = await WebFileHelper.pickTextFile();
    if (content == null || content.trim().isEmpty || !mounted) return;
    setState(() {
      _csvCtrl.text = content.trim();
      _parsedRows = BankStatementParser.parseText(_csvCtrl.text);
    });
  }

  @override
  void dispose() {
    _notifTitleCtrl.dispose();
    _notifBodyCtrl.dispose();
    _csvCtrl.dispose();
    super.dispose();
  }

  void _simulateDetection() {
    final settings = ref.read(syncSettingsProvider);
    if (!settings.enabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nyalakan dulu fitur baca notifikasi di atas ya.')),
      );
      return;
    }

    final parsed = NotificationParser.parse(
      title: _notifTitleCtrl.text,
      body: _notifBodyCtrl.text,
    );
    if (parsed == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nominal transaksi belum terbaca dari pesan notifikasi ini.'),
        ),
      );
      return;
    }

    ref.read(pendingTransactionsProvider.notifier).addFromParsed(parsed);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          settings.autoSave
              ? 'Transaksi ${parsed.sourceApp} (${Format.rupiah(parsed.amount)}) langsung tercatat!'
              : 'Notifikasi ${parsed.sourceApp} ketemu dan masuk antrean buat dicek.',
        ),
      ),
    );
  }

  void _previewCsv() {
    final items = BankStatementParser.parseText(_csvCtrl.text);
    setState(() => _parsedRows = items);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          items.isEmpty
              ? 'Belum ada baris mutasi yang cocok formatnya.'
              : '${items.length} baris mutasi siap dimasukkan.',
        ),
      ),
    );
  }

  void _importCsvRows(List<AccountModel> accounts, List<CategoryModel> categories) {
    final userId = ref.read(currentUserIdProvider);
    if (userId == null || _parsedRows.isEmpty) return;

    final accId = accounts.any((a) => a.id == _targetAccountId)
        ? _targetAccountId!
        : (accounts.isNotEmpty ? accounts.first.id : 0);
    if (accId == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tambah dompet dulu sebelum impor mutasi ya.')),
      );
      return;
    }

    final repo = ref.read(financeRepoProvider);
    for (final row in _parsedRows) {
      var catId = categories.where((c) => c.type == row.type).map((c) => c.id).firstOrNull ?? 0;
      if (row.suggestedCategoryKeyword != null) {
        final matched = categories
            .where(
              (c) =>
                  c.type == row.type &&
                  c.name.toLowerCase().contains(row.suggestedCategoryKeyword!),
            )
            .firstOrNull;
        if (matched != null) catId = matched.id;
      }
      if (catId == 0) continue;

      repo.addTransaction(
        userId: userId,
        accountId: accId,
        categoryId: catId,
        type: row.type,
        amount: row.amount,
        date: row.date,
        description: row.description,
      );
    }

    final count = _parsedRows.length;
    setState(() {
      _parsedRows = const [];
      _csvCtrl.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$count transaksi mutasi berhasil diimpor.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsProvider);
    final categories = ref.watch(categoriesProvider);
    final syncSettings = ref.watch(syncSettingsProvider);
    final pendingTx = ref.watch(pendingTransactionsProvider);
    final notifBridge = ref.watch(androidNotificationBridgeProvider);

    final effectiveAccId = accounts.any((a) => a.id == _targetAccountId)
        ? _targetAccountId
        : (accounts.isNotEmpty ? accounts.first.id : null);

    final showNotifTab = !_notifDisabledOnPlatform && _tab == 'NOTIF';

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Hubungkan Bank & E-Wallet'),
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          if (!_notifDisabledOnPlatform) ...[
            SegmentedChoice<String>(
              value: _tab,
              options: const [
                ('NOTIF', 'Baca Notifikasi'),
                ('CSV', 'Impor Mutasi'),
              ],
              onChanged: (next) => setState(() => _tab = next),
            ),
            const SizedBox(height: 14),
          ],
          if (showNotifTab) ...[
            if (notifBridge.isSupported) ...[
              AppCard(
                backgroundColor: notifBridge.permissionGranted
                    ? AppColors.incomeSoft
                    : AppColors.warningSoft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          notifBridge.permissionGranted
                              ? Icons.notifications_active_rounded
                              : Icons.notifications_off_outlined,
                          color: notifBridge.permissionGranted
                              ? AppColors.income
                              : AppColors.warning,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Deteksi Otomatis Android',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        StatusBadge(
                          label: notifBridge.permissionGranted
                              ? (syncSettings.enabled ? 'Aktif' : 'Dijeda')
                              : 'Izin Mati',
                          color: notifBridge.permissionGranted
                              ? (syncSettings.enabled
                                  ? AppColors.income
                                  : AppColors.textSecondary)
                              : AppColors.warning,
                          softColor: AppColors.surface,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      notifBridge.permissionGranted
                          ? 'Akses notifikasi Android sudah aktif. Transaksi dari GoPay, DANA, OVO, QRIS, dan m-Banking akan terbaca otomatis saat notifikasi masuk.'
                          : 'Izinkan Budgetin Aja membaca notifikasi agar pembayaran GoPay, DANA, OVO, QRIS, dan m-Banking tercatat otomatis tanpa ketik manual.',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => ref
                                .read(androidNotificationBridgeProvider.notifier)
                                .openSettings(),
                            style: FilledButton.styleFrom(
                              backgroundColor: notifBridge.permissionGranted
                                  ? AppColors.income
                                  : AppColors.warning,
                            ),
                            icon: const Icon(Icons.settings_outlined, size: 17),
                            label: Text(
                              notifBridge.permissionGranted
                                  ? 'Kelola Izin Notifikasi'
                                  : 'Aktifkan Izin Notifikasi',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: () => ref
                              .read(androidNotificationBridgeProvider.notifier)
                              .refreshAndDrain(),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 50),
                            backgroundColor: AppColors.surface,
                          ),
                          child: const Text('Cek'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            AppCard(
              child: Column(
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Baca notifikasi otomatis',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                    subtitle: const Text(
                      'Deteksi otomatis transaksi GoPay, DANA, OVO, QRIS, dan m-Banking',
                      style: TextStyle(fontSize: 12),
                    ),
                    value: syncSettings.enabled,
                    onChanged: (v) => ref.read(syncSettingsProvider.notifier).setEnabled(v),
                  ),
                  const Divider(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Langsung simpan tanpa tanya',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                    subtitle: const Text(
                      'Otomatis masuk ke daftar catatan kalau formatnya cocok',
                      style: TextStyle(fontSize: 12),
                    ),
                    value: syncSettings.autoSave,
                    onChanged: (v) => ref.read(syncSettingsProvider.notifier).setAutoSave(v),
                  ),
                ],
              ),
            ),
            if (pendingTx.isNotEmpty) ...[
              const SizedBox(height: 14),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Menunggu dicek (${pendingTx.length})',
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () =>
                              ref.read(pendingTransactionsProvider.notifier).clearAll(),
                          icon: const Icon(Icons.delete_outline_rounded, size: 16, color: AppColors.expense),
                          label: const Text(
                            'Hapus Semua',
                            style: TextStyle(color: AppColors.expense, fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    for (var i = 0; i < pendingTx.length; i++) ...[
                      Builder(
                        builder: (context) {
                          final item = pendingTx[i];
                          return Container(
                            margin: EdgeInsets.only(
                              bottom: i == pendingTx.length - 1 ? 0 : 6,
                            ),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceContainerLow,
                              borderRadius: expressiveGroupRadius(
                                i,
                                pendingTx.length,
                                outer: 22,
                                inner: 10,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    StatusBadge(
                                      label: item.source,
                                      color: AppColors.primary,
                                      softColor: AppColors.primarySoft,
                                    ),
                                    Text(
                                      '${item.type == TxType.income ? '+' : '-'}${Format.rupiah(item.amount)}',
                                      style: TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w800,
                                        fontFeatures: AppTheme.tabularFigures,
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
                                  style: const TextStyle(fontSize: 13.5, color: AppColors.textPrimary),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: () => ref
                                          .read(pendingTransactionsProvider.notifier)
                                          .dismissItem(item.id),
                                      icon: const Icon(Icons.close_rounded, size: 15),
                                      label: const Text('Abaikan'),
                                      style: ButtonStyle(
                                        minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
                                        padding: const WidgetStatePropertyAll(
                                          EdgeInsets.symmetric(horizontal: 14),
                                        ),
                                        shape: expressiveHorizontalGroupShape(0, 2),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: FilledButton.icon(
                                        onPressed: () {
                                          ref
                                              .read(pendingTransactionsProvider.notifier)
                                              .confirmItem(item);
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(content: Text('Catatan tersimpan!')),
                                          );
                                        },
                                        icon: const Icon(Icons.check_rounded, size: 15),
                                        label: const Text('Simpan Catatan'),
                                        style: ButtonStyle(
                                          backgroundColor: const WidgetStatePropertyAll(
                                            AppColors.income,
                                          ),
                                          minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
                                          shape: expressiveHorizontalGroupShape(1, 2),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'Uji Coba / Tempel Teks Notifikasi',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(() {
                          _notifTitleCtrl.clear();
                          _notifBodyCtrl.clear();
                        }),
                        child: const Text('Bersihkan'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _notifTitleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nama aplikasi',
                      hintText: 'Misal: DANA, GoPay, BCA mobile',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _notifBodyCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Isi pesan notifikasi',
                      hintText: 'Tempel teks notifikasi transfer atau pembayaran QRIS',
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _simulateDetection,
                    icon: const Icon(Icons.sync_rounded, size: 18),
                    label: const Text('Cek Notifikasi Sekarang'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const AppCard(
              backgroundColor: AppColors.surfaceContainerLow,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded, size: 18, color: AppColors.primary),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Punya pesan notifikasi transfer/QRIS atau file mutasi? Tempel di sini supaya langsung masuk ke dompetmu.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.table_chart_outlined, size: 18, color: AppColors.primary),
                      SizedBox(width: 8),
                      Text(
                        'Impor Mutasi Rekening',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: WebFileHelper.supportsFilePicker ? _pickCsvFile : null,
                        icon: const Icon(Icons.upload_file_rounded, size: 16),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 38),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                        label: const Text('Pilih File CSV'),
                      ),
                      TextButton(
                        onPressed: () => setState(() {
                          _csvCtrl.clear();
                          _parsedRows = const [];
                        }),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, 38),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                        child: const Text('Bersihkan'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _csvCtrl,
                    maxLines: 5,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5),
                    decoration: const InputDecoration(
                      hintText:
                          'Tempel baris mutasi CSV atau teks di sini (misal: 02/11/2026,Warteg Bahari,DB,25000)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: effectiveAccId,
                          decoration: const InputDecoration(labelText: 'Masuk ke dompet'),
                          items: accounts
                              .map(
                                (a) => DropdownMenuItem<int>(
                                  value: a.id,
                                  child: Text(a.name),
                                ),
                              )
                              .toList(),
                          onChanged: (v) => setState(() => _targetAccountId = v),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: _previewCsv,
                          child: const Text('Lihat Daftar'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (_parsedRows.isNotEmpty) ...[
              const SizedBox(height: 14),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Siap dimasukkan (${_parsedRows.length} baris)',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 280),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: _parsedRows.length,
                        separatorBuilder: (_, __) => const Divider(height: 12),
                        itemBuilder: (_, idx) {
                          final row = _parsedRows[idx];
                          final isIncome = row.type == TxType.income;
                          return Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      row.description,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      Format.date(row.date),
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.textTertiary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${isIncome ? '+' : '-'}${Format.rupiah(row.amount)}',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: AppTheme.tabularFigures,
                                  color: isIncome ? AppColors.income : AppColors.expense,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: () => _importCsvRows(accounts, categories),
                      style: FilledButton.styleFrom(backgroundColor: AppColors.income),
                      child: Text('Masukkan ${_parsedRows.length} Catatan'),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
