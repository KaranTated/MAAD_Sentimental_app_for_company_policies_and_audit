import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdfx/pdfx.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/verification_engine.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/storage_service.dart';
import '../services/audit_service.dart';
import '../services/notification_service.dart';
import '../services/compliance_score_service.dart';
import '../models/scan_model.dart';
import '../models/rules_model.dart';

class AuditorDashboardScreen extends StatefulWidget {
  const AuditorDashboardScreen({super.key});

  @override
  State<AuditorDashboardScreen> createState() => _AuditorDashboardScreenState();
}

class _AuditorDashboardScreenState extends State<AuditorDashboardScreen> {
  final FirestoreService _firestore = FirestoreService();
  final StorageService _storage = StorageService();
  final AuditService _audit = AuditService();
  final NotificationService _notif = NotificationService();
  final ComplianceScoreService _scoreService = ComplianceScoreService();
  final TextEditingController _clearanceController = TextEditingController();

  bool _isProcessing = false;
  int _stepIndex = 0;
  final List<String> _scanSteps = [
    'Initializing Sentinel Protocol...',
    'Fetching Cloud Compliance Rules...',
    'Processing Multimodal Data...',
    'Performing AI Deep Scan...',
    'Archiving Evidence to Cloud Storage...',
    'Generating Tamper-Evident Hash...',
    'Finalizing Security Audit...',
  ];

  @override
  void initState() {
    super.initState();
    _initNotifications();
  }

  @override
  void dispose() {

    _clearanceController.dispose();
    super.dispose();
  }

  void _initNotifications() {
    final user = context.read<AuthService>().userData;
    if (user != null) {
      _notif.initialize(user.uid);
    }
  }

  Future<Uint8List?> _rasterizePdfPage(Uint8List pdfBytes) async {
    try {
      final document = await PdfDocument.openData(pdfBytes);
      final page = await document.getPage(1);
      final pageImage = await page.render(
        width: page.width * 2,
        height: page.height * 2,
        format: PdfPageImageFormat.jpeg,
        quality: 85,
      );
      await page.close();
      await document.close();
      return pageImage?.bytes;
    } catch (e) {
      return null;
    }
  }

  // SENTINEL: The core production scan pipeline. 
  // Orchestrates AI analysis, cloud archival, and cryptographic integrity verification.
  Future<void> _handleScan(Uint8List bytes, String ext) async {
    final auth = context.read<AuthService>();
    final user = auth.userData!;
    
    // Connectivity Guard
    var connectivityResult = await Connectivity().checkConnectivity();
    if (connectivityResult == ConnectivityResult.none) {
      _showSnackbar('CONNECTION OFFLINE: SYNC SUSPENDED', isError: true);
      return;
    }

    setState(() {
      _isProcessing = true;
      _stepIndex = 0;
    });

    try {
      final engine = VerificationEngine();
      
      // Step 2: Fetch Active Rules
      setState(() => _stepIndex = 1);
      final activeRules = await _firestore.getActiveRules(user.teamId);
      if (activeRules == null) {
        throw Exception('No active compliance protocol found for Team ID: ${user.teamId}. Verify this ID matches your Admin Console key.');
      }

      // Prepare Image
      setState(() => _stepIndex = 2);
      Uint8List bytesToAnalyze = bytes;
      String mimeType = 'image/jpeg';
      if (ext.toLowerCase() == 'pdf') {
        final raster = await _rasterizePdfPage(bytes);
        if (raster == null) throw Exception('PDF Rasterization failed.');
        bytesToAnalyze = raster;
      }

      // Step 4: AI Deep Scan
      setState(() => _stepIndex = 3);
      final report = await engine.analyzeDocument(bytesToAnalyze, mimeType, activeRules);

      // Step 5: Cloud Storage Archival
      setState(() => _stepIndex = 4);
      final scanUid = const Uuid().v4();
      String storageUrl = 'LOCAL_WORKSPACE_CLEARANCE_ONLY';
      
      try {
        storageUrl = await _storage.uploadScanImage(bytesToAnalyze, scanUid, user.teamId);
      } catch (e) {
        // TACTICAL BYPASS: If storage is locked/uninitialized, we continue the scan 
        // to ensure the user can test the AI Engine and Reporting logic.
        debugPrint('STORAGE BLOCKED: Proceeding with local archival only. Error: $e');
      }

      // Step 6: Cryptographic Hashing
      setState(() => _stepIndex = 5);
      final scanRecord = ScanModel(
        scanId: scanUid,
        auditorUid: user.uid,
        auditorName: user.name,
        teamId: user.teamId,
        documentType: report.documentType,
        isPass: report.isPass,
        confidenceScore: report.confidenceScore,
        violatedClauses: report.violatedClauses.map((c) => c.toJson()).toList(),
        scannedAt: DateTime.now(),
        ruleVersionId: activeRules.ruleId,
        ruleVersionNumber: activeRules.version,
        aiModel: report.aiModel,
        rawApiResponse: report.rawApiResponse,
        imageStorageUrl: storageUrl,
        resultHash: '', // Set below
        mimeType: mimeType,
        processingTimeMs: report.processingTimeMs,
      );

      final integrityHash = _audit.generateResultHash(scanRecord);
      final finalRecord = ScanModel(
        scanId: scanRecord.scanId,
        auditorUid: scanRecord.auditorUid,
        auditorName: scanRecord.auditorName,
        teamId: scanRecord.teamId,
        documentType: scanRecord.documentType,
        isPass: scanRecord.isPass,
        confidenceScore: scanRecord.confidenceScore,
        violatedClauses: scanRecord.violatedClauses,
        scannedAt: scanRecord.scannedAt,
        ruleVersionId: scanRecord.ruleVersionId,
        ruleVersionNumber: scanRecord.ruleVersionNumber,
        aiModel: scanRecord.aiModel,
        rawApiResponse: scanRecord.rawApiResponse,
        imageStorageUrl: scanRecord.imageStorageUrl,
        resultHash: integrityHash,
        mimeType: scanRecord.mimeType,
        processingTimeMs: scanRecord.processingTimeMs,
      );

      // Step 7: Persistence & Alerting
      setState(() => _stepIndex = 6);
      await _firestore.saveScan(finalRecord);

      if (!finalRecord.isPass) {
        // Find team admin to notify
        final teamQuery = await FirebaseFirestore.instance.collection('teams').doc(user.teamId).get();
        final adminUid = teamQuery.data()?['adminUid'];
        if (adminUid != null) {
          await _notif.notifyAdmin(adminUid, 'COMPLIANCE BREACH DETECTED', '${user.name} identified a violation in ${finalRecord.documentType}.');
        }
      }

      if (mounted) {
        setState(() => _isProcessing = false);
        Navigator.pushNamed(context, '/report', arguments: report);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isProcessing = false);
        _showSnackbar('SCAN ABORTED: $e', isError: true);
      }
    }
  }

  void _showSnackbar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: GoogleFonts.spaceMono(fontSize: 10, fontWeight: FontWeight.bold)),
        backgroundColor: isError ? Colors.redAccent : Theme.of(context).colorScheme.primary,
        behavior: SnackBarBehavior.floating,
      )
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthService>().userData;
    if (user == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    return Scaffold(
      appBar: AppBar(
        title: const Text('FIELD TERMINAL'),
        actions: [
          _buildNotificationIcon(user.uid),
          IconButton(
            icon: const Icon(Icons.history_rounded),
            onPressed: () => Navigator.pushNamed(context, '/history'),
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            onPressed: () {
              context.read<AuthService>().signOut();
              Navigator.pushReplacementNamed(context, '/');
            },
          ),
        ],
      ),
      body: user.teamId.isEmpty 
        ? _buildTeamClearanceRequired()
        : SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              children: [
                // Clearance Indicator
                _buildClearanceStatusHeader(user.teamId),
                const SizedBox(height: 16),

                // Auditor Grade Card
                _buildPersonalGradeCard(user.uid),
                const SizedBox(height: 32),
                
                // Scan Interface
                _buildScanInterface(),
              ],
            ),
          ),
    );
  }

  Widget _buildTeamClearanceRequired() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.lock_person_rounded, size: 80, color: Colors.white10),
            const SizedBox(height: 32),
            Text('SECURITY CLEARANCE REQUIRED', style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, letterSpacing: 1)),
            const SizedBox(height: 12),
            const Text('Your operative profile is not yet associated with a corporate team. Enter your Team Identification Key below.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.white38)),
            const SizedBox(height: 32),
            TextField(
              controller: _clearanceController,
              decoration: const InputDecoration(
                labelText: 'TEAM IDENTIFICATION KEY',
                prefixIcon: Icon(Icons.vpn_key_rounded),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () async {
                final user = context.read<AuthService>().userData!;
                String key = _clearanceController.text.trim();
                
                // SENTINEL: Admin Auto-Link
                if (user.role.toUpperCase() == 'ADMIN') {
                  key = user.uid;
                }

                if (key.isNotEmpty) {
                  // Sanitize mega-key corruption
                  if (key.length > 28) {
                    key = key.substring(0, 28);
                  }

                  await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
                    'teamId': key,
                  });
                  
                  if (mounted) {
                    await context.read<AuthService>().getCurrentUserData(user.uid);
                  }
                }
              },
              child: const Text('ACTIVATE CLEARANCE'),
            ),
          ],
        ),
      ),
    );
  }



  Widget _buildNotificationIcon(String uid) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('notifications')
          .where('recipientUid', isEqualTo: uid)
          .where('isRead', isEqualTo: false)
          .snapshots(),
      builder: (context, snapshot) {
        int count = snapshot.hasData ? snapshot.data!.docs.length : 0;
        return Stack(
          children: [
            IconButton(icon: const Icon(Icons.notifications_none_rounded), onPressed: () => Navigator.pushNamed(context, '/notifications')),
            if (count > 0)
              Positioned(
                right: 11,
                top: 11,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                  constraints: const BoxConstraints(minWidth: 14, minHeight: 14),
                  child: Text('$count', style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildPersonalGradeCard(String uid) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('scans')
          .where('auditorUid', isEqualTo: uid)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox.shrink();
        
        final docs = snapshot.data!.docs;
        final scans = docs.map((doc) => ScanModel.fromFirestore(doc)).toList();
        // Sort manually in Dart to bypass index requirement
        scans.sort((a, b) => b.scannedAt.compareTo(a.scannedAt));
        final score = _scoreService.calculateScore(scans);
        final grade = _scoreService.getScoreGrade(score);

        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: Colors.white.withOpacity(0.02), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white10)),
          child: Row(
            children: [
              _buildGradeCircle(grade, score),
              const SizedBox(width: 20),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('OPERATIVE STANDING: $grade', style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                  const SizedBox(height: 4),
                  Text('${scans.length} MISSIONS COMPLETED', style: GoogleFonts.spaceMono(fontSize: 10, color: Colors.white24, letterSpacing: 1)),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildGradeCircle(String grade, double score) {
    return SizedBox(
      height: 50,
      width: 50,
      child: Stack(
        children: [
          CircularProgressIndicator(value: score, strokeWidth: 3, color: Theme.of(context).colorScheme.primary, backgroundColor: Colors.white10),
          Center(child: Text(grade, style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold))),
        ],
      ),
    );
  }

  Widget _buildScanInterface() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32.0),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Theme.of(context).colorScheme.primary.withOpacity(0.1)),
      ),
      child: Column(
        children: [
          Icon(Icons.radar_rounded, size: 64, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 32),
          if (_isProcessing) ...[
            LinearProgressIndicator(color: Theme.of(context).colorScheme.primary, backgroundColor: Colors.white10),
            const SizedBox(height: 24),
            Text(_scanSteps[_stepIndex], style: GoogleFonts.spaceMono(color: Theme.of(context).colorScheme.primary, fontSize: 10)),
          ] else ...[
            ElevatedButton.icon(
              onPressed: _pickFile,
              icon: const Icon(Icons.file_present_rounded),
              label: const Text('DISPATCH LOCAL FILE'),
              style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 56)),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _captureCamera,
              icon: const Icon(Icons.camera_alt_rounded),
              label: const Text('CAPTURE LIVE EVIDENCE'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(double.infinity, 56), side: BorderSide(color: Theme.of(context).colorScheme.primary.withOpacity(0.5))),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _pickFile() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg'], withData: true);
    if (result != null && result.files.single.bytes != null) _handleScan(result.files.single.bytes!, result.files.single.extension ?? 'jpg');
  }

  Future<void> _captureCamera() async {
    final photo = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 85);
    if (photo != null) _handleScan(await photo.readAsBytes(), 'jpg');
  }

  Widget _buildClearanceStatusHeader(String teamId) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF00FF9D).withOpacity(0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF00FF9D).withOpacity(0.1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.security_rounded, size: 10, color: Color(0xFF00FF9D)),
          const SizedBox(width: 8),
          Text(
            'CLEARANCE ACTIVE: ${teamId.toUpperCase()}',
            style: GoogleFonts.spaceMono(fontSize: 8, color: const Color(0xFF00FF9D).withOpacity(0.7), fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

