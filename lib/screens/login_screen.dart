import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // SENTINEL: Core authentication logic. Redirects based on user role from Firestore.
  Future<void> _handleSignIn() async {
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty) {
      _showError('CRITICAL: CREDENTIALS MISSING');
      return;
    }

    setState(() => _isLoading = true);
    try {
      final auth = context.read<AuthService>();
      await auth.signIn(_emailController.text, _passwordController.text);
      
      if (mounted) {
        final role = auth.userData?.role;
        if (role == 'admin') {
          Navigator.pushReplacementNamed(context, '/admin');
        } else {
          Navigator.pushReplacementNamed(context, '/auditor');
        }
      }
    } catch (e) {
      if (mounted) _showError(e.toString().toUpperCase());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1)),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // SENTINEL: Registration dialog for onboarding new users into specific tactical roles.
  void _showRegisterDialog() {
    final TextEditingController nameC = TextEditingController();
    final TextEditingController emailC = TextEditingController();
    final TextEditingController passC = TextEditingController();
    String selectedRole = 'auditor';

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1A1D21),
          title: Text('NEW OPERATIVE REGISTRATION', style: GoogleFonts.spaceMono(fontSize: 14, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildTacticalField(nameC, 'FULL NAME', Icons.person_outline),
                const SizedBox(height: 12),
                _buildTacticalField(emailC, 'EMAIL ADDRESS', Icons.email_outlined),
                const SizedBox(height: 12),
                _buildTacticalField(passC, 'PASSWORD', Icons.lock_outline, obscure: true),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: selectedRole,
                  dropdownColor: const Color(0xFF1A1D21),
                  style: GoogleFonts.outfit(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: 'ASSIGNED ROLE',
                    labelStyle: const TextStyle(color: Colors.white38),
                    enabledBorder: OutlineInputBorder(borderSide: const BorderSide(color: Colors.white10), borderRadius: BorderRadius.circular(12)),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'admin', child: Text('ADMINISTRATOR')),
                    DropdownMenuItem(value: 'auditor', child: Text('FIELD AUDITOR')),
                  ],
                  onChanged: (val) => setDialogState(() => selectedRole = val!),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('ABORT')),
            ElevatedButton(
              onPressed: () async {
                try {
                  await context.read<AuthService>().register(
                    name: nameC.text,
                    email: emailC.text,
                    password: passC.text,
                    role: selectedRole,
                  );
                  if (context.mounted) Navigator.pop(context);
                } catch (e) {
                  _showError(e.toString().toUpperCase());
                }
              },
              child: const Text('INITIALIZE'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTacticalField(TextEditingController controller, String label, IconData icon, {bool obscure = false}) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white38, fontSize: 10, letterSpacing: 2),
        prefixIcon: Icon(icon, color: Theme.of(context).colorScheme.primary, size: 18),
        enabledBorder: OutlineInputBorder(borderSide: const BorderSide(color: Colors.white10), borderRadius: BorderRadius.circular(12)),
        focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: Theme.of(context).colorScheme.primary)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(child: Container(decoration: const BoxDecoration(color: Color(0xFF0F1113)))),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(40.0),
              child: Column(
                children: [
                  Icon(Icons.radar_rounded, size: 80, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(height: 24),
                  Text('THE SENTINEL', style: GoogleFonts.outfit(fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: 8)),
                  const SizedBox(height: 48),
                  
                  _buildTacticalField(_emailController, 'OPERATIVE EMAIL', Icons.alternate_email),
                  const SizedBox(height: 16),
                  _buildTacticalField(_passwordController, 'CLEARANCE KEY', Icons.vpn_key_outlined, obscure: true),
                  
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _handleSignIn,
                      style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 20)),
                      child: _isLoading 
                        ? const CircularProgressIndicator(color: Colors.black)
                        : const Text('AUTHORIZE ACCESS'),
                    ),
                  ),
                  
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: _showRegisterDialog,
                    child: Text('REGISTER NEW OPERATIVE', style: GoogleFonts.outfit(color: Theme.of(context).colorScheme.primary, letterSpacing: 1.5)),
                  ),
                  TextButton(
                    onPressed: () {
                      if (_emailController.text.isNotEmpty) {
                        context.read<AuthService>().sendPasswordReset(_emailController.text);
                        _showError('RESET LINK DISPATCHED TO EMAIL');
                      } else {
                        _showError('ERROR: ENTER EMAIL FOR RESET');
                      }
                    },
                    child: const Text('FORGOT CLEARANCE KEY?', style: TextStyle(color: Colors.white24, fontSize: 10)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
