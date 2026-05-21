import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../models/user_model.dart';

class AuthService extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  UserModel? _userData;
  UserModel? get userData => _userData;
  
  User? get currentUser => _auth.currentUser;

  AuthService() {
    _auth.authStateChanges().listen((User? user) {
      if (user != null) {
        getCurrentUserData(user.uid);
      } else {
        _userData = null;
        notifyListeners();
      }
    });
  }

  // SENTINEL: Signs in a user and fetches their Firestore document to verify role and activity
  Future<void> signIn(String email, String password) async {
    try {
      final UserCredential result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      
      final userDoc = await _db.collection('users').doc(result.user!.uid).get();
      if (userDoc.exists) {
        final data = UserModel.fromFirestore(userDoc);
        if (!data.isActive) {
          await _auth.signOut();
          throw Exception('Your account has been deactivated. Contact your administrator.');
        }
        _userData = data;
        
        // Update last login
        await _db.collection('users').doc(result.user!.uid).update({
          'lastLoginAt': FieldValue.serverTimestamp(),
        });
      }
      notifyListeners();
    } catch (e) {
      rethrow;
    }
  }

  // SENTINEL: Registers a new user and creates their secure record in Firestore
  Future<void> register({
    required String name,
    required String email,
    required String password,
    required String role,
  }) async {
    try {
      final UserCredential result = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final newUser = UserModel(
        uid: result.user!.uid,
        name: name,
        email: email,
        role: role,
        teamId: role.toUpperCase() == 'ADMIN' ? result.user!.uid : '',
        createdAt: DateTime.now(),
        lastLoginAt: DateTime.now(),
      );

      await _db.collection('users').doc(result.user!.uid).set(newUser.toJson());
      _userData = newUser;
      notifyListeners();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> getCurrentUserData(String uid) async {
    final doc = await _db.collection('users').doc(uid).get();
    if (doc.exists) {
      UserModel data = UserModel.fromFirestore(doc);
      
      // SENTINEL: Comprehensive Data Integrity Repair
      // This ensures operatives are never orphaned from their teams due to empty or corrupted IDs
      bool needsUpdate = false;
      String repairedId = data.teamId;

      // Case 1: Concatenation Corruption (Mega-Key fix)
      if (repairedId.length > 28) {
        repairedId = repairedId.substring(0, 28);
        needsUpdate = true;
      }

      // Case 2: Admin Orphanage (Empty ID fix)
      if (data.role.toUpperCase() == 'ADMIN' && repairedId.isEmpty) {
        repairedId = uid;
        needsUpdate = true;
      }

      if (needsUpdate) {
        await _db.collection('users').doc(uid).update({'teamId': repairedId});
        data = data.copyWith(teamId: repairedId);
      }
      
      _userData = data;
      notifyListeners();
    }
  }


  Future<void> signOut() async {
    await _auth.signOut();
    _userData = null;
    notifyListeners();
  }

  Future<void> sendPasswordReset(String email) async {
    await _auth.sendPasswordResetEmail(email: email);
  }
}
