import 'package:spenticals/features/groups/data/mock_groups_repository.dart';
import 'package:spenticals/features/groups/data/groups_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Overrides that serve the Groups screens from the in-memory test double (the signed-in test user has id '1').
List<Override> groupsOverrides([GroupsRepository? repo]) => <Override>[
      groupsRepositoryProvider
          .overrideWithValue(repo ?? MockGroupsRepository()),
    ];
