import 'package:budgetme/app/budgetme_app.dart';
import 'package:budgetme/features/onboarding/data/onboarding_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemoryOnboardingStorage implements OnboardingStorage {
  bool seen = false;

  @override
  Future<bool> hasSeenOnboarding() async => seen;

  @override
  Future<void> markSeen() async {
    seen = true;
  }
}

void main() {
  testWidgets('shows onboarding screen', (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          onboardingStorageProvider
              .overrideWithValue(_InMemoryOnboardingStorage()),
        ],
        child: const BudgetMeApp(),
      ),
    );

    expect(find.text('Plan smarter,\nspend better'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Every rupee\nhas a place'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Get Started'), findsOneWidget);
  });
}
