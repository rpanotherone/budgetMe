import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/features/receipts/data/receipts_repository.dart';

/// Takes or chooses a photo, shrunk so it stays well under the limit. Null when the person backs out.
final Provider<Future<Uint8List?> Function(ImageSource)> receiptPickerProvider =
    Provider<Future<Uint8List?> Function(ImageSource)>((ref) => (source) async {
          final file =
              await ImagePicker().pickImage(source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 75);
          return file?.readAsBytes();
        });

void _say(BuildContext context, String message) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

/// Asks for the source, then returns a photo that can be attached, or null.
Future<Uint8List?> pickReceipt(BuildContext context, WidgetRef ref) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (c) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ListTile(
              leading: const Icon(Icons.photo_camera_rounded),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(c, ImageSource.camera)),
          ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(c, ImageSource.gallery)),
        ],
      ),
    ),
  );
  if (source == null || !context.mounted) return null;
  try {
    final bytes = await ref.read(receiptPickerProvider)(source);
    if (bytes != null) checkReceipt(bytes);
    return bytes;
  } catch (e) {
    if (context.mounted) _say(context, apiErrorMessage(e));
    return null;
  }
}

/// A small picture of the photo; a tap shows it large.
class ReceiptThumbnail extends StatelessWidget {
  const ReceiptThumbnail(this.bytes, {super.key});

  final Uint8List bytes;

  static Widget _broken(BuildContext c, Object e, StackTrace? s) =>
      const Icon(Icons.broken_image_rounded, semanticLabel: 'The photo cannot be shown');

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Show the receipt photo',
        excludeSemantics: true,
        onTap: () => _open(context),
        child: InkWell(
          onTap: () => _open(context),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.memory(bytes, width: 72, height: 72, fit: BoxFit.cover, errorBuilder: _broken),
          ),
        ),
      );

  void _open(BuildContext context) => showDialog<void>(
        context: context,
        builder: (c) => Dialog(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Flexible(
                child: InteractiveViewer(
                  child: Image.memory(bytes, semanticLabel: 'Receipt photo', errorBuilder: _broken),
                ),
              ),
              TextButton(onPressed: () => Navigator.pop(c), child: const Text('Close')),
            ],
          ),
        ),
      );
}

/// The receipt part of a saved transaction: shows the photo, and lets [canModify] add, replace or remove it.
class ReceiptSection extends ConsumerStatefulWidget {
  const ReceiptSection({required this.groupId, required this.transactionId, required this.canModify, super.key});

  final String groupId;
  final String transactionId;
  final bool canModify;

  @override
  ConsumerState<ReceiptSection> createState() => _ReceiptSectionState();
}

class _ReceiptSectionState extends ConsumerState<ReceiptSection> {
  bool _busy = false;

  Future<void> _run(Future<void> Function(ReceiptsRepository repo) action) async {
    setState(() => _busy = true);
    try {
      await action(ref.read(receiptsRepositoryProvider));
      ref.invalidate(receiptProvider((widget.groupId, widget.transactionId)));
    } catch (e) {
      if (mounted) _say(context, apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _attach() async {
    final bytes = await pickReceipt(context, ref);
    if (bytes == null || !mounted) return;
    await _run((repo) => repo.save(widget.groupId, widget.transactionId, bytes));
  }

  @override
  Widget build(BuildContext context) {
    final photo = ref.watch(receiptProvider((widget.groupId, widget.transactionId)));
    final bytes = photo.valueOrNull;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: photo.isLoading
          ? const SizedBox(height: 48, child: Center(child: CircularProgressIndicator(semanticsLabel: 'Loading photo')))
          : photo.hasError
              ? Text('The receipt photo could not be loaded.', style: TextStyle(color: context.bm.textSecondary))
              : bytes == null
                  ? widget.canModify
                      ? BmButton(
                          label: 'Add receipt photo',
                          icon: Icons.photo_camera_rounded,
                          variant: BmButtonVariant.secondary,
                          onPressed: _busy ? null : _attach,
                        )
                      : const SizedBox.shrink()
                  : Row(
                      children: <Widget>[
                        ReceiptThumbnail(bytes),
                        const SizedBox(width: 12),
                        if (widget.canModify)
                          Expanded(
                            child: Wrap(
                              children: <Widget>[
                                TextButton(onPressed: _busy ? null : _attach, child: const Text('Replace')),
                                TextButton(
                                  onPressed: _busy
                                      ? null
                                      : () => _run((repo) => repo.delete(widget.groupId, widget.transactionId)),
                                  child: Text('Remove photo', style: TextStyle(color: context.bm.dangerText)),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
    );
  }
}
