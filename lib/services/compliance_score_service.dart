import '../models/scan_model.dart';

class ComplianceScoreService {
  // SENTINEL: Calculates a weighted compliance score: 60% based on pass rate and 40% on AI confidence
  double calculateScore(List<ScanModel> scans) {
    if (scans.isEmpty) return 0.0;
    
    final passCount = scans.where((s) => s.isPass).length;
    final passRate = passCount / scans.length;
    
    final totalConfidence = scans.fold<double>(0, (sum, s) => sum + s.confidenceScore);
    final avgConfidence = totalConfidence / scans.length;

    return (passRate * 0.6) + (avgConfidence * 0.4);
  }

  // SENTINEL: Converts numerical compliance scores into industry-standard grade letters
  String getScoreGrade(double score) {
    if (score >= 0.90) return 'A';
    if (score >= 0.75) return 'B';
    if (score >= 0.60) return 'C';
    if (score >= 0.45) return 'D';
    return 'F';
  }
}
