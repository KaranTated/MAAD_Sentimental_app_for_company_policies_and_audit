import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firestore_service.dart';

class NotificationService {
  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotif = FlutterLocalNotificationsPlugin();
  final FirestoreService _firestore = FirestoreService();

  // SENTINEL: Initializes push notification channels and handles in-app alerting
  Future<void> initialize(String uid) async {
    // Request permissions
    NotificationSettings settings = await _fcm.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      String? token = await _fcm.getToken();
      if (token != null) {
        await _firestore.updateFcmToken(uid, token);
      }
    }

    // Initialize local notifications for foreground alerts
    final AndroidInitializationSettings initializationSettingsAndroid = AndroidInitializationSettings('@mipmap/ic_launcher');
    final InitializationSettings initializationSettings = InitializationSettings(android: initializationSettingsAndroid);
    await _localNotif.initialize(initializationSettings);

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      _showLocalNotification(message);
    });
  }

  void _showLocalNotification(RemoteMessage message) async {
    final AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'sentinel_channel',
      'The Sentinel Notifications',
      importance: Importance.max,
      priority: Priority.high,
    );
    final NotificationDetails details = NotificationDetails(android: androidDetails);
    
    await _localNotif.show(
      message.hashCode,
      message.notification?.title,
      message.notification?.body,
      details,
    );
  }

  // SENTINEL: Dispatches targeted notifications to all auditors within a specific team silo
  Future<void> notifyTeamAuditors(String teamId, String title, String body, Map<String, String> data) async {
    // Save to Firestore notifications collection first
    final auditorsQuery = await FirebaseFirestore.instance
        .collection('users')
        .where('teamId', isEqualTo: teamId)
        .where('role', isEqualTo: 'auditor')
        .get();

    final batch = FirebaseFirestore.instance.batch();
    for (var doc in auditorsQuery.docs) {
      final notifRef = FirebaseFirestore.instance.collection('notifications').doc();
      batch.set(notifRef, {
        'notifId': notifRef.id,
        'recipientUid': doc.id,
        'title': title,
        'body': body,
        'createdAt': FieldValue.serverTimestamp(),
        'isRead': false,
        'data': data,
      });
    }
    await batch.commit();

    // FCM dispatch would typically happen via Cloud Functions for security
    // Here we assume a server-side trigger handles the actual FCM HTTP v1 call
  }

  Future<void> notifyAdmin(String adminUid, String title, String body) async {
    final notifRef = FirebaseFirestore.instance.collection('notifications').doc();
    await notifRef.set({
      'notifId': notifRef.id,
      'recipientUid': adminUid,
      'title': title,
      'body': body,
      'createdAt': FieldValue.serverTimestamp(),
      'isRead': false,
    });
  }
}
