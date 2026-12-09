import 'package:spenticals/features/transactions/data/transaction_models.dart';
import 'package:spenticals/features/transactions/data/transactions_repository.dart';

/// The date ranges offered by the export screen.
const List<String> exportRanges = <String>['This month', 'Last month', 'Last 3 months', 'This year'];

/// First and last day of range [index] as of [now].
(DateTime, DateTime) exportRange(int index, DateTime now) {
  DateTime end(int year, int month) => DateTime(year, month + 1, 0);
  return switch (index) {
    1 => (DateTime(now.year, now.month - 1), end(now.year, now.month - 1)),
    2 => (DateTime(now.year, now.month - 2), end(now.year, now.month)),
    3 => (DateTime(now.year), DateTime(now.year, 12, 31)),
    _ => (DateTime(now.year, now.month), end(now.year, now.month)),
  };
}

/// Every transaction of the range, oldest first (page by page, so large histories work on both sources).
Future<List<Transaction>> loadForExport(
    TransactionsRepository repository, String groupId, DateTime from, DateTime to) async {
  final out = <Transaction>[];
  final filters = TransactionFilters(from: from, to: to);
  for (var page = 0; page < 1000; page++) {
    final result = await repository.list(groupId, filters, page: page, size: 100);
    out.addAll(result.items);
    if (!result.hasNext) break;
  }
  return out.reversed.toList();
}

/// One CSV field. A leading `=`, `+`, `-`, `@`, tab or return would be run as a formula by spreadsheet programs, so
/// such text gets a leading apostrophe.
String csvField(String value) {
  var v = value;
  if (v.isNotEmpty && '=+-@\t\r'.contains(v[0])) v = "'$v";
  if (v.contains(',') || v.contains('"') || v.contains('\n') || v.contains('\r')) {
    return '"${v.replaceAll('"', '""')}"';
  }
  return v;
}

String transactionsCsv(List<Transaction> rows) {
  final b = StringBuffer('Date,Type,Category,Amount,Note,Added by\r\n');
  for (final t in rows) {
    final amount = '${t.amountPaise ~/ 100}.${(t.amountPaise % 100).toString().padLeft(2, '0')}';
    b.write('${isoDate(t.date)},${t.type.apiValue},${csvField(t.categoryName)},$amount,'
        '${csvField(t.description ?? '')},${csvField(t.createdByName ?? '')}\r\n');
  }
  return b.toString();
}
