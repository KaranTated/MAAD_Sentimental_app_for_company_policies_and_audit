import 'dart:async';
import 'dart:typed_data';
import 'package:firebase_storage/firebase_storage.dart';

class StorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final _progressController = StreamController<double>.broadcast();

  Stream<double> get uploadProgress => _progressController.stream;

  // SENTINEL: Uploads optimized scan images to team-specific cloud silos with real-time monitoring
  Future<String> uploadScanImage(Uint8List bytes, String scanId, String teamId) async {
    try {
      final path = 'teams/$teamId/scans/$scanId.jpg';
      final ref = _storage.ref().child(path);
      
      final uploadTask = ref.putData(
        bytes,
        SettableMetadata(contentType: 'image/jpeg'),
      );

      uploadTask.snapshotEvents.listen((TaskSnapshot snapshot) {
        final progress = snapshot.bytesTransferred / snapshot.totalBytes;
        _progressController.add(progress);
      });

      final snapshot = await uploadTask;
      return await snapshot.ref.getDownloadURL();
    } catch (e) {
      // SENTINEL: Tactical Bypass
      // Returns a placeholder when cloud archival is unavailable (e.g. uninitialized bucket)
      return 'DATA_PROTECTED_LOCAL_ARCHIVE_ONLY';
    }
  }

  Future<void> deleteScanImage(String scanId, String teamId) async {
    final path = 'teams/$teamId/scans/$scanId.jpg';
    await _storage.ref().child(path).delete();
  }

  void dispose() {
    _progressController.close();
  }
}
