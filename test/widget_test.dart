import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keuangan_app/core/theme/app_theme.dart';
import 'package:keuangan_app/data/app_database.dart';
import 'package:keuangan_app/data/providers.dart';
import 'package:keuangan_app/features/admin/admin_screen.dart';
import 'package:keuangan_app/features/auth/auth_screen.dart';
import 'package:keuangan_app/features/dashboard/dashboard_screen.dart';
import 'package:keuangan_app/features/subscription/subscription_screen.dart';
import 'package:keuangan_app/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('AuthScreen renders Budgetin Aja login and registration toggle', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const AuthScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Budgetin Aja'), findsOneWidget);
    expect(find.text('Masuk ke akun'), findsOneWidget);
    expect(find.text('Coba Akun Demo'), findsOneWidget);

    await tester.tap(find.text('Belum punya akun? Daftar'));
    await tester.pumpAndSettle();

    expect(find.text('Buat akun baru'), findsOneWidget);
    expect(find.text('Nama lengkap'), findsOneWidget);
  });

  testWidgets('BudgetinAjaApp boots cleanly', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(const ProviderScope(child: BudgetinAjaApp()));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();

    expect(find.text('Budgetin Aja'), findsOneWidget);
  });

  testWidgets(
    'Dashboard opens Privacy Consent -> Pindai Struk -> Layar Verifikasi',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final AppDatabase db = AppDatabase();
      await db.ensureInitialized();
      final int demoId = db.users.first.id;

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            appDatabaseProvider.overrideWithValue(db),
            currentUserProvider.overrideWith(
              (Ref ref) => CurrentUserNotifier()..setId(demoId),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const DashboardScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pindai Struk'), findsOneWidget);
      expect(find.text('Catat Suara'), findsOneWidget);

      await tester.ensureVisible(find.text('Pindai Struk'));
      await tester.tap(find.text('Pindai Struk'));
      await tester.pumpAndSettle();

      expect(find.text('Persetujuan Privasi Fitur AI'), findsOneWidget);
      await tester.tap(find.text('Saya Setuju & Lanjutkan'));
      await tester.pumpAndSettle();

      expect(find.text('Teks Hasil OCR Lokal'), findsOneWidget);
      await tester.tap(find.text('Struk Kopi Kenangan'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Proses ke Layar Verifikasi'));
      await tester.tap(find.text('Proses ke Layar Verifikasi'));
      await tester.pumpAndSettle();

      expect(find.text('Layar Verifikasi Transaksi'), findsOneWidget);
      expect(find.text('Simpan Transaksi'), findsOneWidget);
    },
  );

  testWidgets(
    'SubscriptionScreen activates 7-day trial and AdminScreen approves queue',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final AppDatabase db = AppDatabase();
      await db.ensureInitialized();
      final int demoId = db.users.first.id;

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            appDatabaseProvider.overrideWithValue(db),
            currentUserProvider.overrideWith(
              (Ref ref) => CurrentUserNotifier()..setId(demoId),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const SubscriptionScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Langganan & Kuota AI'), findsOneWidget);
      expect(find.text('Aktifkan Uji Coba Gratis 7 Hari'), findsOneWidget);

      await tester.tap(find.text('Aktifkan Uji Coba Gratis 7 Hari'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Uji Coba (sisa 7 hari)'), findsOneWidget);
      expect(find.text('Kuota AI: 50/50'), findsOneWidget);

      // Pump AdminScreen on same DB to verify seeded pending submission approval
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            appDatabaseProvider.overrideWithValue(db),
            currentUserProvider.overrideWith(
              (Ref ref) => CurrentUserNotifier()..setId(demoId),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const AdminScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Panel Verifikasi Admin'), findsOneWidget);
      expect(find.text('Siti Aminah'), findsOneWidget);
      await tester.tap(find.text('Setujui & Aktifkan'));
      await tester.pumpAndSettle();

      expect(find.text('Antrean (0)'), findsOneWidget);
    },
  );
}
