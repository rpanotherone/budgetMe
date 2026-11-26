import 'package:flutter_riverpod/flutter_riverpod.dart';

/// v2 export estimate (design/v2/Export). No export backend exists yet; the mock returns design numbers and the
/// download itself is a stub (the page shows a confirmation).
const List<String> exportRanges = <String>[
  'This month',
  'Last month',
  'Last 3 months',
  'This year',
  'Custom…',
];

class ExportEstimate {
  const ExportEstimate(this.transactions, this.kilobytes);

  final int transactions;
  final int kilobytes;
}

abstract class ExportRepository {
  Future<ExportEstimate> estimate(int rangeIndex);
}

class MockExportRepository implements ExportRepository {
  const MockExportRepository();

  static const List<int> _counts = <int>[48, 51, 142, 512, 142];

  @override
  Future<ExportEstimate> estimate(int rangeIndex) async {
    final n = _counts[rangeIndex.clamp(0, _counts.length - 1)];
    return ExportEstimate(n, (n * 0.34).round());
  }
}

final Provider<ExportRepository> exportRepositoryProvider =
    Provider<ExportRepository>((ref) => const MockExportRepository());

final FutureProviderFamily<ExportEstimate, int> exportEstimateProvider =
    FutureProvider.family<ExportEstimate, int>(
        (ref, range) => ref.watch(exportRepositoryProvider).estimate(range));
