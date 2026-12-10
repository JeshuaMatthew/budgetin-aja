import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budgetin_aja/data/app_database.dart';
import 'package:budgetin_aja/data/budget_repository.dart';
import 'package:budgetin_aja/data/subscription_repository.dart';
import 'package:budgetin_aja/domain/forecast.dart';
import 'package:budgetin_aja/domain/insight.dart';
import 'package:budgetin_aja/notifications/notification_service.dart';
import 'package:budgetin_aja/services/ai/gemini_transaction_service.dart';
import 'package:budgetin_aja/services/ai/receipt_parser.dart';
import 'package:budgetin_aja/services/ai/voice_transaction_parser.dart';
import 'package:budgetin_aja/services/export/report_exporter.dart';
import 'package:budgetin_aja/services/storage/vercel_blob_service.dart';
import 'package:budgetin_aja/services/sync/android_notification_sync_service.dart';
import 'package:budgetin_aja/services/sync/bank_statement_parser.dart';
import 'package:budgetin_aja/services/sync/notification_parser.dart';
import 'package:budgetin_aja/state/sync_providers.dart';

void main() {
  group('ForecastCalculator', () {
    test('returns SAFE when balance comfortably covers remaining days', () {
      final res = ForecastCalculator.calculate(
        balance: 2000000,
        now: DateTime(2026, 11, 10),
        monthExpense: 400000,
        monthIncome: 2500000,
        budgetUsage: 35,
      );
      expect(res.status, HealthStatus.safe);
      expect(res.willRunOut, isFalse);
      expect(res.dailyLimit, greaterThan(0));
    });

    test('returns RISK when balance is 0 or negative', () {
      final res = ForecastCalculator.calculate(
        balance: 0,
        now: DateTime(2026, 11, 15),
        monthExpense: 1500000,
        monthIncome: 1500000,
        budgetUsage: 100,
      );
      expect(res.status, HealthStatus.risk);
      expect(res.willRunOut, isTrue);
      expect(res.dailyLimit, 0);
    });
  });

  group('InsightEngine', () {
    test('flags low account and over budget', () {
      final insights = InsightEngine.generate(
        const InsightInput(
          monthExpense: 900000,
          prevMonthExpense: 700000,
          byCategoryNow: {1: 500000},
          byCategoryPrev: {1: 300000},
          budgetOver: [
            BudgetOverItem(categoryId: 1, name: 'Makan', budget: 400000, actual: 500000),
          ],
          weekdayExpense: 400000,
          weekendExpense: 500000,
          weekdayCount: 5,
          weekendCount: 2,
          todayExpense: 80000,
          dailyLimit: 50000,
          dailyLimitExceeded: true,
          lowAccounts: [LowAccountItem(name: 'GoPay', balance: 0, isNegative: false)],
        ),
        const {1: 'Makan'},
      );
      expect(insights.length, greaterThanOrEqualTo(3));
      expect(insights.first.severity, InsightSeverity.warning);
    });
  });

  group('AI & Sync Parsers', () {
    test('ReceiptParser extracts total and payment source', () {
      final parsed = ReceiptParser.parse(
        'KOPI KENANGAN KAMPUS\n23/11/2026\nTotal Bayar Rp 24.000\nQRIS DANA',
      );
      expect(parsed, isNotNull);
      expect(parsed!.amount, 24000);
      expect(parsed.type, TxType.expense);
      expect(parsed.suggestedAccountKeyword, 'dana');
    });

    test('VoiceTransactionParser parses Indonesian number phrases', () {
      final parsed = VoiceTransactionParser.parse(
        'Beli ayam geprek lima belas ribu pakai QRIS',
      );
      expect(parsed, isNotNull);
      expect(parsed!.amount, 15000);
      expect(parsed.type, TxType.expense);
      expect(parsed.suggestedCategoryKeyword, 'makan');
    });

    test('NotificationParser detects bank & e-wallet notifications', () {
      final parsed = NotificationParser.parse(
        title: 'BCA mobile',
        body: 'Dana masuk Rp500.000 kiriman orang tua ke rekening BCA',
      );
      expect(parsed, isNotNull);
      expect(parsed!.amount, 500000);
      expect(parsed.type, TxType.income);
      expect(parsed.suggestedAccountType, AccountType.bank);
    });

    test('NotificationParser.parseSystemNotification parses known e-wallet & ignores chat/promo spam', () {
      final danaTx = NotificationParser.parseSystemNotification(
        packageName: 'id.dana',
        appName: 'DANA',
        title: 'Pembayaran Berhasil',
        body: 'Kamu bayar QRIS di Kopi Kenangan sebesar Rp28.000',
      );
      expect(danaTx, isNotNull);
      expect(danaTx!.sourceApp, 'DANA');
      expect(danaTx.amount, 28000);
      expect(danaTx.type, TxType.expense);
      expect(danaTx.suggestedAccountType, AccountType.ewallet);
      expect(danaTx.suggestedCategoryKeyword, 'ngopi');

      final waChat = NotificationParser.parseSystemNotification(
        packageName: 'com.whatsapp',
        appName: 'WhatsApp',
        title: 'Budi',
        body: 'Transfer Rp50.000 berhasil ya bro',
      );
      expect(waChat, isNull);

      final promoSpam = NotificationParser.parseSystemNotification(
        packageName: 'id.dana',
        appName: 'DANA',
        title: 'Promo Spesial!',
        body: 'Klaim sekarang voucher diskon Rp25.000 buat jajan',
      );
      expect(promoSpam, isNull);
    });

    test('Disables notification detection on iOS and enables native bridge only on Android', () async {
      SharedPreferences.setMockInitialValues({});
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        expect(AndroidNotificationSyncService.isSupported, isFalse);
        expect(AndroidNotificationSyncService.isNotificationFeatureDisabledOnPlatform, isTrue);
        final iosNotifier = SyncSettingsNotifier();
        await iosNotifier.setEnabled(true);
        await iosNotifier.setAutoSave(true);
        expect(iosNotifier.state.enabled, isFalse);
        expect(iosNotifier.state.autoSave, isFalse);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }

      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        expect(AndroidNotificationSyncService.isSupported, isTrue);
        expect(AndroidNotificationSyncService.isNotificationFeatureDisabledOnPlatform, isFalse);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    test('BankStatementParser parses CSV lines', () {
      final rows = BankStatementParser.parseText(
        '01/11/2026,Kiriman Uang Saku,CR,1500000\n02/11/2026,Warteg Bahari,DB,25000',
      );
      expect(rows.length, 2);
      expect(rows[0].type, TxType.income);
      expect(rows[0].amount, 1500000);
      expect(rows[1].type, TxType.expense);
      expect(rows[1].amount, 25000);
    });
  });

  group('Budget & ReportExporter', () {
    test('BudgetRepository recommends 7 balanced categories', () {
      final recs = BudgetRepository.recommend(2000000);
      expect(recs.length, 7);
      expect(recs.first.amount, 600000);
    });

    test('ReportExporter generates CSV and JSON', () {
      final tx = TransactionModel(
        id: 1,
        userId: 1,
        accountId: 1,
        categoryId: 1,
        type: TxType.expense,
        amount: 20000,
        transactionDate: DateTime(2026, 11, 20),
        description: 'Makan siang',
        createdAt: DateTime(2026, 11, 20),
      );
      final cats = {
        1: const CategoryModel(
          id: 1,
          userId: 1,
          name: 'Makan',
          type: CategoryType.expense,
          icon: 'restaurant',
          colorIndex: 0,
        ),
      };
      final csv = ReportExporter.toCsv(
        transactions: [tx],
        categoryById: cats,
        accountNames: const {1: 'Tunai'},
      );
      final json = ReportExporter.toJson(
        userName: 'Budi',
        transactions: [tx],
        categoryById: cats,
        accountNames: const {1: 'Tunai'},
      );
      expect(csv, contains('Makan,Tunai,20000,Makan siang'));
      expect(json, contains('"totalExpense": 20000'));
    });

    test('ReportExporter generates valid single and multi-page PDF bytes', () {
      final cats = {
        1: const CategoryModel(
          id: 1,
          userId: 1,
          name: 'Makan',
          type: CategoryType.expense,
          icon: 'restaurant',
          colorIndex: 0,
        ),
      };
      final txs = List.generate(
        26,
        (i) => TransactionModel(
          id: i + 1,
          userId: 1,
          accountId: 1,
          categoryId: 1,
          type: TxType.expense,
          amount: 15000 + (i * 500),
          transactionDate: DateTime(2026, 11, 20),
          description: 'Item $i',
          createdAt: DateTime(2026, 11, 20),
        ),
      );

      final pdfBytes = ReportExporter.toPdfBytes(
        userName: 'Siti Mahasiswa',
        transactions: txs,
        categoryById: cats,
        accountNames: const {1: 'DANA'},
        exportedAt: DateTime(2026, 11, 25, 10, 30),
      );
      final pdfText = latin1.decode(pdfBytes);

      expect(pdfText.startsWith('%PDF-1.4\n'), isTrue);
      expect(pdfText.trimRight().endsWith('%%EOF'), isTrue);
      expect(pdfText, contains('Budgetin Aja - Laporan Keuangan'));
      expect(pdfText, contains('Siti Mahasiswa'));
      expect(pdfText, contains('Halaman 2 dari 2'));
    });
  });

  group('NotificationService', () {
    test('persists scheduled daily reminder time and today dismissal', () async {
      SharedPreferences.setMockInitialValues({});
      expect(await NotificationService.getReminderTime(), (20, 0));

      await NotificationService.setReminderTime(21, 30);
      expect(await NotificationService.getReminderTime(), (21, 30));

      final day = DateTime(2026, 11, 25);
      expect(await NotificationService.isReminderDismissedToday(day), isFalse);
      await NotificationService.dismissReminderToday(day);
      expect(await NotificationService.isReminderDismissedToday(day), isTrue);

      expect(await NotificationService.isIncomeReminderEnabled(), isFalse);
      await NotificationService.setIncomeReminderEnabled(true);
      expect(await NotificationService.isIncomeReminderEnabled(), isTrue);
      await NotificationService.setIncomeReminderTime(8, 15);
      expect(await NotificationService.getIncomeReminderTime(), (8, 15));
    });
  });

  group('GeminiTransactionService', () {
    test('formats voice transcript with local parser fallback when API key is empty',
        () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final res = await GeminiTransactionService.formatVoiceTranscript(
        'Beli kopi susu dua puluh lima ribu pakai DANA',
        availableCategories: const ['Makan', 'Ngopi'],
        availableAccounts: const ['Tunai', 'DANA'],
      );
      expect(res, isNotNull);
      expect(res!.usedCloudAi, isFalse);
      expect(res.draft.amount, 25000);
      expect(res.draft.type, TxType.expense);
      expect(res.draft.suggestedCategoryKeyword, 'ngopi');
      expect(res.draft.suggestedAccountKeyword, 'dana');
    });

    test('returns null for empty voice transcript', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final res = await GeminiTransactionService.formatVoiceTranscript('   ');
      expect(res, isNull);
    });

    test('formats receipt text with local parser fallback when API key is empty',
        () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final res = await GeminiTransactionService.formatReceipt(
        ocrText: 'WARTEG BAHARI\nTotal Bayar Rp 18.000\nQRIS DANA',
        availableCategories: const ['Makan', 'Ngopi'],
        availableAccounts: const ['Tunai', 'DANA'],
      );
      expect(res, isNotNull);
      expect(res!.usedCloudAi, isFalse);
      expect(res.draft.amount, 18000);
      expect(res.draft.type, TxType.expense);
      expect(res.draft.suggestedAccountKeyword, 'dana');
    });
  });

  group('VercelBlobService', () {
    test('uploads proof image via custom Vercel endpoint and returns URL', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final mockClient = MockClient((req) async {
        expect(req.method, 'POST');
        expect(req.url.toString(), 'https://example.vercel.app/api/upload-proof');
        final payload = jsonDecode(req.body) as Map<String, dynamic>;
        expect(payload['fileName'], 'bukti.png');
        expect(payload['mimeType'], 'image/png');
        return http.Response(
          jsonEncode({'url': 'https://abc.public.blob.vercel-storage.com/bukti-123.png'}),
          200,
        );
      });

      final url = await VercelBlobService.uploadProofDataUrl(
        dataUrl: 'data:image/png;base64,iVBORw0KGgo=',
        fileName: 'bukti.png',
        uploadEndpointOverride: 'https://example.vercel.app/api/upload-proof',
        client: mockClient,
      );
      expect(url, 'https://abc.public.blob.vercel-storage.com/bukti-123.png');
    });

    test('uploads proof image directly to Vercel Blob API with token', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final mockClient = MockClient((req) async {
        expect(req.method, 'PUT');
        expect(req.headers['Authorization'], 'Bearer test_rw_token');
        expect(req.headers['x-content-type'], 'image/jpeg');
        return http.Response(
          jsonEncode({'url': 'https://abc.public.blob.vercel-storage.com/bukti-456.jpg'}),
          200,
        );
      });

      final url = await VercelBlobService.uploadProofDataUrl(
        dataUrl: 'data:image/jpeg;base64,/9j/4AAQ',
        fileName: 'bukti.jpg',
        tokenOverride: 'test_rw_token',
        client: mockClient,
      );
      expect(url, 'https://abc.public.blob.vercel-storage.com/bukti-456.jpg');
    });
  });

  group('SubscriptionPlanInfo', () {
    test('defines Rp10.000 monthly and Rp60.000 for 180 days', () {
      final monthly = SubscriptionPlanInfo.byId('MONTHLY');
      final semester = SubscriptionPlanInfo.byId('SEMESTER');
      expect(monthly.price, 10000);
      expect(monthly.durationDays, 30);
      expect(semester.price, 60000);
      expect(semester.durationDays, 180);
    });
  });

  group('SubscriptionRepository AI quota and 30-day trial', () {
    test('FREE tier has 0/0 quota, TRIAL has 5/5 for 30 days, PREMIUM has 50/50', () async {
      SharedPreferences.setMockInitialValues({});
      final db = AppDatabase.instance;
      await db.ensureInitialized();
      db.users.clear();

      final now = DateTime(2026, 12, 10, 12, 0);
      final user = AppUser(
        id: db.nextId('users'),
        name: 'Quota Tester',
        email: 'quota@kampus.ac.id',
        passwordHash: hashPasswordSync('123456'),
        onboarded: true,
        monthlyIncome: 1500000,
        moneySources: const [],
        financialGoals: const [],
        dailyReminder: false,
        privacyConsentAccepted: true,
        subscriptionTier: SubscriptionTier.free.code,
        trialUsed: false,
        aiQuotaUsedToday: 0,
        createdAt: now,
      );
      db.users.add(user);

      final repo = SubscriptionRepository(db);

      // FREE: 0/0
      expect(SubscriptionRepository.dailyQuotaLimit(user, now), 0);
      expect(SubscriptionRepository.remainingQuotaToday(user, now), 0);
      final freeAttempt = repo.consumeAiQuota(user.id, now);
      expect(freeAttempt.allowed, isFalse);
      expect(freeAttempt.limit, 0);
      expect(freeAttempt.remaining, 0);

      // Activate 30-day trial -> 5/5
      repo.activateFreeTrial(user.id, now);
      final trialUser = db.users.firstWhere((u) => u.id == user.id);
      expect(SubscriptionRepository.effectiveTier(trialUser, now), SubscriptionTier.trial);
      expect(SubscriptionRepository.trialDaysRemaining(trialUser, now), 30);
      expect(SubscriptionRepository.dailyQuotaLimit(trialUser, now), 5);
      expect(SubscriptionRepository.remainingQuotaToday(trialUser, now), 5);

      for (var i = 1; i <= 5; i++) {
        final res = repo.consumeAiQuota(user.id, now);
        expect(res.allowed, isTrue);
        expect(res.usedToday, i);
        expect(res.limit, 5);
        expect(res.remaining, 5 - i);
      }
      final trialExhausted = repo.consumeAiQuota(user.id, now);
      expect(trialExhausted.allowed, isFalse);
      expect(trialExhausted.limit, 5);
      expect(trialExhausted.remaining, 0);

      // Expired after 30 days -> back to FREE 0/0
      final after30Days = now.add(const Duration(days: 30, minutes: 1));
      expect(SubscriptionRepository.effectiveTier(trialUser, after30Days), SubscriptionTier.free);
      expect(SubscriptionRepository.dailyQuotaLimit(trialUser, after30Days), 0);

      // Paid PREMIUM -> 50/50
      final premUser = trialUser.copyWith(
        subscriptionTier: SubscriptionTier.premium.code,
        premiumExpiresAt: now.add(const Duration(days: 30)),
      );
      expect(SubscriptionRepository.dailyQuotaLimit(premUser, now), 50);
    });
  });
}

