import 'dart:convert';
import 'package:crypto/crypto.dart';
import '../models/scan_model.dart';

class AuditService {
  String generateResultHash(ScanModel scan) {
    final payload = [
      scan.scanId,
      scan.auditorUid,
      scan.isPass.toString(),
      scan.confidenceScore.toString(),
      scan.scannedAt.toIso8601String(),
      scan.ruleVersionId,
    ].join('|');

    final bytes = utf8.encode(payload);
    return sha256.convert(bytes).toString();
  }

  bool verifyResultHash(ScanModel scan) {
    if (scan.resultHash.isEmpty) return false;
    final recomputed = generateResultHash(scan);
    return recomputed == scan.resultHash;
  }
}
