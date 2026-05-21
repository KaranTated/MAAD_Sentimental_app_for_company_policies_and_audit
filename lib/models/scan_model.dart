import 'package:cloud_firestore/cloud_firestore.dart';

class ScanModel {
  final String scanId;
  final String auditorUid;
  final String auditorName;
  final String teamId;
  final String documentType;
  final bool isPass;
  final double confidenceScore;
  final List<Map<String, dynamic>> violatedClauses;
  final DateTime scannedAt;
  final String ruleVersionId;
  final int ruleVersionNumber;
  final String aiModel;
  final String rawApiResponse;
  final String imageStorageUrl;
  final String resultHash;
  final String mimeType;
  final int processingTimeMs;

  ScanModel({
    required this.scanId,
    required this.auditorUid,
    required this.auditorName,
    required this.teamId,
    required this.documentType,
    required this.isPass,
    required this.confidenceScore,
    required this.violatedClauses,
    required this.scannedAt,
    required this.ruleVersionId,
    required this.ruleVersionNumber,
    required this.aiModel,
    required this.rawApiResponse,
    required this.imageStorageUrl,
    required this.resultHash,
    required this.mimeType,
    required this.processingTimeMs,
  });

  factory ScanModel.fromJson(Map<String, dynamic> json) {
    return ScanModel(
      scanId: json['scanId'] ?? '',
      auditorUid: json['auditorUid'] ?? '',
      auditorName: json['auditorName'] ?? '',
      teamId: json['teamId'] ?? '',
      documentType: json['documentType'] ?? 'Unknown',
      isPass: json['isPass'] ?? false,
      confidenceScore: (json['confidenceScore'] as num).toDouble(),
      violatedClauses: List<Map<String, dynamic>>.from(json['violatedClauses'] ?? []),
      scannedAt: (json['scannedAt'] as Timestamp).toDate(),
      ruleVersionId: json['ruleVersionId'] ?? '',
      ruleVersionNumber: json['ruleVersionNumber'] ?? 1,
      aiModel: json['aiModel'] ?? '',
      rawApiResponse: json['rawApiResponse'] ?? '',
      imageStorageUrl: json['imageStorageUrl'] ?? '',
      resultHash: json['resultHash'] ?? '',
      mimeType: json['mimeType'] ?? '',
      processingTimeMs: json['processingTimeMs'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'scanId': scanId,
      'auditorUid': auditorUid,
      'auditorName': auditorName,
      'teamId': teamId,
      'documentType': documentType,
      'isPass': isPass,
      'confidenceScore': confidenceScore,
      'violatedClauses': violatedClauses,
      'scannedAt': Timestamp.fromDate(scannedAt),
      'ruleVersionId': ruleVersionId,
      'ruleVersionNumber': ruleVersionNumber,
      'aiModel': aiModel,
      'rawApiResponse': rawApiResponse,
      'imageStorageUrl': imageStorageUrl,
      'resultHash': resultHash,
      'mimeType': mimeType,
      'processingTimeMs': processingTimeMs,
    };
  }

  factory ScanModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ScanModel.fromJson({...data, 'scanId': doc.id});
  }
}
