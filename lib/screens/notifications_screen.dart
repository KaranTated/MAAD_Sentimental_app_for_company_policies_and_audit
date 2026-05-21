import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../services/auth_service.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthService>().userData;
    if (user == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    return Scaffold(
      appBar: AppBar(title: const Text('MISSION NOTIFICATIONS')),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('notifications')
            .where('recipientUid', isEqualTo: user.uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          
          final notifs = snapshot.data!.docs.toList();
          // Sort manually in Dart to avoid index requirements
          notifs.sort((a, b) {
            final t1 = (a.data() as Map<String, dynamic>)['createdAt'] as Timestamp?;
            final t2 = (b.data() as Map<String, dynamic>)['createdAt'] as Timestamp?;
            if (t1 == null || t2 == null) return 0;
            return t2.compareTo(t1);
          });
          if (notifs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.notifications_none_rounded, size: 64, color: Colors.white.withOpacity(0.05)),
                  const SizedBox(height: 16),
                  Text('NO NEW DIRECTIVES', style: GoogleFonts.spaceMono(color: Colors.white24, letterSpacing: 2)),
                ],
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(20),
            itemCount: notifs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final doc = notifs[index];
              final data = doc.data() as Map<String, dynamic>;
              final isRead = data['isRead'] ?? false;

              return ListTile(
                onTap: () => FirebaseFirestore.instance
                    .collection('notifications')
                    .doc(doc.id)
                    .update({'isRead': true}),
                tileColor: isRead ? Colors.white.withOpacity(0.02) : Theme.of(context).colorScheme.primary.withOpacity(0.05),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: isRead ? Colors.white10 : Theme.of(context).colorScheme.primary.withOpacity(0.2)),
                ),
                leading: CircleAvatar(
                  backgroundColor: isRead ? Colors.white10 : Theme.of(context).colorScheme.primary,
                  child: Icon(
                    Icons.campaign_rounded, 
                    size: 16, 
                    color: isRead ? Colors.white38 : Colors.black
                  ),
                ),
                title: Text(
                  data['title'] ?? 'COMMAND DATA',
                  style: TextStyle(fontWeight: isRead ? FontWeight.normal : FontWeight.bold, fontSize: 13),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 4),
                    Text(data['body'] ?? '', style: const TextStyle(fontSize: 11, color: Colors.white60)),
                    const SizedBox(height: 8),
                    Text(
                      data['createdAt'] != null 
                        ? DateFormat('HH:mm // MM/dd').format((data['createdAt'] as Timestamp).toDate())
                        : 'PENDING',
                      style: GoogleFonts.spaceMono(fontSize: 8, color: Colors.white24),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
