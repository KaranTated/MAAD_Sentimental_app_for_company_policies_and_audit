import 'package:cloud_firestore/cloud_firestore.dart';

class RulesModel {
  final String ruleId;
  final int version;
  final String rawPolicyText;
  final String parsedRulesJson;
  final String deployedBy;
  final String deployedByName;
  final DateTime deployedAt;
  final bool isActive;
  final String teamId;
  final String changeNote;

  RulesModel({
    required this.ruleId,
    required this.version,
    required this.rawPolicyText,
    required this.parsedRulesJson,
    required this.deployedBy,
    required this.deployedByName,
    required this.deployedAt,
    required this.isActive,
    required this.teamId,
    required this.changeNote,
  });

  factory RulesModel.fromJson(Map<String, dynamic> json) {
    return RulesModel(
      ruleId: json['ruleId'] ?? '',
      version: json['version'] ?? 1,
      rawPolicyText: json['rawPolicyText'] ?? '',
      parsedRulesJson: json['parsedRulesJson'] ?? '{}',
      deployedBy: json['deployedBy'] ?? '',
      deployedByName: json['deployedByName'] ?? '',
      deployedAt: (json['deployedAt'] as Timestamp).toDate(),
      isActive: json['isActive'] ?? true,
      teamId: json['teamId'] ?? '',
      changeNote: json['changeNote'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'ruleId': ruleId,
      'version': version,
      'rawPolicyText': rawPolicyText,
      'parsedRulesJson': parsedRulesJson,
      'deployedBy': deployedBy,
      'deployedByName': deployedByName,
      'deployedAt': Timestamp.fromDate(deployedAt),
      'isActive': isActive,
      'teamId': teamId,
      'changeNote': changeNote,
    };
  }

  factory RulesModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return RulesModel.fromJson({...data, 'ruleId': doc.id});
  }
}
