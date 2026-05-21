import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../models/user_model.dart';

class TeamManagementScreen extends StatefulWidget {
  const TeamManagementScreen({super.key});

  @override
  State<TeamManagementScreen> createState() => _TeamManagementScreenState();
}

class _TeamManagementScreenState extends State<TeamManagementScreen> {
  final TextEditingController _inviteEmailController = TextEditingController();
  String _selectedInviteRole = 'auditor';

  @override
  void dispose() {
    _inviteEmailController.dispose();
    super.dispose();
  }

  // SENTINEL: Revokes operative access by deactivating their account in Firestore
  void _revokeAccess(UserModel user) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1D21),
        title: const Text('REVOKE CLEARANCE?'),
        content: Text('Are you sure you want to deactivate ${user.name}? They will be immediately locked out of the terminal.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('CANCEL')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('REVOKE'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
        'isActive': false,
        'fcmToken': '', // Force logout / stop notifications
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('OPERATIVE DEACTIVATED')));
    }
  }

  // SENTINEL: Invites a new user by creating a managed account with temporary credentials
  void _inviteUser() async {
    if (_inviteEmailController.text.isEmpty) return;
    
    final admin = context.read<AuthService>().userData!;
    final tempPass = 'Sentinel@${(100000 + (Timestamp.now().nanoseconds % 900000)).toString()}';
    final email = _inviteEmailController.text.trim();
    final role = _selectedInviteRole;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const AlertDialog(
        backgroundColor: Color(0xFF1A1D21),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Color(0xFF00FF9D)),
            SizedBox(height: 16),
            Text('PROVISIONING CREDENTIALS...'),
          ],
        ),
      ),
    );

    try {
      // Create a secondary app instance to register without signing out the current admin
      FirebaseApp secondaryApp = await Firebase.initializeApp(
        name: 'SecondaryApp_${DateTime.now().millisecondsSinceEpoch}',
        options: Firebase.app().options,
      );

      final auth = FirebaseAuth.instanceFor(app: secondaryApp);
      final result = await auth.createUserWithEmailAndPassword(
        email: email,
        password: tempPass,
      );

      // Save to Firestore
      final newUser = UserModel(
        uid: result.user!.uid,
        name: email.split('@')[0], // Extract name from email as a default
        email: email,
        role: role,
        teamId: admin.teamId, // Assign to the current admin's team
        createdAt: DateTime.now(),
        lastLoginAt: DateTime.now(),
      );

      await FirebaseFirestore.instance.collection('users').doc(result.user!.uid).set(newUser.toJson());
      
      // Dispatch the Firebase Password Reset Email so the user can set their own password immediately
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);

      await secondaryApp.delete();

      if (!mounted) return;
      Navigator.pop(context); // Close loading dialog

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          backgroundColor: const Color(0xFF1A1D21),
          title: const Text('INVITATION DISPATCHED'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('An operative account has been created and an email has been dispatched automatically.'),
              const SizedBox(height: 16),
              SelectableText('Operative: $email', style: GoogleFonts.spaceMono(color: Colors.white70)),
              const SizedBox(height: 16),
              const Text('The operative has received a secure link to establish their clearance key and access the terminal.', style: TextStyle(fontSize: 10, color: Colors.white24)),
            ],
          ),
          actions: [
            ElevatedButton(onPressed: () => Navigator.pop(context), child: const Text('ACKNOWLEDGE')),
          ],
        ),
      );

      _inviteEmailController.clear();
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context); // Close loading dialog
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('ERROR: ${e.toString()}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AuthService>().userData;
    if (admin == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    return Scaffold(
      appBar: AppBar(title: const Text('TEAM MANAGEMENT')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Invite Section
            _buildSectionHeader('PROVISION NEW OPERATIVE'),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    TextField(
                      controller: _inviteEmailController,
                      decoration: const InputDecoration(
                        labelText: 'OPERATIVE EMAIL',
                        prefixIcon: Icon(Icons.email_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: _selectedInviteRole,
                      dropdownColor: const Color(0xFF1A1D21),
                      items: const [
                        DropdownMenuItem(value: 'admin', child: Text('ADMINISTRATOR')),
                        DropdownMenuItem(value: 'auditor', child: Text('FIELD AUDITOR')),
                      ],
                      onChanged: (val) => setState(() => _selectedInviteRole = val!),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      onPressed: _inviteUser,
                      icon: const Icon(Icons.send_rounded),
                      label: const Text('DISPATCH INVITATION'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),

            // Member List
            _buildSectionHeader('ACTIVE OPERATIVES'),
            const SizedBox(height: 16),
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .where('teamId', isEqualTo: admin.teamId)
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                
                final members = snapshot.data!.docs
                    .map((doc) => UserModel.fromFirestore(doc))
                    .where((u) => u.uid != admin.uid) // Don't show self
                    .toList();

                if (members.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(child: Text('NO OTHER OPERATIVES DETECTED', style: TextStyle(color: Colors.white12))),
                  );
                }

                return ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: members.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final user = members[index];
                    return ListTile(
                      tileColor: user.isActive ? Colors.white.withOpacity(0.03) : Colors.red.withOpacity(0.05),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      title: Text(user.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(user.email, style: const TextStyle(fontSize: 10, color: Colors.white38)),
                      trailing: user.isActive 
                        ? IconButton(
                            icon: const Icon(Icons.no_accounts_rounded, color: Colors.redAccent),
                            onPressed: () => _revokeAccess(user),
                          )
                        : const Text('DEACTIVATED', style: TextStyle(color: Colors.redAccent, fontSize: 10, fontWeight: FontWeight.bold)),
                      leading: CircleAvatar(
                        backgroundColor: user.role == 'admin' ? Colors.blue : Theme.of(context).colorScheme.primary,
                        child: Icon(user.role == 'admin' ? Icons.shield_rounded : Icons.search_rounded, size: 16, color: Colors.black),
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: GoogleFonts.spaceMono(fontSize: 10, letterSpacing: 2, color: Colors.white24, fontWeight: FontWeight.bold),
    );
  }
}
