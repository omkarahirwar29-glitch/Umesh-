import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;

class FirebaseService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> userDocRef(String uid) =>
      _db.collection('users').doc(uid);

  CollectionReference<Map<String, dynamic>> get withdrawalRequestsRef =>
      _db.collection('withdrawalRequests');

  DocumentReference<Map<String, dynamic>> referralCodeDoc(String code) =>
      _db.collection('referralCodes').doc(code);

  Future<Map<String, dynamic>> _defaultUserData(fb_auth.User user) async {
    final String referralCode = await _generateUniqueReferralCode();
    return {
      'uid': user.uid,
      'name': user.displayName ?? '',
      'email': user.email ?? '',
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
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  Future<void> _ensureReferralMapping(String uid, String code) async {
    final doc = await referralCodeDoc(code).get();
    if (!doc.exists) {
      await referralCodeDoc(code).set({'uid': uid});
    }
  }

  Future<String> _generateUniqueReferralCode() async {
    const String chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final Random rng = Random.secure();
    String code;
    int attempts = 0;
    do {
      code = List.generate(8, (_) => chars[rng.nextInt(chars.length)]).join();
      attempts++;
      if (attempts > 20) {
        // fallback to uid-based timestamp if too many collisions
        code = 'R${DateTime.now().millisecondsSinceEpoch}';
        break;
      }
    } while ((await referralCodeDoc(code).get()).exists);
    return code;
  }

  Future<void> loadOrCreateUser(fb_auth.User user) async {
    final docRef = userDocRef(user.uid);
    final doc = await docRef.get();
    if (!doc.exists) {
      final data = await _defaultUserData(user);
      await docRef.set(data);
      await _ensureReferralMapping(user.uid, data['myReferralCode'] as String);
    } else {
      final String code = (doc.data()?['myReferralCode'] as String?) ?? '';
      if (code.isNotEmpty) {
        await _ensureReferralMapping(user.uid, code);
      }
    }
    await _applyDailyLoginBonus(user.uid);
  }

  String _todayString() {
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  Future<void> _applyDailyLoginBonus(String uid) async {
    final String today = _todayString();
    final docRef = userDocRef(uid);
    await _db.runTransaction((txn) async {
      final snapshot = await txn.get(docRef);
      final data = snapshot.data() ?? {};
      final String? lastLoginDate = data['lastLoginDate'] as String?;
      if (lastLoginDate == today) return;
      final Random rng = Random();
      final int bonus = (rng.nextInt(3) + 1) * 1000; // 1000-3000 points
      final int currentToday = (data['todayEarning'] as num?)?.toInt() ?? 0;
      final int currentTotal = (data['totalEarnings'] as num?)?.toInt() ?? 0;
      txn.update(docRef, {
        'points': FieldValue.increment(bonus),
        'todayEarning': currentToday + bonus,
        'totalEarnings': currentTotal + bonus,
        'lastLoginDate': today,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<int> startSpinAndGetReward({required String uid, required List<int> options}) async {
    final String today = _todayString();
    final docRef = userDocRef(uid);
    int reward = 0;
    await _db.runTransaction((txn) async {
      final snapshot = await txn.get(docRef);
      final data = snapshot.data() ?? {};
      int spinsToday = (data['spinsToday'] as num?)?.toInt() ?? 0;
      final String? lastSpinDate = data['lastSpinDate'] as String?;
      if (lastSpinDate != today) {
        spinsToday = 0;
      }
      if (spinsToday >= 5) {
        throw Exception('Daily spin limit reached');
      }
      final Random rng = Random();
      reward = options[rng.nextInt(options.length)];
      final int pointsToAdd = reward;
      final int currentToday = (data['todayEarning'] as num?)?.toInt() ?? 0;
      final int currentTotal = (data['totalEarnings'] as num?)?.toInt() ?? 0;
      txn.update(docRef, {
        'points': FieldValue.increment(pointsToAdd),
        'todayEarning': currentToday + pointsToAdd,
        'totalEarnings': currentTotal + pointsToAdd,
        'spinsToday': spinsToday + 1,
        'lastSpinDate': today,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
    return reward;
  }

  Future<void> updateUpiId({required String uid, required String upiId}) async {
    await userDocRef(uid).update({'upiId': upiId, 'updatedAt': FieldValue.serverTimestamp()});
  }

  Future<void> submitWithdrawalRequest({
    required String uid,
    required String upiId,
    required int amountInRupees,
  }) async {
    if (amountInRupees < 100) {
      throw Exception('Minimum withdrawal is ₹100');
    }
    if (upiId.trim().isEmpty) {
      throw Exception('Please set a valid UPI ID');
    }
    await withdrawalRequestsRef.add({
      'uid': uid,
      'upiId': upiId,
      'amount': amountInRupees,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> applyReferralCode({required String currentUid, required String code}) async {
    final codeDoc = referralCodeDoc(code);
    await _db.runTransaction((txn) async {
      final codeSnap = await txn.get(codeDoc);
      if (!codeSnap.exists) {
        throw Exception('Invalid referral code');
      }
      final String refUid = (codeSnap.data() as Map<String, dynamic>)['uid'] as String;
      if (refUid == currentUid) {
        throw Exception('You cannot use your own code');
      }
      final userRef = userDocRef(currentUid);
      final refUserRef = userDocRef(refUid);
      final userSnap = await txn.get(userRef);
      final userData = userSnap.data() ?? {};
      if ((userData['referredBy'] as String?) != null) {
        throw Exception('Referral already applied');
      }
      final int bonus = 2000; // ₹2
      final int userToday = (userData['todayEarning'] as num?)?.toInt() ?? 0;
      final int userTotal = (userData['totalEarnings'] as num?)?.toInt() ?? 0;

      final refUserSnap = await txn.get(refUserRef);
      final refData = refUserSnap.data() ?? {};
      final int refToday = (refData['todayEarning'] as num?)?.toInt() ?? 0;
      final int refTotal = (refData['totalEarnings'] as num?)?.toInt() ?? 0;

      txn.update(userRef, {
        'referredBy': code,
        'points': FieldValue.increment(bonus),
        'todayEarning': userToday + bonus,
        'totalEarnings': userTotal + bonus,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      txn.update(refUserRef, {
        'points': FieldValue.increment(bonus),
        'todayEarning': refToday + bonus,
        'totalEarnings': refTotal + bonus,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }
}

