import 'dart:typed_data';

import 'journey_snapshot.dart';

abstract interface class SelfcareRepository {
  Future<JourneySnapshot> load();

  Future<void> save(JourneySnapshot snapshot);

  Future<String> storeProof({
    required String id,
    required Uint8List bytes,
    required String extension,
  });

  Future<void> deleteProofFile(String filePath);
}
