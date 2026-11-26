import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/expressive_motion.dart';
import 'core/widgets/expressive_shapes.dart';
import 'data/app_database.dart';
import 'data/providers.dart';
import 'features/accounts/accounts_screen.dart';
import 'features/admin/admin_screen.dart';
import 'features/analytics/analytics_screen.dart';
import 'features/auth/auth_screen.dart';
import 'features/budget/budget_screen.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/subscription/subscription_screen.dart';
import 'features/sync/sync_hub_screen.dart';
import 'features/transactions/transactions_screen.dart';

class _RouterNotifier extends ChangeNotifier {
  void ping() => notifyListeners();
}

class BudgetinAjaApp extends ConsumerStatefulWidget {
  const BudgetinAjaApp({super.key});

  @override
  ConsumerState<BudgetinAjaApp> createState() => _BudgetinAjaAppState();
}

class _BudgetinAjaAppState extends ConsumerState<BudgetinAjaApp> {
  bool _ready = false;
  late final _RouterNotifier _routerNotifier;
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _routerNotifier = _RouterNotifier();
    _router = GoRouter(
      initialLocation: '/home',
      refreshListenable: _routerNotifier,
      redirect: (context, state) {
        final userId = ref.read(currentUserIdProvider);
        final user = ref.read(currentUserProvider);
        final loc = state.matchedLocation;

        if (userId == null || user == null) {
          return loc == '/auth' ? null : '/auth';
        }
        if (!user.onboarded) {
          return loc == '/onboarding' ? null : '/onboarding';
        }
        if (loc == '/auth' || loc == '/onboarding' || loc == '/') {
          return '/home';
        }
        return null;
      },
      routes: [
        GoRoute(
          path: '/auth',
          pageBuilder: (context, state) => expressiveRoutePage(
            key: state.pageKey,
            child: const AuthScreen(),
          ),
        ),
        GoRoute(
          path: '/onboarding',
          pageBuilder: (context, state) => expressiveRoutePage(
            key: state.pageKey,
            child: const OnboardingScreen(),
          ),
        ),
        ShellRoute(
          builder: (context, state, child) => _AppShell(
            location: state.matchedLocation,
            child: child,
          ),
          routes: [
            GoRoute(
              path: '/home',
              pageBuilder: (context, state) => expressiveTabPage(
                key: state.pageKey,
                child: const DashboardScreen(),
              ),
            ),
            GoRoute(
              path: '/transactions',
              pageBuilder: (context, state) => expressiveTabPage(
                key: state.pageKey,
                child: const TransactionsScreen(),
              ),
            ),
            GoRoute(
              path: '/budget',
              pageBuilder: (context, state) => expressiveTabPage(
                key: state.pageKey,
                child: const BudgetScreen(),
              ),
            ),
            GoRoute(
              path: '/analytics',
              pageBuilder: (context, state) => expressiveTabPage(
                key: state.pageKey,
                child: const AnalyticsScreen(),
              ),
            ),
            GoRoute(
              path: '/profile',
              pageBuilder: (context, state) => expressiveTabPage(
                key: state.pageKey,
                child: const ProfileScreen(),
              ),
            ),
          ],
        ),
        GoRoute(
          path: '/transactions/accounts',
          pageBuilder: (context, state) => expressiveRoutePage(
            key: state.pageKey,
            child: const _WidePageWrapper(child: AccountsScreen()),
          ),
        ),
        GoRoute(
          path: '/sync',
          pageBuilder: (context, state) => expressiveRoutePage(
            key: state.pageKey,
            child: const _WidePageWrapper(child: SyncHubScreen()),
          ),
        ),
        GoRoute(
          path: '/subscription',
          pageBuilder: (context, state) => expressiveRoutePage(
            key: state.pageKey,
            child: const _WidePageWrapper(child: SubscriptionScreen()),
          ),
        ),
        GoRoute(
          path: '/admin',
          pageBuilder: (context, state) => expressiveRoutePage(
            key: state.pageKey,
            child: const _WidePageWrapper(child: AdminScreen()),
          ),
        ),
      ],
    );
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    await AppDatabase.instance.ensureInitialized();
    await ref.read(firebaseSyncProvider.notifier).initialize();

    final authRepo = ref.read(authRepoProvider);
    var userId = ref.read(currentUserIdProvider);
    userId ??= await authRepo.restoreSession();

    if (!mounted) return;
    ref.read(currentUserIdProvider.notifier).state = userId;
    setState(() => _ready = true);
  }

  @override
  void dispose() {
    _router.dispose();
    _routerNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int?>(currentUserIdProvider, (_, __) => _routerNotifier.ping());
    ref.listen<AppUser?>(currentUserProvider, (_, __) => _routerNotifier.ping());

    if (!_ready) {
      return MaterialApp(
        title: 'Budgetin Aja',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: const Scaffold(
          backgroundColor: AppColors.background,
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 68,
                  height: 68,
                  child: Material(
                    color: Colors.transparent,
                    shape: ScallopedShapeBorder(lobes: 8, depth: 0.095),
                    clipBehavior: Clip.antiAlias,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [AppColors.primary, AppColors.tertiary],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Icon(
                        Icons.account_balance_wallet_outlined,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                  ),
                ),
                SizedBox(height: 16),
                Text(
                  'Budgetin Aja',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 16),
                ExpressiveLoadingIndicator(size: 52),
              ],
            ),
          ),
        ),
      );
    }

    return MaterialApp.router(
      title: 'Budgetin Aja',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      routerConfig: _router,
    );
  }
}

class _WidePageWrapper extends StatelessWidget {
  const _WidePageWrapper({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.background,
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: child,
      ),
    );
  }
}

class _AppShell extends StatelessWidget {
  const _AppShell({required this.location, required this.child});

  final String location;
  final Widget child;

  static const List<({String path, String label, IconData icon, IconData activeIcon})> _tabs = [
    (
      path: '/home',
      label: 'Beranda',
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
    ),
    (
      path: '/transactions',
      label: 'Transaksi',
      icon: Icons.receipt_long_outlined,
      activeIcon: Icons.receipt_long_rounded,
    ),
    (
      path: '/budget',
      label: 'Budget',
      icon: Icons.pie_chart_outline,
      activeIcon: Icons.pie_chart_rounded,
    ),
    (
      path: '/analytics',
      label: 'Laporan',
      icon: Icons.bar_chart_outlined,
      activeIcon: Icons.bar_chart_rounded,
    ),
    (
      path: '/profile',
      label: 'Profil',
      icon: Icons.person_outline,
      activeIcon: Icons.person_rounded,
    ),
  ];

  int get _selectedIndex {
    final idx = _tabs.indexWhere((t) => location.startsWith(t.path));
    return idx >= 0 ? idx : 0;
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 768;

    if (isWide) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (idx) => context.go(_tabs[idx].path),
              extended: MediaQuery.of(context).size.width >= 1080,
              backgroundColor: AppColors.surface,
              indicatorColor: AppColors.primarySoft,
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 44,
                      height: 44,
                      child: Material(
                        color: Colors.transparent,
                        shape: const ScallopedShapeBorder(lobes: 8, depth: 0.095),
                        clipBehavior: Clip.antiAlias,
                        child: Ink(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [AppColors.primary, AppColors.tertiary],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: const Icon(
                            Icons.account_balance_wallet_outlined,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                    if (MediaQuery.of(context).size.width >= 1080) ...[
                      const SizedBox(width: 10),
                      const Text(
                        'Budgetin Aja',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              destinations: _tabs
                  .map(
                    (t) => NavigationRailDestination(
                      icon: Icon(t.icon),
                      selectedIcon: Icon(t.activeIcon),
                      label: Text(t.label),
                    ),
                  )
                  .toList(),
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: child,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: child,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          boxShadow: [
            BoxShadow(
              color: Color(0x0A0F172A),
              blurRadius: 16,
              offset: Offset(0, -4),
            ),
          ],
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (idx) => context.go(_tabs[idx].path),
          destinations: _tabs
              .map(
                (t) => NavigationDestination(
                  icon: Icon(t.icon),
                  selectedIcon: Icon(t.activeIcon, color: AppColors.primary),
                  label: t.label,
                ),
              )
              .toList(),
        ),
      ),
    );
  }
}
