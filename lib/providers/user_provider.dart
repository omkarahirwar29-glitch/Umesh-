import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../models/app_user.dart';
import '../services/firebase_service.dart';

class UserProvider extends ChangeNotifier {
  final fb_auth.FirebaseAuth _auth = fb_auth.FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  AppUser? _currentUser;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userSub;

  AppUser? get currentUser => _currentUser;

  Future<void> loadOrCreateUser(fb_auth.User user) async {
    await FirebaseService().loadOrCreateUser(user);
    _userSub?.cancel();
    _userSub = _db.collection('users').doc(user.uid).snapshots().listen((doc) {
      final data = doc.data();
      if (data != null) {
        _currentUser = AppUser.fromMap(data);
        notifyListeners();
      }
    });
  }

  Future<void> signInWithGoogle() async {
    final GoogleSignInAccount? googleUser = await GoogleSignIn().signIn();
    if (googleUser == null) return; // user cancelled
    final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
    final credential = fb_auth.GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );
    final userCred = await _auth.signInWithCredential(credential);
    final fb_auth.User? user = userCred.user;
    if (user != null) {
      await loadOrCreateUser(user);
    }
  }

  Future<void> signOut() async {
    await _userSub?.cancel();
    _userSub = null;
    _currentUser = null;
    await GoogleSignIn().signOut();
    await _auth.signOut();
    notifyListeners();
  }
}

