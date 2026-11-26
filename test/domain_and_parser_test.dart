import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budgetin_aja/data/app_database.dart';
import 'package:budgetin_aja/data/budget_repository.dart';
import 'package:budgetin_aja/domain/forecast.dart';
import 'package:budgetin_aja/domain/insight.dart';
import 'package:budgetin_aja/notifications/notification_service.dart';
import 'package:budgetin_aja/services/ai/gemini_transaction_service.dart';
import 'package:budgetin_aja/services/ai/receipt_parser.dart';
import 'package:budgetin_aja/services/ai/voice_transaction_parser.dart';
import 'package:budgetin_aja/services/export/report_exporter.dart';
import 'package:budgetin_aja/services/sync/bank_statement_parser.dart';
import 'package:budgetin_aja/services/sync/notification_parser.dart';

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
}

