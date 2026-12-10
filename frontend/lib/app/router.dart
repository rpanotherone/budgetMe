import 'package:spenticals/features/legal/presentation/pages/privacy_policy_page.dart';
import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/features/local_profiles/presentation/pages/go_online_page.dart';
import 'package:spenticals/core/ui/coming_soon_page.dart';
import 'package:spenticals/features/auth/presentation/pages/forgot_password_page.dart';
import 'package:spenticals/features/local_profiles/presentation/pages/data_security_page.dart';
import 'package:spenticals/features/local_profiles/presentation/pages/profile_picker_page.dart';
import 'package:spenticals/features/auth/presentation/pages/otp_page.dart';
import 'package:spenticals/features/auth/presentation/pages/register_page.dart';
import 'package:spenticals/features/budgets/presentation/pages/budget_plan_page.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/categories/presentation/pages/categories_page.dart';
import 'package:spenticals/features/exports/presentation/pages/export_page.dart';
import 'package:spenticals/features/groups/presentation/pages/create_group_page.dart';
import 'package:spenticals/features/groups/presentation/pages/group_detail_page.dart';
import 'package:spenticals/features/groups/presentation/pages/group_members_page.dart';
import 'package:spenticals/features/splits/presentation/pages/split_form_page.dart';
import 'package:spenticals/features/splits/presentation/pages/splits_page.dart';
import 'package:spenticals/features/groups/presentation/pages/join_group_page.dart';
import 'package:spenticals/features/groups/presentation/pages/groups_page.dart';
import 'package:spenticals/features/insights/presentation/pages/insights_page.dart';
import 'package:spenticals/features/recurring/presentation/pages/recurring_page.dart';
import 'package:spenticals/features/recurring/presentation/pages/recurring_form_page.dart';
import 'package:spenticals/features/rules/presentation/pages/rule_form_page.dart';
import 'package:spenticals/features/rules/presentation/pages/rules_page.dart';
import 'package:spenticals/features/home/presentation/pages/home_layout_page.dart';
import 'package:spenticals/features/home/presentation/pages/home_page.dart';
import 'package:spenticals/features/icons/presentation/pages/icon_manager_page.dart';
import 'package:spenticals/features/investments/presentation/pages/investment_form_page.dart';
import 'package:spenticals/features/investments/presentation/pages/investments_page.dart';
import 'package:spenticals/features/loans/presentation/pages/loan_form_page.dart';
import 'package:spenticals/features/loans/presentation/pages/loans_page.dart';
import 'package:spenticals/features/notifications/presentation/pages/notifications_page.dart';
import 'package:spenticals/features/onboarding/presentation/pages/onboarding_page.dart';
import 'package:spenticals/features/reports/presentation/pages/reports_page.dart';
import 'package:spenticals/features/sync/presentation/pages/sync_status_page.dart';
import 'package:spenticals/features/notifications/presentation/pages/notification_settings_page.dart';
import 'package:spenticals/features/transactions/presentation/pages/add_expense_page.dart';
import 'package:spenticals/features/transactions/presentation/pages/transactions_page.dart';
import 'package:spenticals/features/users/presentation/pages/profile_page.dart';
import 'package:spenticals/features/auth/application/auth_session_controller.dart';
import 'package:spenticals/features/onboarding/data/onboarding_storage.dart';
import 'package:spenticals/features/splash/presentation/pages/splash_page.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

const String splashPath = '/splash';

/// Local-first entry: profile picker and PIN (DATA_SOURCE=local).
const String profilesPath = '/profiles';

/// MVP launch gate: a screen that still runs on sample data shows "coming soon" unless SHOW_SAMPLE_SCREENS is set.
Widget _gated(String title, Widget page) =>
    showSampleScreens ? page : ComingSoonPage(title: title);

const Set<String> publicPaths = <String>{
  '/',
  '/register',
  '/otp',
  '/forgot-password',
};

/// Pure redirect rule, kept separate so it can be unit tested.
/// Returns null when no redirect is needed.
String? resolveRedirect({
  required String location,
  required bool sessionLoading,
  required bool authenticated,
  required bool onboardingSeen,
  bool sessionKeptOffline = false,
  String? fullLocation,
  String? from,
  bool localMode = false,
}) {
  // The privacy policy is readable in every state (signed out, locked, loading).
  if (location == '/privacy') {
    return null;
  }
  if (localMode) {
    // Local-first: no onboarding or server auth. Signed in = an unlocked profile; everything else is the picker.
    if (!authenticated) {
      return location == profilesPath ? null : profilesPath;
    }
    return location == profilesPath || location == splashPath || location == '/'
        ? '/home'
        : null;
  }
  if (sessionLoading) {
    if (location == splashPath) {
      return null;
    }
    // Remember where the user was heading (a web reload / deep link, e.g. /register?mode=login) so it can be
    // restored once the session is known.
    if (fullLocation != null && location != '/') {
      return '$splashPath?from=${Uri.encodeQueryComponent(fullLocation)}';
    }
    return splashPath;
  }
  if (location == splashPath) {
    final target = _safeFrom(from);
    if (target != null) {
      final path = Uri.parse(target).path;
      final redirected = resolveRedirect(
        location: path,
        sessionLoading: false,
        authenticated: authenticated,
        onboardingSeen: onboardingSeen,
        sessionKeptOffline: sessionKeptOffline,
        fullLocation: target,
      );
      return redirected ?? target;
    }
    if (authenticated) {
      return '/home';
    }
    return _entry(onboardingSeen, sessionKeptOffline);
  }
  final isPublic = publicPaths.contains(location);
  if (authenticated && isPublic) {
    // After a login that happened on the offline-retry screen, continue to where the user was heading.
    final target = _safeFrom(from);
    if (target != null && !publicPaths.contains(Uri.parse(target).path)) {
      return target;
    }
    return '/home';
  }
  if (!authenticated && !isPublic) {
    return _entry(
      onboardingSeen,
      sessionKeptOffline,
      // Remember the protected page only for the offline case (tokens are kept, so Retry can still succeed).
      sessionKeptOffline ? _safeFrom(fullLocation) : null,
    );
  }
  return null;
}

/// Where an unauthenticated user goes: onboarding on first run, else the login form (when a session is being kept
/// because the server is unreachable, carrying the page they wanted so Retry/login can return to it) or register.
String _entry(bool onboardingSeen, bool sessionKeptOffline, [String? target]) {
  if (!onboardingSeen) {
    return '/';
  }
  if (!sessionKeptOffline) {
    return '/register';
  }
  return target == null
      ? loginPath
      : '$loginPath&from=${Uri.encodeQueryComponent(target)}';
}


/// Only in-app absolute paths are honoured as a post-splash target.
String? _safeFrom(String? from) {
  if (from == null || !from.startsWith('/') || from.startsWith('//')) {
    return null;
  }
  final path = Uri.tryParse(from)?.path;
  if (path == null || path == splashPath) {
    return null;
  }
  return from;
}

final Provider<GoRouter> routerProvider = Provider<GoRouter>((Ref ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(
    authSessionControllerProvider,
    (previous, next) => refresh.value++,
  );
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    initialLocation: splashPath,
    refreshListenable: refresh,
    redirect: (BuildContext context, GoRouterState state) async {
      final session = ref.read(authSessionControllerProvider);
      final loading = session.isLoading && !session.hasValue;
      final authenticated = session.valueOrNull != null;
      final seen = loading
          ? false
          : await ref.read(onboardingStorageProvider).hasSeenOnboarding();
      return resolveRedirect(
        location: state.uri.path,
        sessionLoading: loading,
        authenticated: authenticated,
        onboardingSeen: seen,
        sessionKeptOffline: ref.read(sessionKeptOfflineProvider),
        fullLocation: state.uri.toString(),
        from: state.uri.queryParameters['from'],
        localMode: ref.read(profileAppProvider),
      );
    },
    routes: <RouteBase>[
      GoRoute(
        path: splashPath,
        name: 'splash',
        builder: (context, state) => const SplashPage(),
      ),
      GoRoute(
        path: '/go-online',
        name: 'go-online',
        builder: (context, state) => const GoOnlinePage(),
      ),
      GoRoute(
        path: '/data-security',
        name: 'data-security',
        builder: (context, state) => const DataSecurityPage(),
      ),
      GoRoute(
        path: profilesPath,
        name: 'profiles',
        builder: (context, state) => const ProfilePickerPage(),
      ),
      GoRoute(
        path: '/',
        name: 'onboarding',
        builder: (context, state) => const OnboardingPage(),
      ),
      GoRoute(
        path: '/register',
        name: 'register',
        builder: (context, state) => RegisterPage(
          startInLoginMode: state.uri.queryParameters['mode'] == 'login' ||
              state.extra == registerLoginExtra,
        ),
      ),
      GoRoute(
        path: '/otp',
        name: 'otp',
        builder: (context, state) => const OtpPage(),
      ),
      GoRoute(
        path: '/forgot-password',
        name: 'forgot-password',
        builder: (context, state) => const ForgotPasswordPage(),
      ),
      GoRoute(
        path: '/profile',
        name: 'profile',
        builder: (context, state) => const ProfilePage(),
      ),
      GoRoute(
        path: '/home',
        name: 'home',
        builder: (context, state) => const HomePage(),
      ),
      GoRoute(
        path: '/budget-plan',
        name: 'budget-plan',
        builder: (context, state) => BudgetPlanPage(
          step: state.uri.queryParameters['step'],
        ),
      ),
      GoRoute(
        path: '/add-expense',
        name: 'add-expense',
        builder: (context, state) => AddExpensePage(
          initialType: state.uri.queryParameters['type'] == 'income'
              ? CategoryType.income
              : CategoryType.expense,
        ),
      ),
      GoRoute(
        path: '/transactions',
        name: 'transactions',
        builder: (context, state) => const TransactionsPage(),
      ),
      GoRoute(
        path: '/privacy',
        name: 'privacy',
        builder: (context, state) => const PrivacyPolicyPage(),
      ),
      GoRoute(
        path: '/sync-status',
        name: 'sync-status',
        builder: (context, state) => const SyncStatusPage(),
      ),
      GoRoute(
        path: '/notification-settings',
        name: 'notification-settings',
        builder: (context, state) => const NotificationSettingsPage(),
      ),
      GoRoute(
        path: '/notifications',
        name: 'notifications',
        builder: (context, state) => const NotificationsPage(),
      ),
      GoRoute(
        path: '/investments',
        name: 'investments',
        builder: (context, state) => const InvestmentsPage(),
      ),
      GoRoute(
        path: '/investments/new',
        name: 'investment-new',
        builder: (context, state) => const InvestmentFormPage(),
      ),
      GoRoute(
        path: '/loans',
        name: 'loans',
        builder: (context, state) => const LoansPage(),
      ),
      GoRoute(
        path: '/loans/new',
        name: 'loan-new',
        builder: (context, state) => const LoanFormPage(),
      ),
      GoRoute(
        path: '/groups',
        name: 'groups',
        builder: (context, state) => const GroupsPage(),
      ),
      // Static segments come before the :id routes so /groups/new and /groups/join are never read as a group id.
      GoRoute(
        path: '/groups/new',
        name: 'group-create',
        builder: (context, state) => const CreateGroupPage(),
      ),
      GoRoute(
        path: '/groups/join',
        name: 'group-join',
        builder: (context, state) => JoinGroupPage(
          key: ValueKey<String?>(state.uri.queryParameters['code']),
          initialCode: state.uri.queryParameters['code'],
        ),
      ),
      GoRoute(
        path: '/groups/:id',
        name: 'group-detail',
        builder: (context, state) =>
            GroupDetailPage(groupId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/groups/:id/members',
        name: 'group-members',
        builder: (context, state) =>
            GroupMembersPage(groupId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/groups/:id/splits',
        name: 'group-splits',
        builder: (context, state) => SplitsPage(groupId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/groups/:id/splits/new',
        name: 'split-new',
        builder: (context, state) => SplitFormPage(groupId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/home-layout',
        name: 'home-layout',
        builder: (context, state) => const HomeLayoutPage(),
      ),
      GoRoute(
        path: '/categories',
        name: 'categories',
        builder: (context, state) => const CategoriesPage(),
      ),
      // The category being edited travels as the :id path parameter (never as an object), so the screen deep links.
      GoRoute(
        path: '/categories/:id/edit',
        name: 'category-edit',
        builder: (context, state) =>
            IconManagerPage(categoryId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/reports',
        name: 'reports',
        builder: (context, state) => const ReportsPage(),
      ),
      GoRoute(
        path: '/export',
        name: 'export',
        builder: (context, state) => const ExportPage(),
      ),
      GoRoute(
        path: '/recurring',
        name: 'recurring',
        builder: (context, state) => const RecurringPage(),
      ),
      GoRoute(
        path: '/recurring/new',
        name: 'recurring-new',
        builder: (context, state) => const RecurringFormPage(),
      ),
      GoRoute(
        path: '/rules',
        name: 'rules',
        builder: (context, state) => const RulesPage(),
      ),
      GoRoute(
        path: '/rules/new',
        name: 'rule-new',
        builder: (context, state) => const RuleFormPage(),
      ),
      GoRoute(
        path: '/insights',
        name: 'insights',
        builder: (context, state) => _gated('Insights', const InsightsPage()),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
