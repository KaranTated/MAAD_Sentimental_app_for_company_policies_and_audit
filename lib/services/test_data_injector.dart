import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import '../models/scan_model.dart';

class TestDataInjector {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final Random _random = Random();

  /// SENTINEL: Injects a burst of synthetic scan data to test analytics and reporting
  Future<void> injectMockScans({
    required String teamId,
    required String adminUid,
    int count = 50,
  }) async {
    final List<String> docTypes = [
      'Invoice',
      'Employment Contract',
      'Identity Document',
      'Shipping Manifest',
      'Security Clearance',
    ];

    final List<String> auditorNames = [
      'Karan Tated',
      'Operative Sierra',
      'Agent Echo',
      'Specialist Romeo',
    ];

    final List<String> auditorUids = [
      'auditor_1',
      'auditor_2',
      'auditor_3',
      'auditor_4',
    ];

    final now = DateTime.now();

    for (int i = 0; i < count; i++) {
      final docType = docTypes[_random.nextInt(docTypes.length)];
      final auditorIndex = _random.nextInt(auditorNames.length);
      
      // Artificial Anomaly: Make "Identity Document" fail more often (80% failure)
      bool isPass;
      if (docType == 'Identity Document') {
        isPass = _random.nextDouble() > 0.8;
      } else {
        isPass = _random.nextDouble() > 0.3; // 70% pass rate for others
      }

      final scanId = const Uuid().v4();
      final scannedAt = now.subtract(Duration(
        days: _random.nextInt(14),
        hours: _random.nextInt(24),
        minutes: _random.nextInt(60),
      ));

      final scan = ScanModel(
        scanId: scanId,
        auditorUid: auditorUids[auditorIndex],
        auditorName: auditorNames[auditorIndex],
        teamId: teamId,
        documentType: docType,
        isPass: isPass,
        confidenceScore: 0.7 + _random.nextDouble() * 0.3,
        violatedClauses: isPass ? [] : [
          {
            'title': 'PROTOCOL BREACH',
            'subtitle': 'Synthetic scan generated for analytics verification.'
          }
        ],
        scannedAt: scannedAt,
        ruleVersionId: 'MOCK_RULE_V1',
        ruleVersionNumber: 1,
        aiModel: 'llama-4-scout-mock',
        rawApiResponse: '{"mock": true}',
        imageStorageUrl: 'https://placeholder.com/evidence_$i.jpg',
        resultHash: 'MOCK_HASH_${hexString(32)}',
        mimeType: 'image/jpeg',
        processingTimeMs: 1200 + _random.nextInt(2000),
      );

      await _db.collection('scans').doc(scanId).set(scan.toJson());
    }
  }

  String hexString(int length) {
    const chars = '0123456789abcdef';
    return List.generate(length, (index) => chars[_random.nextInt(chars.length)]).join();
  }
}
