import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthProvider extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  bool _loading = true;
  User? _user;

  bool get isLoading => _loading;
  bool get isLoggedIn => _user != null;
  User? get user => _user;

  AuthProvider() {
    _auth.authStateChanges().listen((u) async {
      _user = u;
      _loading = false;
      notifyListeners();
      if (_user != null) {
        await _onLogin();
      }
    });
  }

  Future<void> signInWithGoogle() async {
    try {
      _loading = true;
      notifyListeners();

      final GoogleSignInAccount? googleUser = await GoogleSignIn().signIn();
      if (googleUser == null) {
        _loading = false;
        notifyListeners();
        return;
      }
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      await _auth.signInWithCredential(credential);
    } catch (e) {
      _loading = false;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
    await GoogleSignIn().signOut();
  }

  Future<void> _onLogin() async {
    final uid = _auth.currentUser!.uid;
    final usersRef = _db.collection('users').doc(uid);
    final doc = await usersRef.get();

    if (!doc.exists) {
      final displayName = _auth.currentUser?.displayName ?? '';
      final email = _auth.currentUser?.email ?? '';
      final referralCode = await _generateUniqueReferralCode(uid);
      await usersRef.set({
        'name': displayName,
        'email': email,
        'uid': uid,
        'points': 0,
        'totalEarnings': 0,
        'todayEarning': 0,
        'referredBy': null,
        'myReferralCode': referralCode,
        'upiId': '',
        'lastLoginDate': null,
        'spinsToday': 0,
        'lastSpinDate': null,
        'createdAt': FieldValue.serverTimestamp(),
      });

      // save referral mapping
      await _db.collection('referralCodes').doc(referralCode).set({'uid': uid});
    }

    await _grantDailyLoginBonusIfEligible(uid);
  }

  Future<String> _generateUniqueReferralCode(String uid) async {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final random = Random.secure();
    String code() => List.generate(8, (_) => chars[random.nextInt(chars.length)]).join();
    while (true) {
      final candidate = code();
      final doc = await _db.collection('referralCodes').doc(candidate).get();
      if (!doc.exists) return candidate;
    }
  }

  Future<void> _grantDailyLoginBonusIfEligible(String uid) async {
    final ref = _db.collection('users').doc(uid);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final data = snap.data() ?? {};
      final last = data['lastLoginDate'] as Timestamp?;
      final lastDate = last?.toDate();
      final now = DateTime.now();
      final isDifferentDay = lastDate == null ||
          lastDate.year != now.year || lastDate.month != now.month || lastDate.day != now.day;

      if (isDifferentDay) {
        final randomPoints = (1000 + Random().nextInt(3) * 1000); // 1000, 2000, 3000
        final currentPoints = (data['points'] ?? 0) as int;
        tx.update(ref, {
          'points': currentPoints + randomPoints,
          'totalEarnings': (data['totalEarnings'] ?? 0) + randomPoints,
          'lastLoginDate': Timestamp.fromDate(now),
        });
      }
    });
  }
}

