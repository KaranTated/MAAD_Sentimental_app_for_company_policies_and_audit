import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class FirebaseSetupErrorScreen extends StatelessWidget {
  final Object error;
  
  const FirebaseSetupErrorScreen({super.key, required this.error});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F1113),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(40),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Tactical Warning Icon
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withOpacity(0.1),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.redAccent.withOpacity(0.2)),
                ),
                child: const Icon(Icons.security_update_warning_rounded, size: 64, color: Colors.redAccent),
              ),
              const SizedBox(height: 32),
              
              Text(
                'SECURITY INITIALIZATION FAILED',
                style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 2),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              
              Text(
                'The Firebase infrastructure could not establish a connection. This happens when the security keys (google-services.json) are missing or invalid.',
                style: GoogleFonts.inter(color: Colors.white38, fontSize: 13, height: 1.5),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 40),

              // Instructions Card
              _buildStepCard(
                'STEP 01',
                'Download "google-services.json" from your Firebase Console (Project Settings > Android App).',
                Icons.download_rounded,
              ),
              const SizedBox(height: 12),
              _buildStepCard(
                'STEP 02',
                'Place the file in "android/app/google-services.json".',
                Icons.file_present_rounded,
              ),
              const SizedBox(height: 12),
              _buildStepCard(
                'STEP 03',
                'Restart the terminal (Full Reinforcement / Pre-build).',
                Icons.refresh_rounded,
              ),
              
              const SizedBox(height: 48),
              
              Text(
                'TECHNICAL TRACE:',
                style: GoogleFonts.spaceMono(fontSize: 10, color: Colors.white24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white10)),
                child: Text(
                  error.toString(),
                  style: GoogleFonts.spaceMono(fontSize: 10, color: Colors.redAccent.withOpacity(0.7)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStepCard(String label, String instruction, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.02),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: const Color(0xFF00FF9D)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: GoogleFonts.spaceMono(fontSize: 10, color: const Color(0xFF00FF9D), fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(instruction, style: const TextStyle(fontSize: 12, color: Colors.white70)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
