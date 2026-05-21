import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/rules_model.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/verification_engine.dart';
import '../services/notification_service.dart';
import '../services/compliance_score_service.dart';
import '../models/scan_model.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  late TextEditingController _policyController;
  final FirestoreService _firestore = FirestoreService();
  final NotificationService _notifService = NotificationService();
  final ComplianceScoreService _scoreService = ComplianceScoreService();
  
  bool _isGenerating = false;
  String? _parseError;
  String _currentJson = '{}';
  int _latestVersion = 1;

  @override
  void initState() {
    super.initState();
    _policyController = TextEditingController();
    _loadActiveRules();
  }

  // SENTINEL: Syncs with the cloud rule-silo to fetch the team's current compliance version
  Future<void> _loadActiveRules() async {
    final user = context.read<AuthService>().userData;
    if (user != null) {
      final rules = await _firestore.getActiveRules(user.teamId);
      if (rules != null && mounted) {
        setState(() {
          _policyController.text = rules.rawPolicyText;
          _currentJson = rules.parsedRulesJson;
          _latestVersion = rules.version;
        });
      }
    }
  }

  // SENTINEL: Triggers the Llama-3.3 high-capacity engine to translate plain-English policies into structured logic
  Future<void> _generateCode() async {
    setState(() {
      _isGenerating = true;
      _parseError = null;
    });

    try {
      final engine = VerificationEngine();
      final String jsonText = await engine.parseRules(_policyController.text);
      jsonDecode(jsonText); // Validation
      
      if (mounted) {
        setState(() => _currentJson = jsonText);
        _showSnackbar('AI TRANSLATION SUCCESSFUL');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _parseError = e.toString());
        _showSnackbar('PARSING FAILED: ${e.toString()}', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  // SENTINEL: Commits the new ruleset to Firestore, increments version, and broadcasts notification to field auditors
  Future<void> _deployPolicy() async {
    final user = context.read<AuthService>().userData!;
    final newRules = RulesModel(
      ruleId: '', // Auto-set by Firestore
      version: _latestVersion + 1,
      rawPolicyText: _policyController.text,
      parsedRulesJson: _currentJson,
      deployedBy: user.uid,
      deployedByName: user.name,
      deployedAt: DateTime.now(),
      isActive: true,
      teamId: user.teamId,
      changeNote: 'System-wide deployment by admin.',
    );

    try {
      await _firestore.deployRules(newRules);
      await _notifService.notifyTeamAuditors(
        user.teamId, 
        'NEW COMPLIANCE PROTOCOL', 
        'Protocol v${newRules.version} is now active. Refresh terminals.',
        {'type': 'rules_update', 'version': newRules.version.toString()}
      );
      _showSnackbar('SUCCESS: RULES v${newRules.version} DEPLOYED');
    } catch (e) {
      _showSnackbar('DEPLOYMENT FAILED: $e', isError: true);
    }
  }

  void _showSnackbar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: GoogleFonts.spaceMono(fontSize: 12, fontWeight: FontWeight.bold)),
        backgroundColor: isError ? Colors.redAccent : Theme.of(context).colorScheme.primary,
        behavior: SnackBarBehavior.floating,
      )
    );
  }

  @override
  void dispose() {
    _policyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthService>().userData;
    if (user == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    return Scaffold(
      appBar: AppBar(
        title: const Text('ADMIN CONSOLE'),
        actions: [
          _buildNotificationIcon(user.uid),
          IconButton(
            icon: const Icon(Icons.radar_rounded, color: Color(0xFF00FF9D)),
            tooltip: 'OPEN FIELD TERMINAL',
            onPressed: () => Navigator.pushNamed(context, '/auditor'),
          ),
          IconButton(
            icon: const Icon(Icons.people_outline), 
            tooltip: 'TEAM MANAGEMENT',
            onPressed: () => Navigator.pushNamed(context, '/management')
          ),
          IconButton(
            icon: const Icon(Icons.analytics_outlined), 
            tooltip: 'ANALYTICS HUB',
            onPressed: () => Navigator.pushNamed(context, '/analytics')
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            tooltip: 'LOGOUT',
            onPressed: () {
              context.read<AuthService>().signOut();
              Navigator.pushReplacementNamed(context, '/');
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // Status Header
            _buildStatusHeader(user.teamId),
            const SizedBox(height: 12),
            
            // Team ID Card
            _buildTeamIdCard(user.uid),
            const SizedBox(height: 12),

            // Rule Diagnostic Monitor
            _buildRuleSyncMonitor(user.teamId),
            const SizedBox(height: 24),
            
            // Rule Editor
            _buildRuleEditor(),
            const SizedBox(height: 16),
            
            // JSON Preview
            _buildJsonPreview(),
            const SizedBox(height: 24),

            // Master Audit Log (Admin Exclusive)
            _buildGlobalAuditLog(user.teamId),
            const SizedBox(height: 100),
          ],
        ),
      ),
    );
  }

  Widget _buildGlobalAuditLog(String teamId) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.history_edu_rounded, size: 16, color: Colors.white24),
            const SizedBox(width: 12),
            Text('MASTER AUDIT LOG', style: GoogleFonts.spaceMono(fontSize: 10, letterSpacing: 2, color: Colors.white24, fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 16),
        StreamBuilder<List<ScanModel>>(
          stream: _firestore.scanStream(teamId),
          builder: (context, snapshot) {
            final scans = snapshot.data ?? [];
            if (scans.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.02), borderRadius: BorderRadius.circular(16)),
                child: const Center(child: Text('NO DATA STREAM DETECTED', style: TextStyle(fontSize: 10, color: Colors.white10))),
              );
            }

            return ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: scans.length > 5 ? 5 : scans.length,
              itemBuilder: (context, index) {
                final scan = scans[index];
                final color = scan.isPass ? const Color(0xFF00FF9D) : Colors.redAccent;
                
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    onTap: () {
                      final report = VerificationReport(
                        isPass: scan.isPass,
                        confidenceScore: scan.confidenceScore,
                        documentType: scan.documentType,
                        violatedClauses: scan.violatedClauses.map((c) => ViolatedClause.fromJson(c)).toList(),
                        rawApiResponse: scan.rawApiResponse,
                        processingTimeMs: scan.processingTimeMs,
                        aiModel: scan.aiModel,
                      );
                      Navigator.pushNamed(context, '/report', arguments: report);
                    },
                    leading: Container(
                      width: 4,
                      height: 24,
                      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
                    ),
                    title: Text(scan.documentType.toUpperCase(), style: GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.bold)),
                    subtitle: Text('${scan.auditorName.toUpperCase()} // ${scan.confidenceScore * 100}% CONFIDENCE', style: GoogleFonts.spaceMono(fontSize: 8, color: Colors.white24)),
                    trailing: Icon(scan.isPass ? Icons.check_circle_outline : Icons.error_outline, size: 16, color: color.withOpacity(0.5)),
                  ),
                );
              },
            );
          },
        ),
        if (teamId.isNotEmpty)
          TextButton.icon(
            onPressed: () => Navigator.pushNamed(context, '/history'),
            icon: const Icon(Icons.arrow_right_alt_rounded, size: 16),
            label: const Text('VIEW COMPLETE ARCHIVE'),
            style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.primary, textStyle: GoogleFonts.spaceMono(fontSize: 10, fontWeight: FontWeight.bold)),
          ),
      ],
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

  Widget _buildStatusHeader(String teamId) {
    return StreamBuilder<List<ScanModel>>(
      stream: _firestore.scanStream(teamId),
      builder: (context, snapshot) {
        final scans = snapshot.data ?? [];
        final score = _scoreService.calculateScore(scans);
        final grade = _scoreService.getScoreGrade(score);
        
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.white.withOpacity(0.02), border: Border.all(color: Colors.white10), borderRadius: BorderRadius.circular(16)),
          child: Row(
            children: [
              CircleAvatar(backgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.1), radius: 24, child: Text(grade, style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold))),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('TEAM INTEGRITY STATUS', style: TextStyle(fontSize: 8, letterSpacing: 2, color: Colors.white24, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(grade == 'F' ? 'SECURITY BREACH ADVISORY' : 'OPERATIONAL CLEARANCE: $grade', style: GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white)),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRuleEditor() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Icon(Icons.gavel_rounded, color: Theme.of(context).colorScheme.primary, size: 20),
                const SizedBox(width: 8),
                Text('COMPLIANCE PROTOCOL (PLAIN TEXT)', style: GoogleFonts.spaceMono(fontSize: 10, fontWeight: FontWeight.bold)),
                const Spacer(),
                Text('VER v$_latestVersion', style: GoogleFonts.spaceMono(fontSize: 10, color: Colors.white24)),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _policyController,
              maxLines: 6,
              style: const TextStyle(fontSize: 13, height: 1.5, color: Colors.white70),
              decoration: const InputDecoration(hintText: 'Enter corporate policies...', border: InputBorder.none),
            ),
            const Divider(height: 32, color: Colors.white10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.auto_awesome),
                onPressed: _isGenerating ? null : _generateCode,
                label: Text(_isGenerating ? 'AI OPTIMIZING...' : 'TRANSLATE RULES'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildJsonPreview() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('STRUCTURED LOGIC OUTPUT', style: GoogleFonts.spaceMono(fontSize: 10, color: Colors.white24)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white10)),
              child: Text(_currentJson, style: GoogleFonts.spaceMono(fontSize: 11, color: const Color(0xFF00FF9D).withOpacity(0.8), height: 1.5)),
            ),
            if (_parseError != null) ...[
              const SizedBox(height: 8),
              Text('ERROR: $_parseError', style: const TextStyle(color: Colors.redAccent, fontSize: 10)),
            ],
            const SizedBox(height: 24),
            ElevatedButton.icon(
              icon: const Icon(Icons.security_update_good_rounded),
              onPressed: _currentJson == '{}' ? null : _deployPolicy,
              label: const Text('DEPLOY TO NETWORK'),
              style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.primary, foregroundColor: Colors.black),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTeamIdCard(String uid) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).colorScheme.primary.withOpacity(0.2), width: 1),
      ),
      child: Row(
        children: [
          const Icon(Icons.vpn_key_rounded, size: 14, color: Color(0xFF00FF9D)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('TEAM IDENTIFICATION KEY', style: TextStyle(fontSize: 8, color: Colors.white38, letterSpacing: 1, fontWeight: FontWeight.bold)),
                const SizedBox(height: 2),
                SelectableText(uid, style: GoogleFonts.spaceMono(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          const Icon(Icons.copy_all_rounded, size: 14, color: Colors.white24),
        ],
      ),
    );
  }

  Widget _buildRuleSyncMonitor(String teamId) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('rules')
          .where('teamId', isEqualTo: teamId)
          .where('isActive', isEqualTo: true)
          .snapshots(),
      builder: (context, snapshot) {
        final count = snapshot.hasData ? snapshot.data!.docs.length : 0;
        final bool isReady = count > 0;

        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isReady ? const Color(0xFF00FF9D).withOpacity(0.05) : Colors.redAccent.withOpacity(0.05),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: isReady ? const Color(0xFF00FF9D).withOpacity(0.2) : Colors.redAccent.withOpacity(0.2)),
          ),
          child: Row(
            children: [
              Icon(isReady ? Icons.sync_rounded : Icons.sync_problem_rounded, 
                   size: 14, 
                   color: isReady ? const Color(0xFF00FF9D) : Colors.redAccent),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  isReady 
                    ? 'PROTOCOL SYNCHRONIZED: $count ACTIVE RULES DETECTED'
                    : 'NO ACTIVE PROTOCOLS FOUND FOR THIS TEAM ID',
                  style: GoogleFonts.spaceMono(
                    fontSize: 8, 
                    fontWeight: FontWeight.bold,
                    color: isReady ? const Color(0xFF00FF9D) : Colors.redAccent
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}


