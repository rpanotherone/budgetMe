import 'dart:io';

import 'package:spenticals/core/theme/app_theme.dart';
import 'package:spenticals/core/security/secure_storage_provider.dart';
import 'package:spenticals/features/auth/application/auth_session_controller.dart';
import 'package:spenticals/features/users/data/user_profile.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'auth_fakes.dart';
import 'categories_fakes.dart';
import 'groups_fakes.dart';
import 'home_fakes.dart';
import 'investments_fakes.dart';
import 'rules_fakes.dart';
import 'loans_fakes.dart';
import 'notifications_fakes.dart';
import 'plans_fakes.dart';
import 'transactions_fakes.dart';

const _stubPaths = <String>[
  '/home',
  '/budget-plan',
  '/add-expense',
  '/transactions',
  '/sync-status',
  '/notifications',
  '/investments',
  '/loans',
  '/groups',
  '/groups/new',
  '/groups/join',
  '/groups/:id',
  '/groups/:id/members',
  '/categories',
  '/categories/:id/edit',
  '/reports',
  '/export',
  '/insights',
  '/rules',
  '/recurring',
  '/receipt',
  '/group-split',
  '/profile',
];

/// Loads the real Roboto (from the Flutter SDK cache) so text metrics match devices; the default test font (Ahem)
/// is far wider and makes overflow tests meaningless. Returns false when the SDK fonts cannot be found.
Future<bool> loadRoboto() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return false;
  final dir = Directory('$root/bin/cache/artifacts/material_fonts');
  if (!dir.existsSync()) return false;
  final loader = FontLoader('Roboto');
  var any = false;
  for (final f in dir.listSync().whereType<File>()) {
    final name = f.uri.pathSegments.last;
    if (name.startsWith('roboto-') &&
        name.endsWith('.ttf') &&
        !name.contains('italic')) {
      loader.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      any = true;
    }
  }
  if (any) await loader.load();
  final icons = File(
      '$root/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
  if (icons.existsSync()) {
    final iconLoader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
    await iconLoader.load();
  }
  return any;
}

const testUser = UserProfile(
  id: '1',
  email: 'ada@example.com',
  fullName: 'Ada Lovelace',
);

class FakeSession extends AuthSessionController {
  FakeSession([this.profile = testUser]);
  final UserProfile? profile;

  @override
  Future<UserProfile?> build() async => profile;
}

/// A router with [page] at [path] and a labelled stub ("ROUTE:/x") for every other app path, so navigation
/// (go / push / pop) can be asserted without the real pages.
GoRouter harnessRouter(String path, Widget page,
    {List<String> initial = const []}) {
  return GoRouter(
    initialLocation: path,
    routes: <RouteBase>[
      GoRoute(path: path, builder: (_, __) => page),
      for (final p in _stubPaths)
        if (p != path)
          GoRoute(
            path: p,
            builder: (_, __) => Scaffold(body: Center(child: Text('ROUTE:$p'))),
          ),
    ],
  );
}

/// Pumps [page] at [path] on a [size] logical-pixel screen with [textScale]. Overflow exceptions that come from the
/// test font (Ahem is far wider than the real font) are NOT swallowed here: call [drainOverflow] when wanted.
Future<GoRouter> pumpAppPage(
  WidgetTester tester,
  String path,
  Widget page, {
  Size size = const Size(430, 932),
  double textScale = 1.0,
  List<Override> overrides = const [],
  bool settle = true,
  FakeSecureStorage? storage,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final router = harnessRouter(path, page);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        authSessionControllerProvider.overrideWith(() => FakeSession()),
        secureStorageProvider.overrideWithValue(storage ?? FakeSecureStorage()),
        ...groupsOverrides(),
        ...categoriesOverrides(),
        ...plansOverrides(),
        ...transactionsOverrides(),
        ...homeOverrides(),
        ...notificationsOverrides(),
        ...loansOverrides(),
        ...investmentsOverrides(),
      ...rulesOverrides(),
        ...overrides,
      ],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: theme ?? buildDarkTheme(),
        routerConfig: router,
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  return router;
}

/// Drops any pending RenderFlex overflow exceptions and returns how many there were.
int drainOverflow(WidgetTester tester) {
  var n = 0;
  while (tester.takeException() != null) {
    n++;
  }
  return n;
}
