import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child, {bool disableAnimations = false}) => MaterialApp(
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(disableAnimations: disableAnimations),
        child: c!,
      ),
      home: Scaffold(body: child),
    );

void main() {
  testWidgets('BmEmptyState shows title, message and an optional action',
      (tester) async {
    var taps = 0;
    await tester.pumpWidget(_wrap(BmEmptyState(
      title: 'Nothing yet',
      message: 'Add something',
      actionLabel: 'Add',
      onAction: () => taps++,
    )));
    expect(find.text('Nothing yet'), findsOneWidget);
    expect(find.text('Add something'), findsOneWidget);
    await tester.tap(find.text('Add'));
    expect(taps, 1);

    await tester.pumpWidget(_wrap(const BmEmptyState(title: 'Bare')));
    expect(find.byType(TextButton), findsNothing);
  });

  testWidgets('BmErrorState: retry callback, only offered when given',
      (tester) async {
    var retries = 0;
    await tester.pumpWidget(_wrap(BmErrorState(
      message: 'Could not connect',
      onRetry: () => retries++,
    )));
    expect(find.text('Something went wrong'), findsOneWidget);
    expect(find.text('Could not connect'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(retries, 1);

    await tester.pumpWidget(_wrap(const BmErrorState()));
    expect(find.text('Retry'), findsNothing);
  });

  group('BmSkeleton / BmLoading', () {
    testWidgets('animates by default', (tester) async {
      await tester.pumpWidget(_wrap(const BmSkeleton(width: 80)));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpWidget(const SizedBox()); // dispose the controller
    });

    testWidgets('respects reduced motion: no running animation',
        (tester) async {
      await tester.pumpWidget(
          _wrap(const BmSkeleton(width: 80), disableAnimations: true));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pumpAndSettle(); // would time out if it kept animating
    });

    testWidgets('BmLoading is announced as Loading', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_wrap(const BmLoading(rows: 2)));
      expect(find.bySemanticsLabel('Loading'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      handle.dispose();
    });
  });

  group('AsyncValueView', () {
    Widget view(AsyncValue<List<int>> v,
            {VoidCallback? retry, bool disableAnimations = true}) =>
        _wrap(
          AsyncValueView<List<int>>(
            value: v,
            onRetry: retry,
            isEmpty: (d) => d.isEmpty,
            empty: const BmEmptyState(title: 'EMPTY'),
            data: (d) => Text('DATA ${d.length}'),
          ),
          disableAnimations: disableAnimations,
        );

    testWidgets('loading', (tester) async {
      await tester.pumpWidget(view(const AsyncLoading<List<int>>()));
      expect(find.byType(BmLoading), findsOneWidget);
      expect(find.textContaining('DATA'), findsNothing);
    });

    testWidgets('error uses the friendly message and retry', (tester) async {
      var retried = false;
      await tester.pumpWidget(view(
        AsyncError<List<int>>(
          DioException(
            requestOptions: RequestOptions(path: '/x'),
            type: DioExceptionType.connectionError,
          ),
          StackTrace.empty,
        ),
        retry: () => retried = true,
      ));
      expect(find.textContaining('Could not connect to the server'),
          findsOneWidget);
      await tester.tap(find.text('Retry'));
      expect(retried, isTrue);
    });

    testWidgets('empty', (tester) async {
      await tester.pumpWidget(view(const AsyncData<List<int>>(<int>[])));
      expect(find.text('EMPTY'), findsOneWidget);
    });

    testWidgets('data', (tester) async {
      await tester.pumpWidget(view(const AsyncData<List<int>>(<int>[1, 2])));
      expect(find.text('DATA 2'), findsOneWidget);
    });
  });
}
