import 'package:budgetme/features/transactions/data/money_entry.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where a saved Add Expense form goes. Swap the implementation behind [expenseDraftSinkProvider] for a repository
/// that POSTs to the Expense API (type INCOME/EXPENSE) when the transactions backend module exists (module 5).
abstract class ExpenseDraftSink {
  Future<void> submit(ExpenseDraft draft);
}

/// Entries saved this session (no persistence, lost on restart). Shown at the top of the Transactions list.
final StateProvider<List<MoneyEntry>> savedEntriesProvider =
    StateProvider<List<MoneyEntry>>((ref) => const <MoneyEntry>[]);

class InMemoryExpenseDraftSink implements ExpenseDraftSink {
  InMemoryExpenseDraftSink(this._ref);

  final Ref _ref;
  int _seq = 0;

  @override
  Future<void> submit(ExpenseDraft draft) async {
    final entry = MoneyEntry(
      id: 'local-${++_seq}',
      title: (draft.note == null || draft.note!.trim().isEmpty)
          ? draft.category.name
          : draft.note!.trim(),
      category: draft.category,
      type: draft.type,
      amount: draft.amount,
      date: draft.date,
      meta: draft.recurring
          ? 'Recurring'
          : (draft.receiptAttached ? 'Receipt' : null),
    );
    _ref.read(savedEntriesProvider.notifier).update(
          (list) => <MoneyEntry>[entry, ...list],
        );
  }
}

final Provider<ExpenseDraftSink> expenseDraftSinkProvider =
    Provider<ExpenseDraftSink>((ref) => InMemoryExpenseDraftSink(ref));
