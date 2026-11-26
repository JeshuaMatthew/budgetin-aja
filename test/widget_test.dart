import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budgetin_aja/app.dart';
import 'package:budgetin_aja/core/theme/app_colors.dart';
import 'package:budgetin_aja/core/theme/app_theme.dart';
import 'package:budgetin_aja/core/widgets/common.dart';
import 'package:budgetin_aja/core/widgets/expressive_shapes.dart';
import 'package:budgetin_aja/data/app_database.dart';
import 'package:budgetin_aja/data/default_categories.dart';
import 'package:budgetin_aja/features/onboarding/onboarding_screen.dart';

Future<void> _pumpExpressiveFrames(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
  await tester.pump(const Duration(milliseconds: 250));
}

void main() {
  testWidgets(
      'ExpressiveLoadingIndicator, ExpressiveWavyProgress, Cards & Buttons render across frames',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const ExpressiveLoadingIndicator(size: 56),
                const SizedBox(height: 16),
                const ExpressiveLoadingIndicator(size: 36, color: AppColors.risk),
                const SizedBox(height: 16),
                const ExpressiveWavyProgress(value: 0.65, color: AppColors.primary),
                const SizedBox(height: 16),
                const ExpressiveWavyProgress(value: null, color: AppColors.tertiary),
                const SizedBox(height: 16),
                AppCard(
                  onTap: () {},
                  child: const Text('Kartu Ekspresif'),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () {},
                  child: const Text('Tombol Ekspresif'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 220));
    }
    expect(find.byType(ExpressiveLoadingIndicator), findsNWidgets(2));
    expect(find.byType(ExpressiveWavyProgress), findsNWidgets(2));
    expect(find.text('Kartu Ekspresif'), findsOneWidget);
    expect(find.text('Tombol Ekspresif'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('BudgetinAjaApp boots to AuthScreen cleanly', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const ProviderScope(child: BudgetinAjaApp()));
    await _pumpExpressiveFrames(tester);
    await tester.pumpAndSettle();

    expect(find.text('Budgetin Aja'), findsOneWidget);
    expect(find.text('Coba Akun Contoh'), findsNothing);
    expect(find.text('Masuk'), findsWidgets);
    expect(find.byType(TextField), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('OnboardingScreen presents 5 steps starting with intro', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: OnboardingScreen()),
      ),
    );
    await _pumpExpressiveFrames(tester);

    expect(find.text('1 / 5'), findsOneWidget);
    expect(find.text('1. Foto Struk Belanja'), findsOneWidget);
    expect(find.text('2. Catat Pakai Suara'), findsOneWidget);

    await tester.tap(find.text('Lanjut'));
    await _pumpExpressiveFrames(tester);

    expect(find.text('2 / 5'), findsOneWidget);
    expect(find.text('Lagi sibuk apa sekarang?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Signed-in user navigates all tabs cleanly on desktop and mobile',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase.instance;
    await db.ensureInitialized();
    final testUser = AppUser(
      id: db.nextId('users'),
      name: 'Nadia Putri',
      email: 'nadia@kampus.ac.id',
      passwordHash: hashPasswordSync('rahasia123'),
      onboarded: true,
      status: 'Mahasiswa',
      monthlyIncome: 2500000,
      moneySources: const ['Orang tua'],
      financialGoals: const ['Menabung'],
      dailyReminder: true,
      privacyConsentAccepted: false,
      subscriptionTier: SubscriptionTier.free.code,
      trialUsed: false,
      aiQuotaUsedToday: 0,
      createdAt: DateTime.now(),
    );
    db.users.add(testUser);
    for (final spec in kDefaultCategories) {
      db.categories.add(
        CategoryModel(
          id: db.nextId('categories'),
          userId: testUser.id,
          name: spec.name,
          type: spec.type,
          icon: spec.icon,
          colorIndex: spec.colorIndex,
        ),
      );
    }

    await tester.pumpWidget(const ProviderScope(child: BudgetinAjaApp()));
    await _pumpExpressiveFrames(tester);
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'nadia@kampus.ac.id');
    await tester.enterText(fields.at(1), 'rahasia123');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Masuk'));
    await _pumpExpressiveFrames(tester);

    // Dashboard
    expect(find.text('Beranda'), findsWidgets);
    expect(tester.takeException(), isNull);

    // Navigate through tabs on desktop NavigationRail
    for (final label in ['Transaksi', 'Budget', 'Laporan', 'Profil']) {
      await tester.tap(find.text(label).first);
      await _pumpExpressiveFrames(tester);
      expect(tester.takeException(), isNull, reason: 'Mobile tab: $label');
    }

    // Switch to mobile viewport and verify bottom NavigationBar
    tester.view.physicalSize = const Size(390, 844);
    await _pumpExpressiveFrames(tester);
    for (final label in ['Beranda', 'Transaksi', 'Budget', 'Laporan', 'Profil']) {
      await tester.tap(find.text(label).last);
      await _pumpExpressiveFrames(tester);
      expect(tester.takeException(), isNull);
    }
  });
}

