import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../services/verification_engine.dart';
import '../services/report_export_service.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../models/scan_model.dart';

class ReportScreen extends StatelessWidget {
  const ReportScreen({super.key});

  // SENTINEL: Triggers the multi-format export engine for archival and administrative review
  void _showExportOptions(BuildContext context, VerificationReport report) {
    final exportService = ReportExportService();
    final user = context.read<AuthService>().userData;
    
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1D21),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('EXPORT AUDIT EVIDENCE', style: GoogleFonts.spaceMono(fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 2)),
            const SizedBox(height: 24),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_rounded, color: Colors.orangeAccent),
              title: const Text('GENERATE PDF DOSSIER'),
              subtitle: const Text('Optimized for boardroom presentation', style: TextStyle(fontSize: 10, color: Colors.white24)),
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                Navigator.pop(context);
                final user = context.read<AuthService>().userData;
                if (user == null || user.teamId.isEmpty) {
                  messenger.showSnackBar(const SnackBar(content: Text('ERROR: TEAM CLEARANCE NOT ACTIVE')));
                  return;
                }
                
                try {
                  final scans = await FirestoreService().getTeamScans(user.teamId);
                  final month = DateTime.now();
                  final Uint8List pdfBytes = await exportService.generateMonthlyPdfReport(scans, 'SENTINEL TEAM', month);
                  
                  await Printing.layoutPdf(
                    onLayout: (PdfPageFormat format) async => pdfBytes,
                    name: 'Sentinel_Audit_${DateFormat('yyyy_MM').format(month)}.pdf',
                  );
                } catch (e) {
                  messenger.showSnackBar(SnackBar(content: Text('PDF GENERATION FAILED: $e')));
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.table_view_rounded, color: Colors.greenAccent),
              title: const Text('GENERATE EXCEL ARCHIVE'),
              subtitle: const Text('Optimized for deep data analysis', style: TextStyle(fontSize: 10, color: Colors.white24)),
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                Navigator.pop(context);
                final user = context.read<AuthService>().userData;
                if (user == null || user.teamId.isEmpty) {
                  messenger.showSnackBar(const SnackBar(content: Text('ERROR: TEAM CLEARANCE NOT ACTIVE')));
                  return;
                }
                try {
                  final scans = await FirestoreService().getTeamScans(user.teamId);
                  final Uint8List excelBytes = await exportService.generateExcelReport(scans);
                  
                  await Printing.sharePdf(
                    bytes: excelBytes, 
                    filename: 'Sentinel_Audit_Log_${DateFormat('yyyy_MM_dd').format(DateTime.now())}.xlsx'
                  );
                } catch (e) {
                  messenger.showSnackBar(SnackBar(content: Text('EXCEL GENERATION FAILED: $e')));
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final report = ModalRoute.of(context)?.settings.arguments as VerificationReport?;
    if (report == null) return const Scaffold(body: Center(child: Text('NO DATA STREAM DETECTED', style: TextStyle(color: Colors.white24))));

    return Scaffold(
      appBar: AppBar(
        title: const Text('SCAN ASSESSMENT'),
        actions: [
          IconButton(
            icon: const Icon(Icons.ios_share_rounded),
            onPressed: () => _showExportOptions(context, report),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Status Billboard
            _buildStatusBillboard(context, report),
            const SizedBox(height: 24),

            // AI Metadata
            _buildMetadataRow(report),
            const SizedBox(height: 32),
            
            // Breach/Pass details
            Text(
              report.isPass ? 'COMPLIANCE CLEARANCE' : 'PROTOCOL BREACHES DETECTED',
              style: GoogleFonts.spaceMono(fontSize: 10, letterSpacing: 2, color: Colors.white24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            
            if (report.isPass && report.violatedClauses.isEmpty)
              _buildSuccessCard()
            else
              ...report.violatedClauses.map((clause) => _buildViolationCard(context, clause)),

            const SizedBox(height: 100),
          ],
        ),
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.all(20),
        child: ElevatedButton(
          onPressed: () => Navigator.pop(context),
          style: ElevatedButton.styleFrom(backgroundColor: Colors.white10, foregroundColor: Colors.white),
          child: const Text('RETURN TO TERMINAL'),
        ),
      ),
    );
  }

  Widget _buildStatusBillboard(BuildContext context, VerificationReport report) {
    final color = report.isPass ? const Color(0xFF00FF9D) : Colors.redAccent;
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        children: [
          Icon(report.isPass ? Icons.verified_user_rounded : Icons.gpp_bad_rounded, size: 64, color: color),
          const SizedBox(height: 24),
          Text(
            report.isPass ? 'CLEARANCE GRANTED' : 'SECURITY BREACH',
            style: GoogleFonts.outfit(fontSize: 24, fontWeight: FontWeight.w900, color: color, letterSpacing: 2),
          ),
          const SizedBox(height: 8),
          Text(
            report.documentType.toUpperCase(),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white70),
          ),
        ],
      ),
    );
  }

  Widget _buildMetadataRow(VerificationReport report) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        _buildInfoChip(Icons.psychology_outlined, 'MODEL', report.aiModel.split('/').last),
        _buildInfoChip(Icons.speed_rounded, 'LATENCY', '${report.processingTimeMs}ms'),
        _buildInfoChip(Icons.token_outlined, 'ACCURACY', '${(report.confidenceScore * 100).toInt()}%'),
      ],
    );
  }

  Widget _buildInfoChip(IconData icon, String label, String value) {
    return Column(
      children: [
        Icon(icon, size: 16, color: Colors.white24),
        const SizedBox(height: 8),
        Text(value, style: GoogleFonts.spaceMono(fontSize: 12, fontWeight: FontWeight.bold)),
        Text(label, style: const TextStyle(fontSize: 8, color: Colors.white24)),
      ],
    );
  }

  Widget _buildSuccessCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.02), borderRadius: BorderRadius.circular(16)),
      child: const Row(
        children: [
          Icon(Icons.check_circle_outline_rounded, color: Color(0xFF00FF9D)),
          SizedBox(width: 16),
          Expanded(child: Text('UNIFIED COMPLIANCE STATUS ASCERTAINED. NO ERRORS DETECTED.', style: TextStyle(color: Colors.white60, fontSize: 13))),
        ],
      ),
    );
  }

  Widget _buildViolationCard(BuildContext context, ViolatedClause clause) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.redAccent.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.redAccent.withOpacity(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Colors.redAccent, size: 18),
              const SizedBox(width: 12),
              Text(clause.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            ],
          ),
          const SizedBox(height: 12),
          MarkdownBody(
            data: clause.subtitle,
            styleSheet: MarkdownStyleSheet(
              p: const TextStyle(color: Colors.white54, fontSize: 12, height: 1.5),
              strong: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
