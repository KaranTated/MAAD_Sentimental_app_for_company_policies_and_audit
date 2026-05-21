import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/verification_engine.dart';
import '../models/scan_model.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthService>().userData;
    if (user == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    final firestore = FirestoreService();

    return Scaffold(
      appBar: AppBar(
        title: const Text('AUDIT HISTORY'),
      ),
      body: StreamBuilder<List<ScanModel>>(
        stream: firestore.scanStream(user.teamId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.history_toggle_off_rounded, size: 64, color: Colors.white.withOpacity(0.05)),
                  const SizedBox(height: 16),
                  Text(
                    'NO CLOUD RECORDS FOUND',
                    style: GoogleFonts.spaceMono(color: Colors.white24, letterSpacing: 2),
                  ),
                ],
              ),
            );
          }

          final records = snapshot.data!;

          return ListView.builder(
            padding: const EdgeInsets.all(20),
            itemCount: records.length,
            itemBuilder: (context, index) {
              final record = records[index];
              return _buildHistoryCard(context, record);
            },
          );
        },
      ),
    );
  }

  Widget _buildHistoryCard(BuildContext context, ScanModel record) {
    final bool isPass = record.isPass;
    final color = isPass ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.error;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        onTap: () {
          // Map ScanModel back to VerificationReport for the ReportScreen
          final report = VerificationReport(
            isPass: record.isPass,
            confidenceScore: record.confidenceScore,
            documentType: record.documentType,
            violatedClauses: record.violatedClauses
                .map((c) => ViolatedClause.fromJson(c))
                .toList(),
            rawApiResponse: record.rawApiResponse,
            processingTimeMs: record.processingTimeMs,
            aiModel: record.aiModel,
          );

          Navigator.pushNamed(context, '/report', arguments: report);
        },
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withOpacity(0.3)),
          ),
          child: Icon(
            isPass ? Icons.verified_user_rounded : Icons.gpp_bad_rounded,
            color: color,
          ),
        ),
        title: Text(
          record.documentType.toUpperCase(),
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Row(
              children: [
                Text(
                  'CONFIDENCE: ${(record.confidenceScore * 100).toInt()}%',
                  style: GoogleFonts.spaceMono(fontSize: 9, color: Colors.white38),
                ),
                const SizedBox(width: 8),
                Text(
                  'v${record.ruleVersionNumber}',
                  style: GoogleFonts.spaceMono(fontSize: 9, color: Theme.of(context).colorScheme.primary.withOpacity(0.5)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${record.scannedAt.day}/${record.scannedAt.month} ${record.scannedAt.hour}:${record.scannedAt.minute.toString().padLeft(2, '0')} by ${record.auditorName}',
              style: GoogleFonts.spaceMono(fontSize: 8, color: Colors.white24),
            ),
          ],
        ),
        trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white12),
      ),
    );
  }
}
