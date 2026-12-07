import 'dart:async';

import 'package:spenticals/core/theme/app_theme.dart';
import 'package:spenticals/features/groups/data/group_failure.dart';
import 'package:spenticals/features/groups/data/group_models.dart';
import 'package:spenticals/features/groups/data/mock_groups_repository.dart';
import 'package:spenticals/features/groups/presentation/pages/create_group_page.dart';
import 'package:spenticals/features/groups/presentation/pages/group_detail_page.dart';
import 'package:spenticals/features/groups/presentation/pages/group_members_page.dart';
import 'package:spenticals/features/groups/presentation/pages/groups_page.dart';
import 'package:spenticals/features/groups/presentation/pages/join_group_page.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/groups_fakes.dart';
import '../../support/page_harness.dart';

/// A repository whose reads wait for [gate], to show the loading state.
class _Gated extends MockGroupsRepository {
  final Completer<void> gate = Completer<void>();

  @override
  Future<List<Group>> list() async {
    await gate.future;
    return super.list();
  }

  @override
  Future<Group> get(String id) async {
    await gate.future;
    return super.get(id);
  }

  @override
  Future<List<GroupMember>> members(String id) async {
    await gate.future;
    return super.members(id);
  }
}

/// The server refuses with 403 on rotate (the role changed since the screen loaded).
class _RoleChanged extends MockGroupsRepository {
  @override
  Future<InviteRotation> rotateInvite(String id) async {
    throw const GroupForbiddenFailure(
        'You do not have permission to do this in this group');
  }
}

const _big = Size(430, 2400);

Future<GoRouter> _pump(
  WidgetTester tester,
  String path,
  Widget page, {
  MockGroupsRepository? repo,
  Size size = _big,
  bool light = false,
  double textScale = 1.0,
  bool settle = true,
}) async {
  final router = await pumpAppPage(tester, path, page,
      size: size,
      textScale: textScale,
      settle: settle,
      theme: light ? buildLightTheme() : buildDarkTheme(),
      overrides: groupsOverrides(repo));
  return router;
}

Future<void> _tapText(WidgetTester tester, String text) async {
  final f = find.text(text);
  await tester.ensureVisible(f.first);
  await tester.tap(f.first);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadRoboto);

  group('Groups list', () {
    testWidgets('loading shows the skeleton', (tester) async {
      final repo = _Gated();
      await _pump(tester, '/groups', const GroupsPage(),
          repo: repo, settle: false);
      await tester.pump();
      expect(find.byType(BmLoading), findsOneWidget);
      repo.gate.complete();
      await tester.pumpAndSettle();
      expect(find.byType(BmLoading), findsNothing);
      expect(find.text('Sharma family'), findsOneWidget);
    });

    for (final light in <bool>[false, true]) {
      testWidgets(
          'data: role badges, member counts, personal marked'
          ' (${light ? 'light' : 'dark'})', (tester) async {
        await _pump(tester, '/groups', const GroupsPage(), light: light);
        expect(drainOverflow(tester), 0);
        expect(find.text('Personal'), findsOneWidget);
        expect(find.text('Personal group | only you'), findsOneWidget);
        expect(find.text('3 members | Family'), findsNWidgets(2));
        expect(find.text('8 members | Business'), findsOneWidget);
        expect(find.text('Admin'), findsNWidgets(2));
        expect(find.text('Editor'), findsOneWidget);
        expect(find.text('Viewer'), findsOneWidget);
        expect(find.byTooltip('Create group'), findsOneWidget);
        expect(find.text('Join with a code'), findsOneWidget);
        expect(find.text('Split an expense'), findsOneWidget);
      });
    }

    testWidgets('personal group comes first as the API sorts it',
        (tester) async {
      await _pump(tester, '/groups', const GroupsPage());
      final personal = tester.getTopLeft(find.text('Personal')).dy;
      final family = tester.getTopLeft(find.text('Sharma family')).dy;
      expect(personal, lessThan(family));
    });

    testWidgets('empty state offers to create and to join', (tester) async {
      await _pump(tester, '/groups', const GroupsPage(),
          repo: MockGroupsRepository(groups: <Group>[]));
      expect(find.text('No groups yet'), findsOneWidget);
      expect(find.text('Join with a code'), findsOneWidget);
      await _tapText(tester, 'Create group');
      expect(find.text('ROUTE:/groups/new'), findsOneWidget);
    });

    testWidgets('error shows the message and Retry reloads', (tester) async {
      final repo = MockGroupsRepository.failing(const GroupUnavailableFailure(
          'Could not connect to the server. Check your internet connection.'));
      await _pump(tester, '/groups', const GroupsPage(), repo: repo);
      expect(find.textContaining('Could not connect'), findsOneWidget);
      repo.failure = null;
      repo.calls.clear();
      await _tapText(tester, 'Retry');
      expect(repo.calls, contains('list'));
      // The failing constructor starts with no groups: the empty state proves the retry succeeded.
      expect(find.text('No groups yet'), findsOneWidget);
    });

    testWidgets('pull to refresh reloads the list', (tester) async {
      final repo = MockGroupsRepository();
      await _pump(tester, '/groups', const GroupsPage(), repo: repo);
      final before = repo.calls.where((c) => c == 'list').length;
      await tester.drag(find.byType(ListView), const Offset(0, 1000));
      await tester.pumpAndSettle();
      expect(repo.calls.where((c) => c == 'list').length, before + 1);
    });

    testWidgets('a failed refresh keeps the list and says why', (tester) async {
      final repo = MockGroupsRepository();
      await _pump(tester, '/groups', const GroupsPage(), repo: repo);
      repo.failure = const GroupUnavailableFailure('Server is busy.');
      await tester.drag(find.byType(ListView), const Offset(0, 1000));
      await tester.pumpAndSettle();
      expect(find.text('Sharma family'), findsOneWidget);
      expect(find.text('Server is busy.'), findsOneWidget);
    });

    testWidgets('cards, + and Join navigate', (tester) async {
      final router = await _pump(tester, '/groups', const GroupsPage());
      await tester.tap(find.bySemanticsLabel(RegExp('^Sharma family')));
      await tester.pumpAndSettle();
      expect(find.text('ROUTE:/groups/:id'), findsOneWidget);
      expect(router.canPop(), isTrue);
      router.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Create group'));
      await tester.pumpAndSettle();
      expect(find.text('ROUTE:/groups/new'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Join with a code'));
      await tester.pumpAndSettle();
      expect(find.text('ROUTE:/groups/join'), findsOneWidget);
    });
  });

  group('Create group', () {
    testWidgets('blank name shows the validation message and calls nothing',
        (tester) async {
      final repo = MockGroupsRepository();
      await _pump(tester, '/groups/new', const CreateGroupPage(), repo: repo);
      await _tapText(tester, 'Create group');
      expect(find.text('Enter a group name.'), findsOneWidget);
      expect(repo.calls.where((c) => c.startsWith('create')), isEmpty);
    });

    testWidgets('overlong and control-character names are rejected',
        (tester) async {
      final repo = MockGroupsRepository();
      await _pump(tester, '/groups/new', const CreateGroupPage(), repo: repo);
      await tester.enterText(find.byType(EditableText).first, 'x' * 101);
      await _tapText(tester, 'Create group');
      expect(find.text('Group name must be at most 100 characters.'),
          findsOneWidget);
      await tester.enterText(find.byType(EditableText).first, 'bad\u0007name');
      await _tapText(tester, 'Create group');
      expect(find.textContaining('control or invisible'), findsOneWidget);
      expect(repo.calls.where((c) => c.startsWith('create')), isEmpty);
    });

    testWidgets('creates a BUSINESS group and opens it', (tester) async {
      final repo = MockGroupsRepository();
      await _pump(tester, '/groups/new', const CreateGroupPage(), repo: repo);
      await tester.enterText(find.byType(EditableText).first, '  Acme Ltd ');
      await _tapText(tester, 'Business');
      await _tapText(tester, 'Create group');
      expect(repo.calls, contains('create:Acme Ltd:BUSINESS'));
      expect(find.text('ROUTE:/groups/:id'), findsOneWidget);
    });

    testWidgets('defaults to FAMILY', (tester) async {
      final repo = MockGroupsRepository();
      await _pump(tester, '/groups/new', const CreateGroupPage(), repo: repo);
      await tester.enterText(find.byType(EditableText).first, 'Home');
      await _tapText(tester, 'Create group');
      expect(repo.calls, contains('create:Home:FAMILY'));
    });

    testWidgets('a server 400 is shown in a banner', (tester) async {
      final repo = MockGroupsRepository()
        ..failure = const GroupValidationFailure('name must not be blank');
      await _pump(tester, '/groups/new', const CreateGroupPage(), repo: repo);
      await tester.enterText(find.byType(EditableText).first, 'Home');
      await _tapText(tester, 'Create group');
      expect(find.text('name must not be blank'), findsOneWidget);
      expect(find.text('Create group'), findsWidgets);
    });
  });

  group('Join group', () {
    testWidgets('blank code is caught before any request', (tester) async {
      final repo = MockGroupsRepository();
      await _pump(tester, '/groups/join', const JoinGroupPage(), repo: repo);
      await _tapText(tester, 'Join group');
      expect(find.text('Enter the invite code.'), findsOneWidget);
      expect(repo.calls.where((c) => c.startsWith('join')), isEmpty);
    });

    testWidgets('a valid code joins and opens the group', (tester) async {
      final repo = MockGroupsRepository(
          groups: <Group>[],
          joinCodes: const <String, String>{'K7M2QX9WH4TB': 'g-x'});
      await _pump(tester, '/groups/join', const JoinGroupPage(), repo: repo);
      await tester.enterText(find.byType(EditableText).first, 'k7m2-qx9w h4tb');
      await _tapText(tester, 'Join group');
      expect(repo.calls, contains('join:K7M2QX9WH4TB'));
      expect(find.text('ROUTE:/groups/:id'), findsOneWidget);
      expect(find.text('You joined Joined group.'), findsOneWidget);
    });

    testWidgets('already a member is said so', (tester) async {
      final repo = MockGroupsRepository(
          joinCodes: const <String, String>{'K7M2QX9WH4TB': 'g-family'});
      await _pump(tester, '/groups/join', const JoinGroupPage(), repo: repo);
      await tester.enterText(find.byType(EditableText).first, 'K7M2QX9WH4TB');
      await _tapText(tester, 'Join group');
      expect(find.text('You are already a member of Sharma family.'),
          findsOneWidget);
    });

    testWidgets('prefills from a ?code= deep link', (tester) async {
      await _pump(tester, '/groups/join',
          const JoinGroupPage(initialCode: 'k7m2qx9wh4tb'));
      expect(find.text('K7M2QX9WH4TB'), findsOneWidget);
    });

    testWidgets('a bad code gives a clear field error', (tester) async {
      await _pump(tester, '/groups/join', const JoinGroupPage());
      await tester.enterText(find.byType(EditableText).first, 'WRONGCODE');
      await _tapText(tester, 'Join group');
      expect(find.textContaining('not valid or is no longer active'),
          findsOneWidget);
      expect(find.text('Join group'), findsWidgets);
    });

    testWidgets('429 shows a countdown, then the button comes back',
        (tester) async {
      final repo = MockGroupsRepository()
        ..failure = const GroupRateLimitedFailure(
            'Too many attempts to join a group. Try again later.',
            retryAfterSeconds: 90);
      await _pump(tester, '/groups/join', const JoinGroupPage(), repo: repo);
      await tester.enterText(find.byType(EditableText).first, 'ABCDEFGH2345');
      await tester.tap(find.text('Join group'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Too many attempts to join a group.'), findsOneWidget);
      expect(find.text('Try again in 1:30'), findsOneWidget);
      expect(find.text('Join group'), findsNothing);
      await tester.pump(const Duration(seconds: 31));
      expect(find.text('Try again in 0:59'), findsOneWidget);
      await tester.pump(const Duration(seconds: 60));
      await tester.pump();
      expect(find.text('Join group'), findsOneWidget);
      expect(find.textContaining('Try again in'), findsNothing);
    });

    testWidgets('429 without Retry-After falls back to 15 minutes',
        (tester) async {
      final repo = MockGroupsRepository()
        ..failure = const GroupRateLimitedFailure('Slow down');
      await _pump(tester, '/groups/join', const JoinGroupPage(), repo: repo);
      await tester.enterText(find.byType(EditableText).first, 'ABCDEFGH2345');
      await tester.tap(find.text('Join group'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Try again in 15:00'), findsOneWidget);
      // Dispose the countdown timer before the test ends.
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('other failures show a banner', (tester) async {
      final repo = MockGroupsRepository()
        ..failure = const GroupUnavailableFailure('Server is busy.');
      await _pump(tester, '/groups/join', const JoinGroupPage(), repo: repo);
      await tester.enterText(find.byType(EditableText).first, 'ABCDEFGH2345');
      await _tapText(tester, 'Join group');
      expect(find.text('Server is busy.'), findsOneWidget);
    });
  });

  group('Group detail', () {
    Future<MockGroupsRepository> open(
      WidgetTester tester,
      String id, {
      MockGroupsRepository? repo,
      bool light = false,
    }) async {
      final r = repo ?? MockGroupsRepository();
      await _pump(tester, '/groups/$id', GroupDetailPage(groupId: id),
          repo: r, light: light);
      return r;
    }

    testWidgets('loading', (tester) async {
      final repo = _Gated();
      await _pump(tester, '/groups/g-family',
          const GroupDetailPage(groupId: 'g-family'),
          repo: repo, settle: false);
      await tester.pump();
      expect(find.byType(BmLoading), findsOneWidget);
      repo.gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('K7M2QX9WH4TB'), findsOneWidget);
    });

    testWidgets('error with Retry', (tester) async {
      final repo = MockGroupsRepository.failing(
          const GroupUnavailableFailure('Server is busy.'));
      await open(tester, 'g-family', repo: repo);
      expect(find.text('Server is busy.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    for (final light in <bool>[false, true]) {
      testWidgets(
          'ADMIN of a family group sees everything'
          ' (${light ? 'light' : 'dark'})', (tester) async {
        await open(tester, 'g-family', light: light);
        expect(drainOverflow(tester), 0);
        expect(find.text('K7M2QX9WH4TB'), findsOneWidget);
        expect(find.text('Copy code'), findsOneWidget);
        expect(find.text('New code'), findsOneWidget);
        expect(find.text('Leave group'), findsOneWidget);
        expect(find.text('Delete group'), findsOneWidget);
        expect(find.byTooltip('Rename group'), findsOneWidget);
        expect(find.text('Admin'), findsOneWidget);
        expect(find.text('3 members'), findsWidgets);
      });
    }

    testWidgets('EDITOR: no invite code, no delete, no rename; can leave',
        (tester) async {
      await open(tester, 'g-business');
      expect(find.text('Copy code'), findsNothing);
      expect(find.text('New code'), findsNothing);
      expect(find.text('Delete group'), findsNothing);
      expect(find.byTooltip('Rename group'), findsNothing);
      expect(find.text('Leave group'), findsOneWidget);
      expect(find.text('Editor'), findsOneWidget);
    });

    testWidgets('VIEWER: read-only apart from leave', (tester) async {
      await open(tester, 'g-flat');
      expect(find.text('Copy code'), findsNothing);
      expect(find.text('Delete group'), findsNothing);
      expect(find.byTooltip('Rename group'), findsNothing);
      expect(find.text('Leave group'), findsOneWidget);
      expect(find.text('Viewer'), findsOneWidget);
      expect(find.text('Members'), findsWidgets);
    });

    testWidgets('personal group: only rename, with an explanation',
        (tester) async {
      await open(tester, 'g-personal');
      expect(find.text('Leave group'), findsNothing);
      expect(find.text('Delete group'), findsNothing);
      expect(find.text('Copy code'), findsNothing);
      expect(find.byTooltip('Rename group'), findsOneWidget);
      expect(find.textContaining('cannot be shared, left or deleted'),
          findsOneWidget);
    });

    testWidgets('copy puts the code on the clipboard', (tester) async {
      final copied = <String>[];
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      await open(tester, 'g-family');
      await _tapText(tester, 'Copy code');
      expect(copied, <String>['K7M2QX9WH4TB']);
      expect(find.text('Invite code copied.'), findsOneWidget);
    });

    testWidgets('rotate asks first, then shows the new code', (tester) async {
      final repo = await open(tester, 'g-family');
      await _tapText(tester, 'New code');
      expect(find.text('Get a new invite code?'), findsOneWidget);
      await _tapText(tester, 'Cancel');
      expect(repo.calls.where((c) => c.startsWith('rotate')), isEmpty);
      await _tapText(tester, 'New code');
      await _tapDialog(tester, 'New code');
      expect(repo.calls, contains('rotate:g-family'));
      expect(find.text('K7M2QX9WH4TB'), findsNothing);
      expect(find.text('ROT1CODE2345'), findsOneWidget);
    });

    testWidgets('403 on rotate: dialog explains, screen reloads',
        (tester) async {
      await open(tester, 'g-family', repo: _RoleChanged());
      await _tapText(tester, 'New code');
      await _tapDialog(tester, 'New code');
      expect(find.text('Not allowed'), findsOneWidget);
      expect(find.textContaining('Your role may have changed'), findsOneWidget);
      await _tapText(tester, 'OK');
      expect(find.text('Not allowed'), findsNothing);
    });

    testWidgets('rename validates and saves', (tester) async {
      final repo = await open(tester, 'g-family');
      await tester.tap(find.byTooltip('Rename group'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText).last, '   ');
      await _tapText(tester, 'Save');
      expect(find.text('Enter a group name.'), findsOneWidget);
      await tester.enterText(find.byType(EditableText).last, 'Renamed');
      await _tapText(tester, 'Save');
      expect(repo.calls, contains('rename:g-family:Renamed'));
      expect(find.text('Renamed'), findsWidgets);
    });

    testWidgets('delete asks first, then returns to the list', (tester) async {
      final repo = await open(tester, 'g-family');
      await _tapText(tester, 'Delete group');
      expect(find.text('Delete Sharma family?'), findsOneWidget);
      await _tapText(tester, 'Cancel');
      expect(repo.calls.where((c) => c.startsWith('delete')), isEmpty);
      await _tapText(tester, 'Delete group');
      await _tapDialog(tester, 'Delete group');
      expect(repo.calls, contains('delete:g-family'));
      expect(find.text('ROUTE:/groups'), findsOneWidget);
      expect(find.text('Sharma family was deleted.'), findsOneWidget);
    });

    testWidgets('leave as a non-admin returns to the list', (tester) async {
      final repo = await open(tester, 'g-business');
      await _tapText(tester, 'Leave group');
      await _tapDialog(tester, 'Leave group');
      expect(repo.calls, contains('leave:g-business'));
      expect(find.text('ROUTE:/groups'), findsOneWidget);
      expect(find.text('You left Acme Expenses.'), findsOneWidget);
    });

    testWidgets('last admin leaving: 409 shown as a clear message',
        (tester) async {
      await open(tester, 'g-family');
      await _tapText(tester, 'Leave group');
      await _tapDialog(tester, 'Leave group');
      expect(find.text('This cannot be done yet'), findsOneWidget);
      expect(find.textContaining('A group must keep at least one admin'),
          findsOneWidget);
      await _tapText(tester, 'OK');
      // Still on the group.
      expect(find.text('Leave group'), findsOneWidget);
    });

    testWidgets('404 on load goes back to the list with a message',
        (tester) async {
      await open(tester, 'g-gone');
      expect(find.text('ROUTE:/groups'), findsOneWidget);
      expect(find.text('That group is no longer available to you.'),
          findsOneWidget);
    });

    testWidgets('404 on an action (group deleted meanwhile) leaves the group',
        (tester) async {
      final repo = await open(tester, 'g-family');
      await repo.delete('g-family');
      await _tapText(tester, 'New code');
      await _tapDialog(tester, 'New code');
      expect(find.text('ROUTE:/groups'), findsOneWidget);
      expect(find.text('That group is no longer available to you.'),
          findsOneWidget);
    });

    testWidgets('Members row opens the members route', (tester) async {
      await open(tester, 'g-family');
      await tester.tap(find.bySemanticsLabel(RegExp('^Members, ')));
      await tester.pumpAndSettle();
      expect(find.text('ROUTE:/groups/:id/members'), findsOneWidget);
    });
  });

  group('Members', () {
    Future<MockGroupsRepository> open(
      WidgetTester tester,
      String id, {
      MockGroupsRepository? repo,
      bool light = false,
    }) async {
      final r = repo ?? MockGroupsRepository();
      await _pump(tester, '/groups/$id/members', GroupMembersPage(groupId: id),
          repo: r, light: light);
      return r;
    }

    testWidgets('loading', (tester) async {
      final gated = _Gated();
      await _pump(tester, '/groups/g-family/members',
          const GroupMembersPage(groupId: 'g-family'),
          repo: gated, settle: false);
      await tester.pump();
      expect(find.byType(BmLoading), findsOneWidget);
      gated.gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Priya Sharma'), findsOneWidget);
    });

    testWidgets('error shows the message', (tester) async {
      final failing = MockGroupsRepository.failing(
          const GroupUnavailableFailure('Server is busy.'));
      await _pump(tester, '/groups/g-family/members',
          const GroupMembersPage(groupId: 'g-family'),
          repo: failing);
      expect(find.text('Server is busy.'), findsOneWidget);
    });

    for (final light in <bool>[false, true]) {
      testWidgets(
          'ADMIN sees roles, e-mails and manage buttons'
          ' (${light ? 'light' : 'dark'})', (tester) async {
        await open(tester, 'g-family', light: light);
        expect(drainOverflow(tester), 0);
        expect(find.text('Ada Lovelace'), findsOneWidget);
        expect(find.textContaining('priya@example.com'), findsOneWidget);
        expect(find.textContaining('You'), findsWidgets);
        expect(find.text('Admin'), findsOneWidget);
        expect(find.text('Editor'), findsOneWidget);
        expect(find.text('Viewer'), findsOneWidget);
        expect(find.byTooltip('Manage Priya Sharma'), findsOneWidget);
        expect(find.byTooltip('Manage Ada Lovelace'), findsOneWidget);
        expect(find.text('Leave group'), findsOneWidget);
      });
    }

    testWidgets('EDITOR sees roles but no e-mails and no manage buttons',
        (tester) async {
      await open(tester, 'g-business');
      expect(find.text('Rohan Mehta'), findsOneWidget);
      expect(find.byTooltip('Manage Rohan Mehta'), findsNothing);
      expect(find.textContaining('@'), findsNothing);
      expect(find.text('Only an admin can change roles or remove people.'),
          findsOneWidget);
      expect(find.text('Leave group'), findsOneWidget);
    });

    testWidgets('VIEWER is read-only too', (tester) async {
      await open(tester, 'g-flat');
      expect(find.byTooltip('Manage Neha Rao'), findsNothing);
      expect(find.text('Leave group'), findsOneWidget);
    });

    testWidgets('personal group: no manage, no leave', (tester) async {
      await open(tester, 'g-personal');
      expect(find.byTooltip('Manage Ada Lovelace'), findsNothing);
      expect(find.text('Leave group'), findsNothing);
      expect(
          find.text('Your personal group has only you in it.'), findsOneWidget);
    });

    testWidgets('change a role through the sheet', (tester) async {
      final repo = await open(tester, 'g-family');
      await tester.tap(find.byTooltip('Manage Priya Sharma'));
      await tester.pumpAndSettle();
      expect(find.text('Make Admin'), findsOneWidget);
      expect(find.text('Make Viewer'), findsOneWidget);
      expect(find.text('Make Editor'), findsNothing,
          reason: 'she already is an editor');
      expect(find.text('Remove from group'), findsOneWidget);
      await tester.tap(find.text('Make Viewer'));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('role:g-family:u-priya:VIEWER'));
      expect(find.text('Priya Sharma is now viewer.'), findsOneWidget);
      expect(find.text('Viewer'), findsNWidgets(2));
    });

    testWidgets('remove asks first', (tester) async {
      final repo = await open(tester, 'g-family');
      await tester.tap(find.byTooltip('Manage Amit Kumar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove from group'));
      await tester.pumpAndSettle();
      expect(find.text('Remove Amit Kumar?'), findsOneWidget);
      await _tapText(tester, 'Cancel');
      expect(repo.calls.where((c) => c.startsWith('remove')), isEmpty);
      await tester.tap(find.byTooltip('Manage Amit Kumar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove from group'));
      await tester.pumpAndSettle();
      await _tapDialog(tester, 'Remove');
      expect(repo.calls, contains('remove:g-family:u-amit'));
      expect(find.text('Amit Kumar'), findsNothing);
    });

    testWidgets('your own row has no Remove (Leave is the path)',
        (tester) async {
      await open(tester, 'g-family');
      await tester.tap(find.byTooltip('Manage Ada Lovelace'));
      await tester.pumpAndSettle();
      expect(find.text('Remove from group'), findsNothing);
      expect(find.text('Make Editor'), findsOneWidget);
    });

    testWidgets('demoting the last admin: 409 message', (tester) async {
      await open(tester, 'g-family');
      await tester.tap(find.byTooltip('Manage Ada Lovelace'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Make Viewer'));
      await tester.pumpAndSettle();
      expect(find.text('This cannot be done yet'), findsOneWidget);
      expect(find.textContaining('A group must keep at least one admin'),
          findsOneWidget);
    });

    testWidgets('member already gone (404 Member not found) refreshes',
        (tester) async {
      final repo = await open(tester, 'g-family');
      await repo.removeMember('g-family', 'u-amit');
      await tester.tap(find.byTooltip('Manage Amit Kumar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Make Editor'));
      await tester.pumpAndSettle();
      expect(
          find.text('That member is no longer in this group.'), findsOneWidget);
      expect(find.text('Amit Kumar'), findsNothing);
      expect(find.text('ROUTE:/groups'), findsNothing);
    });

    testWidgets('leave from the members screen', (tester) async {
      final repo = await open(tester, 'g-business');
      await _tapText(tester, 'Leave group');
      await _tapDialog(tester, 'Leave group');
      expect(repo.calls, contains('leave:g-business'));
      expect(find.text('ROUTE:/groups'), findsOneWidget);
    });

    testWidgets('404 on load goes back to the list', (tester) async {
      await open(tester, 'g-gone');
      expect(find.text('ROUTE:/groups'), findsOneWidget);
      expect(find.text('That group is no longer available to you.'),
          findsOneWidget);
    });
  });
}

/// Taps the confirm button inside the open dialog (the page behind has buttons with the same labels).
Future<void> _tapDialog(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(
      of: find.byType(AlertDialog), matching: find.text(label)));
  await tester.pumpAndSettle();
}
