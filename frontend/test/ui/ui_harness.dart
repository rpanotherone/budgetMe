import 'dart:io';

import 'package:spenticals/core/security/secure_storage_provider.dart';
import 'package:spenticals/core/theme/app_theme.dart';
import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/features/auth/application/auth_session_controller.dart';
import 'package:spenticals/features/auth/data/auth_repository.dart';
import 'package:spenticals/features/auth/presentation/pages/forgot_password_page.dart';
import 'package:spenticals/features/auth/presentation/pages/otp_page.dart';
import 'package:spenticals/features/auth/presentation/pages/register_page.dart';
import 'package:spenticals/features/budgets/presentation/pages/budget_plan_page.dart';
import 'package:spenticals/features/categories/presentation/pages/categories_page.dart';
import 'package:spenticals/features/exports/presentation/pages/export_page.dart';
import 'package:spenticals/features/groups/presentation/pages/create_group_page.dart';
import 'package:spenticals/features/groups/presentation/pages/group_detail_page.dart';
import 'package:spenticals/features/groups/presentation/pages/group_members_page.dart';
import 'package:spenticals/features/groups/presentation/pages/groups_page.dart';
import 'package:spenticals/features/groups/presentation/pages/join_group_page.dart';
import 'package:spenticals/features/home/presentation/pages/home_page.dart';
import 'package:spenticals/features/icons/presentation/pages/icon_manager_page.dart';
import 'package:spenticals/features/investments/presentation/pages/investments_page.dart';
import 'package:spenticals/features/loans/presentation/pages/loans_page.dart';
import 'package:spenticals/features/notifications/presentation/pages/notifications_page.dart';
import 'package:spenticals/features/onboarding/presentation/pages/onboarding_page.dart';
import 'package:spenticals/features/reports/presentation/pages/reports_page.dart';
import 'package:spenticals/features/sync/presentation/pages/sync_status_page.dart';
import 'package:spenticals/features/transactions/presentation/pages/add_expense_page.dart';
import 'package:spenticals/features/transactions/presentation/pages/transactions_page.dart';
import 'package:spenticals/features/users/data/user_profile.dart';
import 'package:spenticals/features/recurring/presentation/pages/recurring_page.dart';
import 'package:spenticals/features/users/presentation/pages/profile_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/auth_fakes.dart';
import '../support/categories_fakes.dart';
import '../support/groups_fakes.dart';
import '../support/home_fakes.dart';
import '../support/investments_fakes.dart';
import '../support/rules_fakes.dart';
import '../support/loans_fakes.dart';
import '../support/notifications_fakes.dart';
import '../support/plans_fakes.dart';
import '../support/transactions_fakes.dart';

/// Every screen of the app (router.dart minus the splash), keyed by route.
final Map<String, Widget Function()> allScreens = <String, Widget Function()>{
  '/': () => const OnboardingPage(),
  '/register': () => const RegisterPage(),
  '/otp': () => const OtpPage(),
  '/forgot-password': () => const ForgotPasswordPage(),
  '/home': () => const HomePage(),
  '/budget-plan': () => const BudgetPlanPage(),
  '/add-expense': () => const AddExpensePage(),
  '/transactions': () => const TransactionsPage(),
  '/sync-status': () => const SyncStatusPage(),
  '/notifications': () => const NotificationsPage(),
  '/investments': () => const InvestmentsPage(),
  '/loans': () => const LoansPage(),
  '/groups': () => const GroupsPage(),
  '/groups/new': () => const CreateGroupPage(),
  '/groups/join': () => const JoinGroupPage(),
  '/groups/g-family': () => const GroupDetailPage(groupId: 'g-family'),
  '/groups/g-family/members': () =>
      const GroupMembersPage(groupId: 'g-family'),
  '/categories': () => const CategoriesPage(),
  '/reports': () => const ReportsPage(),
  '/export': () => const ExportPage(),
  '/categories/sys-groceries/edit': () => const IconManagerPage(categoryId: 'sys-groceries'),
  '/profile': () => const ProfilePage(),
  '/recurring': () => const RecurringPage(),
};

const UserProfile testUser = UserProfile(
  id: '1',
  email: 'ada@example.com',
  fullName: 'Ada Lovelace',
  phone: '+911234567890',
);

class SignedInSession extends AuthSessionController {
  @override
  Future<UserProfile?> build() async => testUser;
}

class NoSession extends AuthSessionController {
  @override
  Future<UserProfile?> build() async => null;
}

/// True when the real Roboto font could be loaded. With it, text metrics match the app; without it the test
/// font (Ahem) is much wider and overflow results are meaningless, so layout assertions are skipped.
bool robotoLoaded = false;

File? _first(List<String> paths) {
  for (final p in paths) {
    final f = File(p);
    if (f.existsSync()) {
      return f;
    }
  }
  return null;
}

Future<void> loadRoboto() async {
  final root =
      Platform.environment['FLUTTER_ROOT'] ?? r'C:\Users\rpano\flutter';
  final dir = '$root/bin/cache/artifacts/material_fonts';
  final reg = _first(<String>['$dir/Roboto-Regular.ttf', '$dir/roboto-regular.ttf']);
  final bold = _first(<String>['$dir/Roboto-Bold.ttf', '$dir/roboto-bold.ttf']);
  if (reg == null || bold == null) {
    return;
  }
  final loader = FontLoader('Roboto')
    ..addFont(Future<ByteData>.value(ByteData.sublistView(reg.readAsBytesSync())))
    ..addFont(
        Future<ByteData>.value(ByteData.sublistView(bold.readAsBytesSync())));
  await loader.load();
  final icons = _first(<String>[
    '$dir/MaterialIcons-Regular.otf',
    '$dir/materialicons-regular.otf'
  ]);
  if (icons != null) {
    final l = FontLoader('MaterialIcons')
      ..addFont(
          Future<ByteData>.value(ByteData.sublistView(icons.readAsBytesSync())));
    await l.load();
  }
  robotoLoaded = true;
}

class UiErrors {
  final List<FlutterErrorDetails> all = <FlutterErrorDetails>[];
  List<String> get messages =>
      all.map((e) => e.exceptionAsString().split('\n').first).toList();
  List<String> get overflows =>
      messages.where((m) => m.contains('overflowed')).toList();
  List<String> get others =>
      messages.where((m) => !m.contains('overflowed')).toList();
}

class UiApp {
  UiApp(this.tester, this.errors, this._prev, this.router);
  final WidgetTester tester;
  final UiErrors errors;
  final void Function(FlutterErrorDetails)? _prev;
  final GoRouter router;

  /// Restores the framework error handler; must be called before the test body ends.
  void finish() {
    FlutterError.onError = _prev;
  }
}

/// Pumps [initial] inside a GoRouter that knows every screen (so in-app navigation works). Framework errors
/// (RenderFlex overflow, exceptions) are collected in [UiApp.errors] instead of failing the test.
Future<UiApp> pumpUi(
  WidgetTester tester,
  String initial, {
  double width = 390,
  double height = 844,
  double textScale = 1.0,
  bool signedIn = true,
  double dpr = 1.0,
  double bottomInset = 0,
}) async {
  tester.view.physicalSize = Size(width * dpr, height * dpr);
  tester.view.devicePixelRatio = dpr;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  if (bottomInset > 0) {
    tester.view.viewInsets = FakeViewPadding(bottom: bottomInset * dpr);
  }
  addTearDown(() {
    tester.view.reset();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
  final errors = UiErrors();
  final prev = FlutterError.onError;
  FlutterError.onError = (d) => errors.all.add(d);
  _restoreHandler = () => FlutterError.onError = prev;
  final repo = FakeAuthRepository();
  final router = GoRouter(
    initialLocation: initial,
    routes: <RouteBase>[
      for (final e in allScreens.entries)
        GoRoute(path: e.key, builder: (_, __) => e.value()),
      GoRoute(
          path: '/login',
          builder: (_, __) => const RegisterPage(startInLoginMode: true)),
    ],
  );
  await tester.pumpWidget(ProviderScope(
    overrides: [
      authRepositoryProvider.overrideWithValue(repo),
      // fixed clock: time-dependent text (greeting, month) must not make goldens flaky
      clockProvider.overrideWithValue(() => DateTime(2026, 11, 28, 20)),
      ...groupsOverrides(),
      ...categoriesOverrides(),
      ...plansOverrides(),
      ...transactionsOverrides(),
      ...homeOverrides(),
      ...notificationsOverrides(),
      ...loansOverrides(),
      ...investmentsOverrides(),
      ...rulesOverrides(),
      secureStorageProvider.overrideWithValue(FakeSecureStorage()),
      authSessionControllerProvider
          .overrideWith(() => signedIn ? SignedInSession() : NoSession()),
    ],
    child: MaterialApp.router(
      routerConfig: router,
      theme: buildDarkTheme(),
      debugShowCheckedModeBanner: false,
    ),
  ));
  await settle(tester);
  return UiApp(tester, errors, prev, router);
}

/// A bounded replacement for pumpAndSettle that survives endless animations (progress indicators).
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Flattened semantics nodes of the current tree (call after `tester.ensureSemantics()`).
List<SemanticsNode> semanticsNodes(WidgetTester tester) {
  final out = <SemanticsNode>[];
  void walk(SemanticsNode n) {
    out.add(n);
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  walk(tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!);
  return out;
}

/// Absolute rect of a semantics node in logical px.
Rect absoluteRect(SemanticsNode node) {
  var rect = node.rect;
  SemanticsNode? n = node;
  while (n != null) {
    final t = n.transform;
    if (t != null) {
      rect = MatrixUtils.transformRect(t, rect);
    }
    n = n.parent;
  }
  return rect;
}

bool isTappable(SemanticsNode n) {
  final d = n.getSemanticsData();
  return d.hasAction(SemanticsAction.tap) &&
      !n.isInvisible &&
      !n.isMergedIntoParent;
}

/// Restores the framework error handler FIRST (the test binding verifies it) and then asserts the screen produced
/// no RenderFlex overflow and no other framework error.
void expectClean(UiApp app, String reason) {
  app.finish();
  expect(app.errors.overflows, isEmpty, reason: 'overflow: $reason');
  expect(app.errors.others, isEmpty, reason: 'errors: $reason');
}

void Function()? _restoreHandler;

/// testWidgets that always restores FlutterError.onError (the binding verifies it) even when an assertion throws.
void uiTest(
  String name,
  Future<void> Function(WidgetTester tester) body, {
  bool skip = false,
}) {
  testWidgets(name, skip: skip, (tester) async {
    try {
      await body(tester);
    } finally {
      _restoreHandler?.call();
      _restoreHandler = null;
    }
  });
}
