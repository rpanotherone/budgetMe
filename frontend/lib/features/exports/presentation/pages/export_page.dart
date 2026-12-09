import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/master/master_widgets.dart';
import 'package:spenticals/core/widgets/v2/bm_choice.dart';
import 'package:spenticals/features/exports/data/export_repository.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/transactions/data/transactions_repository.dart';

/// Hands the CSV to the phone's share sheet. Tests override it.
typedef CsvSharer = Future<void> Function(String fileName, List<int> bytes);

final Provider<CsvSharer> csvSharerProvider = Provider<CsvSharer>((ref) => (name, bytes) async {
      await SharePlus.instance.share(ShareParams(
        files: <XFile>[XFile.fromData(Uint8List.fromList(bytes), mimeType: 'text/csv', name: name)],
        fileNameOverrides: <String>[name],
        title: name,
      ));
    });

/// Export transactions of a period as a CSV file.
class ExportPage extends ConsumerStatefulWidget {
  const ExportPage({super.key});

  @override
  ConsumerState<ExportPage> createState() => _ExportPageState();
}

class _ExportPageState extends ConsumerState<ExportPage> {
  int _range = 0;
  bool _busy = false;
  String? _message;
  bool _failed = false;

  Future<void> _export() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final (from, to) = exportRange(_range, ref.read(clockProvider)());
      final group = await ref.read(currentGroupProvider.future);
      final rows = await loadForExport(ref.read(transactionsRepositoryProvider), group.id, from, to);
      if (rows.isEmpty) {
        _done('There is nothing to export for ${exportRanges[_range].toLowerCase()}.', failed: false);
        return;
      }
      // The byte order mark makes spreadsheet programs read ₹ and other non-Latin text correctly.
      final bytes = <int>[0xEF, 0xBB, 0xBF, ...utf8.encode(transactionsCsv(rows))];
      String two(int v) => v.toString().padLeft(2, '0');
      final name = 'spenticals-${from.year}-${two(from.month)}-to-${to.year}-${two(to.month)}.csv';
      await ref.read(csvSharerProvider)(name, bytes);
      _done('${rows.length} ${rows.length == 1 ? 'entry' : 'entries'} exported.', failed: false);
    } catch (e) {
      _done(apiErrorMessage(e), failed: true);
    }
  }

  void _done(String message, {required bool failed}) {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _failed = failed;
      _message = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bm = context.bm;
    return MasterPageShell(
      title: 'Export',
      subtitle: 'Your transactions as a CSV file',
      children: <Widget>[
        const MasterSectionLabel('Period'),
        BmFilterChips(
          items: exportRanges,
          selected: _range,
          onChanged: (i) => setState(() {
            _range = i;
            _message = null;
          }),
        ),
        const SizedBox(height: 12),
        BmCard(
          child: Text(
            'The file lists date, type, category, amount and note. It is not encrypted: share it only with people you '
            'trust.',
            style: TextStyle(color: bm.textSecondary),
          ),
        ),
        const SizedBox(height: 16),
        BmButton(label: 'Export CSV', icon: Icons.ios_share_rounded, loading: _busy, onPressed: _busy ? null : _export),
        if (_message != null) ...<Widget>[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(_message!,
                textAlign: TextAlign.center,
                style: TextStyle(color: _failed ? bm.dangerText : bm.textPrimary)),
          ),
        ],
      ],
    );
  }
}
