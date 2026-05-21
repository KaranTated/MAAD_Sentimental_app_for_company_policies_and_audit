import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/compliance_score_service.dart';
import '../services/report_export_service.dart';
import '../models/scan_model.dart';
import 'package:printing/printing.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  final FirestoreService _firestore = FirestoreService();
  final ComplianceScoreService _scoreService = ComplianceScoreService();

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthService>().userData;
    if (user == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    return Scaffold(
      appBar: AppBar(title: const Text('REAL-TIME ANALYTICS')),
      body: StreamBuilder<List<ScanModel>>(
        stream: _firestore.scanStream(user.teamId),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final scans = snapshot.data!;
          
          if (scans.isEmpty) {
            return const Center(child: Text('NO SCAN DATA FOUND IN ARCHIVES', style: TextStyle(color: Colors.white12)));
          }

          final teamScore = _scoreService.calculateScore(scans);
          final grade = _scoreService.getScoreGrade(teamScore);
          
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Team Grade Header
                _buildGradeCard(teamScore, grade),
                const SizedBox(height: 24),

                // Metrics Grid
                _buildMetricsGrid(scans),
                const SizedBox(height: 32),

                // Anomaly Banner
                _buildAnomalyBanner(scans),

                // Charts
                _buildChartSection('COMPLIANCE RATIO', _buildPieChart(scans)),
                const SizedBox(height: 24),
                _buildChartSection('SCAN VOLUME (LAST 14 DAYS)', _buildVolumeChart(scans)),
                const SizedBox(height: 24),
                _buildChartSection('DOCUMENT TYPE BREAKDOWN', _buildDocTypeChart(scans)),
                
                const SizedBox(height: 32),
                _buildSectionHeader('AUDITOR PERFORMANCE ARCHIVE'),
                const SizedBox(height: 16),
                _buildAuditorTable(scans),
                const SizedBox(height: 100),
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showExportOptions(context),
        icon: const Icon(Icons.file_download_rounded),
        label: const Text('EXPORT REPORT'),
      ),
    );
  }

  Widget _buildGradeCard(double score, String grade) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Theme.of(context).colorScheme.primary.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          SizedBox(
            height: 80,
            width: 80,
            child: Stack(
              children: [
                PieChart(PieChartData(
                  sections: [
                    PieChartSectionData(value: score, color: Theme.of(context).colorScheme.primary, radius: 5, showTitle: false),
                    PieChartSectionData(value: 1 - score, color: Colors.white10, radius: 5, showTitle: false),
                  ],
                )),
                Center(child: Text(grade, style: GoogleFonts.outfit(fontSize: 32, fontWeight: FontWeight.w900, color: Theme.of(context).colorScheme.primary))),
              ],
            ),
          ),
          const SizedBox(width: 24),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('TEAM COMPLIANCE SCORE', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 2, fontSize: 10, color: Colors.white38)),
                const SizedBox(height: 8),
                Text('${(score * 100).toInt()}% OPERATIONAL INTEGRITY', style: GoogleFonts.spaceMono(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricsGrid(List<ScanModel> scans) {
    // Calc metrics
    final totalScans = scans.length;
    final passRate = (scans.where((s) => s.isPass).length / totalScans * 100).toInt();
    final avgConfidence = (scans.fold<double>(0, (sum, s) => sum + s.confidenceScore) / totalScans * 100).toInt();
    
    final Map<String, int> auditorCounts = {};
    for (var s in scans) {
      auditorCounts[s.auditorName] = (auditorCounts[s.auditorName] ?? 0) + 1;
    }
    final topAuditor = auditorCounts.entries.isEmpty 
      ? 'N/A' 
      : auditorCounts.entries.reduce((a, b) => a.value > b.value ? a : b).key;

    return GridView.count(
      shrinkWrap: true,
      crossAxisCount: 2,
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: 1.5,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        _buildMetricTile('TOTAL SCANS', totalScans.toString(), Icons.analytics),
        _buildMetricTile('PASS RATE', '$passRate%', Icons.verified_user),
        _buildMetricTile('AVG CONFIDENCE', '$avgConfidence%', Icons.psychology),
        _buildMetricTile('TOP AUDITOR', topAuditor, Icons.leaderboard),
      ],
    );
  }

  Widget _buildAnomalyBanner(List<ScanModel> scans) {
    final Map<String, List<ScanModel>> docGroups = {};
    for (var s in scans) {
      docGroups.putIfAbsent(s.documentType, () => []).add(s);
    }

    for (var entry in docGroups.entries) {
      if (entry.value.length >= 5) {
        final passCount = entry.value.where((s) => s.isPass).length;
        final failRate = (entry.value.length - passCount) / entry.value.length;
        if (failRate > 0.6) {
          return Container(
            margin: const EdgeInsets.only(bottom: 24),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.redAccent.withOpacity(0.1), border: Border.all(color: Colors.redAccent.withOpacity(0.3)), borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                const Icon(Icons.warning_amber_rounded, color: Colors.redAccent),
                const SizedBox(width: 12),
                Expanded(child: Text('ANOMALY DETECTED: ${entry.key} documents are failing at ${(failRate * 100).toInt()}% — potential template issue.', style: const TextStyle(fontSize: 12, color: Colors.redAccent, fontWeight: FontWeight.bold))),
              ],
            ),
          );
        }
      }
    }
    return const SizedBox.shrink();
  }

  Widget _buildPieChart(List<ScanModel> scans) {
    final passCount = scans.where((s) => s.isPass).length;
    final failCount = scans.length - passCount;
    return PieChart(PieChartData(
      sectionsSpace: 4,
      centerSpaceRadius: 40,
      sections: [
        PieChartSectionData(value: passCount.toDouble(), title: '${(passCount/scans.length*100).toInt()}%', color: Theme.of(context).colorScheme.primary, radius: 50, titleStyle: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        PieChartSectionData(value: failCount.toDouble(), title: '${(failCount/scans.length*100).toInt()}%', color: Colors.redAccent, radius: 50, titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ],
    ));
  }

  Widget _buildVolumeChart(List<ScanModel> scans) {
    final now = DateTime.now();
    final Map<String, int> dailyVolume = {};
    for (int i = 0; i < 14; i++) {
      dailyVolume[DateFormat('MM/dd').format(now.subtract(Duration(days: i)))] = 0;
    }
    
    for (var s in scans) {
      final key = DateFormat('MM/dd').format(s.scannedAt);
      if (dailyVolume.containsKey(key)) {
        dailyVolume[key] = dailyVolume[key]! + 1;
      }
    }

    final barData = dailyVolume.entries.toList().reversed.toList();
    return BarChart(BarChartData(
      barGroups: barData.asMap().entries.map((e) => BarChartGroupData(x: e.key, barRods: [BarChartRodData(toY: e.value.value.toDouble(), color: Theme.of(context).colorScheme.primary)])).toList(),
      titlesData: const FlTitlesData(
        leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
      ),
      borderData: FlBorderData(show: false),
    ));
  }

  Widget _buildDocTypeChart(List<ScanModel> scans) {
    final Map<String, int> docTypes = {};
    for (var s in scans) {
      docTypes[s.documentType] = (docTypes[s.documentType] ?? 0) + 1;
    }

    final barData = docTypes.entries.toList();
    return BarChart(BarChartData(
      barGroups: barData.asMap().entries.map((e) => BarChartGroupData(x: e.key, barRods: [BarChartRodData(toY: e.value.value.toDouble(), color: Theme.of(context).colorScheme.secondary, width: 25, borderRadius: BorderRadius.circular(4))])).toList(),
      gridData: const FlGridData(show: false),
      borderData: FlBorderData(show: false),
    ));
  }

  Widget _buildAuditorTable(List<ScanModel> scans) {
    final Map<String, List<ScanModel>> groups = {};
    for (var s in scans) {
      groups.putIfAbsent(s.auditorName, () => []).add(s);
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columnSpacing: 24,
        headingRowHeight: 40,
        dataRowHeight: 56,
        columns: const [
          DataColumn(label: Text('OPERATIVE')),
          DataColumn(label: Text('TOTAL')),
          DataColumn(label: Text('PASS %')),
          DataColumn(label: Text('GRADE')),
        ],
        rows: groups.entries.map((e) {
          final score = _scoreService.calculateScore(e.value);
          final grade = _scoreService.getScoreGrade(score);
          return DataRow(cells: [
            DataCell(Text(e.key, style: const TextStyle(fontWeight: FontWeight.bold))),
            DataCell(Text(e.value.length.toString())),
            DataCell(Text('${(e.value.where((s) => s.isPass).length / e.value.length * 100).toInt()}%')),
            DataCell(_buildGradeBadge(grade)),
          ]);
        }).toList(),
      ),
    );
  }

  Widget _buildGradeBadge(String grade) {
    Color color = Colors.redAccent;
    if (grade == 'A') color = Theme.of(context).colorScheme.primary;
    else if (grade == 'B') color = Colors.blue;
    else if (grade == 'C') color = Colors.orange;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(color: color.withOpacity(0.2), borderRadius: BorderRadius.circular(20), border: Border.all(color: color.withOpacity(0.5))),
      child: Text(grade, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12)),
    );
  }

  Widget _buildMetricTile(String label, String value, IconData icon) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: Colors.white24),
            const Spacer(),
            Text(value, style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(fontSize: 8, letterSpacing: 1, color: Colors.white38)),
          ],
        ),
      ),
    );
  }

  Widget _buildChartSection(String title, Widget chart) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(title),
        const SizedBox(height: 16),
        Container(
          height: 200,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: Colors.white.withOpacity(0.02), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white12)),
          child: chart,
        ),
      ],
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(title, style: GoogleFonts.spaceMono(fontSize: 10, letterSpacing: 2, color: Colors.white24, fontWeight: FontWeight.bold));
  }

  void _showExportOptions(BuildContext context) {
    final user = context.read<AuthService>().userData!;
    final firestore = FirestoreService();
    final exportService = ReportExportService();

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1D21),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('EXPORT AUDIT DATA', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, letterSpacing: 2)),
            const SizedBox(height: 24),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_rounded, color: Colors.redAccent),
              title: const Text('PDF DOSSIER'),
              subtitle: const Text('Boardroom-ready summary and logs'),
              onTap: () async {
                Navigator.pop(context);
                final scans = await firestore.getScansForTeam(user.teamId);
                final bytes = await exportService.generateMonthlyPdfReport(scans, user.teamId, DateTime.now());
                await Printing.sharePdf(bytes: bytes, filename: 'Sentinel_Audit_${user.teamId}.pdf');
              },
            ),
            const Divider(color: Colors.white10),
            ListTile(
              leading: const Icon(Icons.table_chart_rounded, color: Colors.greenAccent),
              title: const Text('EXCEL DATA ARCHIVE'),
              subtitle: const Text('Exhaustive raw data for spreadsheets'),
              onTap: () async {
                Navigator.pop(context);
                final scans = await firestore.getScansForTeam(user.teamId);
                final bytes = await exportService.generateExcelReport(scans);
                await Printing.sharePdf(bytes: bytes, filename: 'Sentinel_Archive_${user.teamId}.xlsx');
              },
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
