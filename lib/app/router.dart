import 'package:budgetme/features/auth/presentation/pages/forgot_password_page.dart';
import 'package:budgetme/features/auth/presentation/pages/otp_page.dart';
import 'package:budgetme/features/auth/presentation/pages/register_page.dart';
import 'package:budgetme/features/budgets/presentation/pages/budget_plan_page.dart';
import 'package:budgetme/features/categories/presentation/pages/categories_page.dart';
import 'package:budgetme/features/exports/presentation/pages/export_page.dart';
import 'package:budgetme/features/groups/presentation/pages/groups_page.dart';
import 'package:budgetme/features/home/presentation/pages/home_page.dart';
import 'package:budgetme/features/icons/presentation/pages/icon_manager_page.dart';
import 'package:budgetme/features/investments/presentation/pages/investments_page.dart';
import 'package:budgetme/features/loans/presentation/pages/loans_page.dart';
import 'package:budgetme/features/notifications/presentation/pages/notifications_page.dart';
import 'package:budgetme/features/onboarding/presentation/pages/onboarding_page.dart';
import 'package:budgetme/features/reports/presentation/pages/reports_page.dart';
import 'package:budgetme/features/sync/presentation/pages/sync_status_page.dart';
import 'package:budgetme/features/transactions/presentation/pages/add_expense_page.dart';
import 'package:budgetme/features/transactions/presentation/pages/transactions_page.dart';
import 'package:budgetme/features/users/presentation/pages/profile_page.dart';
import 'package:go_router/go_router.dart';

final GoRouter appRouter = GoRouter(
  initialLocation: '/',
  routes: <RouteBase>[
    GoRoute(
      path: '/',
      name: 'onboarding',
      builder: (context, state) => const OnboardingPage(),
    ),
    GoRoute(
      path: '/register',
      name: 'register',
      builder: (context, state) => const RegisterPage(),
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
      builder: (context, state) => const BudgetPlanPage(),
    ),
    GoRoute(
      path: '/add-expense',
      name: 'add-expense',
      builder: (context, state) => const AddExpensePage(),
    ),
    GoRoute(
      path: '/transactions',
      name: 'transactions',
      builder: (context, state) => const TransactionsPage(),
    ),
    GoRoute(
      path: '/sync-status',
      name: 'sync-status',
      builder: (context, state) => const SyncStatusPage(),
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
      path: '/loans',
      name: 'loans',
      builder: (context, state) => const LoansPage(),
    ),
    GoRoute(
      path: '/groups',
      name: 'groups',
      builder: (context, state) => const GroupsPage(),
    ),
    GoRoute(
      path: '/categories',
      name: 'categories',
      builder: (context, state) => const CategoriesPage(),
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
      path: '/icon-manager',
      name: 'icon-manager',
      builder: (context, state) => const IconManagerPage(),
    ),
  ],
);
