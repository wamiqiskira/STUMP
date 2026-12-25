import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Persisted result for an immutable original photograph file.
class StoredMediaFile {
  const StoredMediaFile({
    required this.localPath,
    required this.sha256Checksum,
    required this.byteLength,
  });

  final String localPath;
  final String sha256Checksum;
  final int byteLength;
}

/// Abstraction for local clinical media storage so tests never touch disk.
abstract class PhotoStorageService {
  Future<StoredMediaFile> storeOriginalBytes({
    required String patientId,
    required String photoId,
    required Uint8List bytes,
    String extension = '.jpg',
  });

  String computeSha256(Uint8List bytes) {
    return sha256.convert(bytes).toString();
  }
}

/// Default local filesystem store keeping originals immutable from annotations.
class LocalPhotoStorageService extends PhotoStorageService {
  @override
  Future<StoredMediaFile> storeOriginalBytes({
    required String patientId,
    required String photoId,
    required Uint8List bytes,
    String extension = '.jpg',
  }) async {
    final Directory appDocs = await getApplicationDocumentsDirectory();
    final String safeExt =
        extension.startsWith('.') ? extension : '.$extension';
    final Directory folder = Directory(
      p.join(appDocs.path, 'po_clinical_media', 'photos', patientId),
    );
    if (!await folder.exists()) {
      await folder.create(recursive: true);
    }
    final File dest = File(p.join(folder.path, '$photoId$safeExt'));
    await dest.writeAsBytes(bytes, flush: true);
    final String digest = computeSha256(bytes);
    return StoredMediaFile(
      localPath: dest.path,
      sha256Checksum: digest,
      byteLength: bytes.length,
    );
  }
}
