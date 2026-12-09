import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spenticals/features/receipts/data/receipts_repository.dart';

class FakeReceiptsRepository implements ReceiptsRepository {
  final Map<String, Uint8List> photos = <String, Uint8List>{};

  @override
  Future<Uint8List?> get(String groupId, String transactionId) async => photos[transactionId];

  @override
  Future<void> save(String groupId, String transactionId, Uint8List bytes) async => photos[transactionId] = bytes;

  @override
  Future<void> delete(String groupId, String transactionId) async => photos.remove(transactionId);
}

List<Override> receiptsOverrides([ReceiptsRepository? repo]) =>
    <Override>[receiptsRepositoryProvider.overrideWithValue(repo ?? FakeReceiptsRepository())];
