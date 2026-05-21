import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';
import '../models/rules_model.dart';
import '../models/scan_model.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // USER OPERATIONS
  Future<void> saveUser(UserModel user) async {
    await _db.collection('users').doc(user.uid).set(user.toJson());
  }

  Future<UserModel> getUser(String uid) async {
    final doc = await _db.collection('users').doc(uid).get();
    return UserModel.fromFirestore(doc);
  }

  Future<void> updateFcmToken(String uid, String token) async {
    await _db.collection('users').doc(uid).update({
      'fcmToken': token,
    });
  }

  // RULE OPERATIONS
  // SENTINEL: Deploys a new version of compliance rules, auto-deactivating the previous version for the team
  Future<void> deployRules(RulesModel rules) async {
    final batch = _db.batch();

    // Deactivate existing rules for this team
    final activeRulesQuery = await _db
        .collection('rules')
        .where('teamId', isEqualTo: rules.teamId)
        .where('isActive', isEqualTo: true)
        .get();

    for (var doc in activeRulesQuery.docs) {
      batch.update(doc.reference, {'isActive': false});
    }

    // Set new rules
    final newRuleRef = _db.collection('rules').doc();
    batch.set(newRuleRef, rules.toJson());

    await batch.commit();
  }

  Future<RulesModel?> getActiveRules(String teamId) async {
    final query = await _db
        .collection('rules')
        .where('teamId', isEqualTo: teamId)
        .where('isActive', isEqualTo: true)
        .limit(1)
        .get();

    if (query.docs.isEmpty) return null;
    return RulesModel.fromFirestore(query.docs.first);
  }

  Future<List<RulesModel>> getRulesHistory(String teamId) async {
    final query = await _db
        .collection('rules')
        .where('teamId', isEqualTo: teamId)
        .get();

    final rules = query.docs.map((doc) => RulesModel.fromFirestore(doc)).toList();
    rules.sort((a, b) => b.version.compareTo(a.version));
    return rules;
  }

  // SCAN OPERATIONS
  Future<String> saveScan(ScanModel scan) async {
    final ref = _db.collection('scans').doc();
    await ref.set(scan.toJson());
    return ref.id;
  }

  Future<List<ScanModel>> getTeamScans(String teamId, {DateTime? from, DateTime? to}) async {
    Query query = _db.collection('scans').where('teamId', isEqualTo: teamId);

    if (from != null) {
      query = query.where('scannedAt', isGreaterThanOrEqualTo: Timestamp.fromDate(from));
    }
    if (to != null) {
      query = query.where('scannedAt', isLessThanOrEqualTo: Timestamp.fromDate(to));
    }

    final result = await query.get();
    final scans = result.docs.map((doc) => ScanModel.fromFirestore(doc)).toList();
    scans.sort((a, b) => b.scannedAt.compareTo(a.scannedAt));
    return scans;
  }

  Future<List<ScanModel>> getScansForTeam(String teamId) async {
    final result = await _db
        .collection('scans')
        .where('teamId', isEqualTo: teamId)
        .get();
    
    final scans = result.docs.map((doc) => ScanModel.fromFirestore(doc)).toList();
    // Sort manually in Dart
    scans.sort((a, b) => b.scannedAt.compareTo(a.scannedAt));
    return scans;
  }

  Future<List<ScanModel>> getAuditorScans(String auditorUid) async {
    final result = await _db
        .collection('scans')
        .where('auditorUid', isEqualTo: auditorUid)
        .get();

    final scans = result.docs.map((doc) => ScanModel.fromFirestore(doc)).toList();
    scans.sort((a, b) => b.scannedAt.compareTo(a.scannedAt));
    return scans;
  }

  Stream<List<ScanModel>> scanStream(String teamId) {
    return _db
        .collection('scans')
        .where('teamId', isEqualTo: teamId)
        .snapshots()
        .map((snapshot) {
          final scans = snapshot.docs.map((doc) => ScanModel.fromFirestore(doc)).toList();
          scans.sort((a, b) => b.scannedAt.compareTo(a.scannedAt));
          return scans;
        });
  }
}
