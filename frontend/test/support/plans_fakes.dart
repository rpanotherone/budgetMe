import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/features/budgets/data/mock_plans_repository.dart';
import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/budgets/data/plans_repository.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Overrides that serve the Budget plan screen from the in-memory test double. The roles match `mockGroups()`: ADMIN
/// in g-personal and g-family, EDITOR in g-business, VIEWER in g-flat.
///
/// Without [repo] the personal group gets one seeded plan (see `MockPlansRepository`) for the month of the app clock
/// of the test (`clockProvider`), so every harness that fixes the clock shows the plan of "this month" and the
/// month text never depends on the real date. Pass an explicit [repo] (for example `MockPlansRepository(seeded:
/// false)` for the empty state) to control the data.
List<Override> plansOverrides([PlansRepository? repo]) => <Override>[
      if (repo != null)
        plansRepositoryProvider.overrideWithValue(repo)
      else
        plansRepositoryProvider.overrideWith(
          (ref) => MockPlansRepository(
              seedMonth: PlanMonth.fromDate(ref.watch(clockProvider)())),
        ),
    ];

/// Group id the Budget plan screen should work in (instead of the personal group), for role tests.
class PickedGroup extends SelectedGroupId {
  PickedGroup(this.id);
  final String id;
  @override
  String? build() => id;
}
