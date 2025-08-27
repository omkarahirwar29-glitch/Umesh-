import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  BannerAd? _bannerAd;

  @override
  void initState() {
    super.initState();
    _bannerAd = BannerAd(
      adUnitId: BannerAd.testAdUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: const BannerAdListener(),
    )..load();
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<AuthProvider>().user!.uid;
    final ref = FirebaseFirestore.instance.collection('users').doc(uid);
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: ref.snapshots(),
      builder: (context, snapshot) {
        final data = snapshot.data?.data() ?? {};
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ListTile(
              title: Text(data['name'] ?? ''),
              subtitle: Text(data['email'] ?? ''),
            ),
            const Divider(),
            ListTile(
              title: const Text('UPI ID'),
              subtitle: Text(data['upiId'] ?? ''),
              trailing: TextButton(
                child: const Text('Edit'),
                onPressed: () => _editUpi(context, ref, data['upiId'] ?? ''),
              ),
            ),
            const Divider(),
            ListTile(
              title: const Text('My Referral Code'),
              subtitle: Text(data['myReferralCode'] ?? ''),
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: () => _applyReferral(context, ref, data),
              child: const Text('Enter Referral Code'),
            ),
            const SizedBox(height: 24),
            if (_bannerAd != null) SizedBox(height: 50, child: AdWidget(ad: _bannerAd!)),
          ],
        );
      },
    );
  }

  Future<void> _editUpi(BuildContext context, DocumentReference ref, String current) async {
    final controller = TextEditingController(text: current);
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit UPI ID'),
        content: TextField(controller: controller, decoration: const InputDecoration(labelText: 'UPI ID')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              await ref.update({'upiId': controller.text.trim()});
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _applyReferral(BuildContext context, DocumentReference userRef, Map<String, dynamic> data) async {
    if (data['referredBy'] != null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Referral already applied')));
      return;
    }
    final controller = TextEditingController();
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Enter Referral Code'),
        content: TextField(controller: controller, decoration: const InputDecoration(labelText: 'Code')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final code = controller.text.trim();
              final mapping = await FirebaseFirestore.instance.collection('referralCodes').doc(code).get();
              if (!mapping.exists) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Invalid code')));
                return;
              }
              final referrerUid = mapping.data()!['uid'] as String;
              final currentUid = context.read<AuthProvider>().user!.uid;
              if (referrerUid == currentUid) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cannot use own code')));
                return;
              }
              await FirebaseFirestore.instance.runTransaction((tx) async {
                final userSnap = await tx.get(userRef);
                final userData = userSnap.data() as Map<String, dynamic>;
                if (userData['referredBy'] != null) return; // safety
                final referrerRef = FirebaseFirestore.instance.collection('users').doc(referrerUid);
                final referrerSnap = await tx.get(referrerRef);
                final referrerData = referrerSnap.data() as Map<String, dynamic>;
                tx.update(userRef, {
                  'referredBy': referrerUid,
                  'points': (userData['points'] ?? 0) + 2000,
                  'totalEarnings': (userData['totalEarnings'] ?? 0) + 2000,
                });
                tx.update(referrerRef, {
                  'points': (referrerData['points'] ?? 0) + 2000,
                  'totalEarnings': (referrerData['totalEarnings'] ?? 0) + 2000,
                });
              });
              if (context.mounted) Navigator.pop(context);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Referral applied. ₹2 added to both.')));
              }
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    );
  }
}

