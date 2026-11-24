import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:keuangan_app/core/utils/format.dart';
import 'package:keuangan_app/core/utils/validators.dart';
import 'package:keuangan_app/data/app_database.dart';
import 'package:keuangan_app/data/subscription_repository.dart';
import 'package:keuangan_app/domain/forecast.dart';
import 'package:keuangan_app/domain/insight.dart';
import 'package:keuangan_app/services/ai/receipt_parser.dart';
import 'package:keuangan_app/services/ai/voice_transaction_parser.dart';
import 'package:keuangan_app/services/export/report_exporter.dart';
import 'package:keuangan_app/services/sync/bank_statement_parser.dart';
import 'package:keuangan_app/services/sync/notification_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Format & Validators', () {
    test('formats Indonesian rupiah and compact numbers correctly', () {
      expect(Format.rupiah(1500000), 'Rp1.500.000');
      expect(Format.rupiah(-25000), '-Rp25.000');
      expect(Format.compact(1500000), '1,5jt');
      expect(Format.compact(50000), '50rb');
      expect(Format.shortDate(DateTime(2026, 11, 23)), '23 Nov');
    });

    test('parses numeric amounts from formatted strings', () {
      expect(Validators.parseInt('Rp 1.250.000'), 1250000);
      expect(Validators.amount('0'), isNotNull);
      expect(Validators.amount('50000'), isNull);
    });
  });

  group('ForecastCalculator', () {
    test('calculates safe daily limit and positive projection', () {
      final ForecastResult res = ForecastCalculator.calculate(
        balance: 1500000,
        now: DateTime(2026, 11, 16), // 15 remaining days in Nov (30 days)
        monthExpense: 640000, // 40k/day avg
        monthIncome: 2500000,
        budgetUsage: 50,
      );
      expect(res.remainingDays, 15);
      expect(res.dailyLimit, 100000);
      expect(res.willRunOut, isFalse);
      expect(res.status, HealthStatus.safe);
    });

    test('flags risk when spending exceeds remaining balance', () {
      final ForecastResult res = ForecastCalculator.calculate(
        balance: 200000,
        now: DateTime(2026, 11, 10),
        monthExpense: 1000000,
        monthIncome: 1500000,
        budgetUsage: 105,
      );
      expect(res.willRunOut, isTrue);
      expect(res.runOutDate, isNotNull);
      expect(res.status, HealthStatus.risk);
    });
  });

  group('NotificationParser & BankStatementParser', () {
    test('parses e-wallet expense notification', () {
      final ParsedNotification? parsed = NotificationParser.parse(
        title: 'DANA',
        body: 'Kamu telah membayar Rp25.000 ke Kopi Kenangan',
      );
      expect(parsed, isNotNull);
      expect(parsed!.sourceApp, 'DANA');
      expect(parsed.amount, 25000);
      expect(parsed.type, TxType.expense);
      expect(parsed.suggestedAccountType, AccountType.eWallet);
      expect(parsed.suggestedCategoryKeyword, 'ngopi');
    });

    test('parses incoming bank transfer notification', () {
      final ParsedNotification? parsed = NotificationParser.parse(
        title: 'BCA Mobile',
        body: 'Dana masuk: Berhasil menerima transfer Rp500.000 dari MAMA',
      );
      expect(parsed, isNotNull);
      expect(parsed!.sourceApp, 'BCA');
      expect(parsed.amount, 500000);
      expect(parsed.type, TxType.income);
      expect(parsed.suggestedAccountType, AccountType.bank);
    });

    test('parses CSV bank statement lines', () {
      final List<ParsedStatementItem> items = BankStatementParser.parseText(
        '10/10/2026, QRIS Kopi Kenangan, 25000, DB\n'
        '15/10/2026, Kiriman Bulanan Ortu, 1500000, CR\n',
      );
      expect(items.length, 2);
      expect(items[0].amount, 25000);
      expect(items[0].type, TxType.expense);
      expect(items[1].amount, 1500000);
      expect(items[1].type, TxType.income);
    });
  });

  group('ReceiptParser & VoiceTransactionParser', () {
    test('extracts merchant, total, date, and account hint from OCR text', () {
      final ParsedReceiptDraft? draft = ReceiptParser.parse(
        'KOPI KENANGAN KAMPUS\n'
        '23/11/2026\n'
        'Subtotal 22.000\n'
        'Total Bayar 24.000\n'
        'Kembalian 6.000\n'
        'Pembayaran QRIS DANA',
      );
      expect(draft, isNotNull);
      expect(draft!.description, 'KOPI KENANGAN KAMPUS');
      expect(draft.amount, 24000);
      expect(draft.date, DateTime(2026, 11, 23));
      expect(draft.suggestedCategoryKeyword, 'ngopi');
      expect(draft.suggestedAccountKeyword, 'dana');
    });

    test('parses Indonesian spoken numbers and expense cues', () {
      final ParsedVoiceDraft? draft = VoiceTransactionParser.parse(
        'Beli ayam geprek lima belas ribu pakai QRIS',
        now: DateTime(2026, 11, 23),
      );
      expect(draft, isNotNull);
      expect(draft!.amount, 15000);
      expect(draft.type, TxType.expense);
      expect(draft.suggestedCategoryKeyword, 'makan');
      expect(draft.suggestedAccountKeyword, 'dana');
    });

    test('parses Indonesian income speech with juta scale', () {
      final ParsedVoiceDraft? draft = VoiceTransactionParser.parse(
        'Terima kiriman orang tua satu juta lima ratus ribu ke BCA',
        now: DateTime(2026, 11, 23),
      );
      expect(draft, isNotNull);
      expect(draft!.amount, 1500000);
      expect(draft.type, TxType.income);
      expect(draft.suggestedAccountKeyword, 'bca');
    });
  });

  group('ReportExporter', () {
    test('generates escaped CSV and valid JSON summary', () {
      final Map<int, Category> cats = <int, Category>{
        1: const Category(
          id: 1,
          userId: 1,
          name: 'Makan',
          type: 'EXPENSE',
          icon: 'restaurant',
          colorIndex: 0,
        ),
      };
      final Map<int, String> accs = <int, String>{1: 'Tunai'};
      final List<Transaction> txs = <Transaction>[
        Transaction(
          id: 10,
          userId: 1,
          accountId: 1,
          categoryId: 1,
          type: TxType.expense.value,
          amount: 25000,
          transactionDate: DateTime(2026, 11, 23),
          description: 'Bakso, Es Teh',
          createdAt: DateTime(2026, 11, 23),
        ),
      ];

      final String csv = ReportExporter.toCsv(
        transactions: txs,
        categoryById: cats,
        accountNames: accs,
      );
      expect(csv, contains('Tanggal,Tipe,Kategori,Akun,Nominal,Catatan'));
      expect(csv, contains('"Bakso, Es Teh"'));

      final String jsonStr = ReportExporter.toJson(
        userName: 'Budi',
        transactions: txs,
        categoryById: cats,
        accountNames: accs,
      );
      final Map<String, dynamic> decoded =
          jsonDecode(jsonStr) as Map<String, dynamic>;
      expect(decoded['app'], 'Budgetin Aja');
      expect((decoded['summary'] as Map<String, dynamic>)['totalExpense'], 25000);
    });
  });

  group('SubscriptionRepository (Trial, Quota, Admin Verify & KPI)', () {
    test('enforces 1x 7-day trial, AI quota limits, and Admin approval', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final AppDatabase db = AppDatabase();
      await db.ensureInitialized();
      final SubscriptionRepository repo = SubscriptionRepository(db);

      final User demo = db.users.first;
      final DateTime now = DateTime(2026, 11, 23, 10, 0);

      // Free tier starts with 5/day AI quota
      expect(SubscriptionRepository.dailyQuotaLimit(demo, now: now), 5);
      for (int i = 0; i < 5; i++) {
        final QuotaConsumeResult res = await repo.consumeAiQuota(demo.id, now: now);
        expect(res.allowed, isTrue);
      }
      final QuotaConsumeResult sixth = await repo.consumeAiQuota(demo.id, now: now);
      expect(sixth.allowed, isFalse);

      // Activate 7-day trial -> quota increases to 50/day and second activation fails
      await repo.activateFreeTrial(demo.id, now: now);
      final User afterTrial = db.users.firstWhere((User u) => u.id == demo.id);
      expect(SubscriptionRepository.hasPremiumAccess(afterTrial, now: now), isTrue);
      expect(SubscriptionRepository.dailyQuotaLimit(afterTrial, now: now), 50);
      await expectLater(
        repo.activateFreeTrial(demo.id, now: now),
        throwsA(isA<StateError>()),
      );

      // Submit payment proof -> Pending -> Admin approves -> Premium active & audit log created
      final PaymentSubmission sub = await repo.submitPaymentProof(
        userId: demo.id,
        plan: SubscriptionPlan.monthly,
        paymentMethod: 'QRIS Statis',
        proofImageDataUrl: 'receipt://TEST-001|Budi|Rp19.000|QRIS',
        proofFileName: 'test.png',
        now: now,
      );
      expect(sub.status, PaymentStatus.pending.value);

      await repo.approveSubmission(sub.id, now: now);
      final User afterApprove = db.users.firstWhere((User u) => u.id == demo.id);
      expect(
        SubscriptionRepository.effectiveTier(afterApprove, now: now),
        SubscriptionTier.premium,
      );
      expect(
        db.verificationLogs.any((VerificationAuditLog l) => l.submissionId == sub.id),
        isTrue,
      );

      final SubscriptionKpiSummary kpi = repo.computeKpiSummary(now: now);
      expect(kpi.trialToPremiumConversionPercent, greaterThanOrEqualTo(10));
    });
  });

  group('InsightEngine', () {
    test('prioritizes warning insights for over-budget and low accounts', () {
      final List<Insight> insights = InsightEngine.generate(
        const InsightInput(
          monthExpense: 1200000,
          prevMonthExpense: 900000,
          byCategoryNow: <int, int>{1: 600000},
          byCategoryPrev: <int, int>{1: 300000},
          budgetOver: <({int categoryId, String name, int budget, int actual})>[
            (categoryId: 1, name: 'Makan', budget: 500000, actual: 600000),
          ],
          weekdayExpense: 800000,
          weekendExpense: 400000,
          weekdayCount: 10,
          weekendCount: 4,
          todayExpense: 80000,
          dailyLimit: 50000,
          dailyLimitExceeded: true,
          lowAccounts: <({String name, int balance, bool isNegative})>[
            (name: 'DANA', balance: -15000, isNegative: true),
          ],
        ),
        <int, String>{1: 'Makan'},
      );
      expect(insights.length, greaterThanOrEqualTo(3));
      expect(insights.first.severity, InsightSeverity.warning);
    });
  });
}
