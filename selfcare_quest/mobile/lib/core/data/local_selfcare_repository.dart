import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/journey_snapshot.dart';
import '../domain/selfcare_repository.dart';

class LocalSelfcareRepository implements SelfcareRepository {
  static const _storageKey = 'selfcare_quest.journey.v1';

  @override
  Future<JourneySnapshot> load() async {
    final preferences = await SharedPreferences.getInstance();
    final stored = preferences.getString(_storageKey);
    if (stored == null) return const JourneySnapshot();

    final decoded = jsonDecode(stored);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Saved journey data is not a JSON object.');
    }
    return JourneySnapshot.fromJson(decoded);
  }

  @override
  Future<void> save(JourneySnapshot snapshot) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      _storageKey,
      jsonEncode(snapshot.toJson()),
    );
    if (!saved) {
      throw StateError('The device did not persist the latest journey data.');
    }
  }

  @override
  Future<String> storeProof({
    required String id,
    required Uint8List bytes,
    required String extension,
  }) async {
    final safeExtension = extension.toLowerCase();
    if (!_supportedExtensions.contains(safeExtension)) {
      throw ArgumentError.value(
        extension,
        'extension',
        'Choose a JPEG, PNG, or WebP image.',
      );
    }
    final supportDirectory = await getApplicationSupportDirectory();
    final proofDirectory = Directory(
      path.join(supportDirectory.path, 'selfcare_quest', 'proofs'),
    );
    await proofDirectory.create(recursive: true);

    final filePath = path.join(proofDirectory.path, '$id.$safeExtension');
    await File(filePath).writeAsBytes(bytes, flush: true);
    return filePath;
  }

  @override
  Future<void> deleteProofFile(String filePath) async {
    final file = File(filePath);
    if (await file.exists()) await file.delete();
  }

  static const _supportedExtensions = {'jpg', 'jpeg', 'png', 'webp'};
}
