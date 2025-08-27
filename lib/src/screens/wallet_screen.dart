import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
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
    final userRef = FirebaseFirestore.instance.collection('users').doc(uid);
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: userRef.snapshots(),
      builder: (context, snapshot) {
        final data = snapshot.data?.data() ?? {};
        final points = (data['points'] ?? 0) as int;
        final rupees = points / 1000.0;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: ListTile(
                title: const Text('Current Balance'),
                subtitle: Text('$points points'),
                trailing: Text('₹${rupees.toStringAsFixed(2)}'),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => _openWithdrawDialog(context, points),
              child: const Text('Withdraw'),
            ),
            const SizedBox(height: 24),
            if (_bannerAd != null)
              SizedBox(height: 50, child: AdWidget(ad: _bannerAd!)),
          ],
        );
      },
    );
  }

  Future<void> _openWithdrawDialog(BuildContext context, int points) async {
    final minPoints = 100000; // ₹100
    final amountController = TextEditingController();
    final upiController = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Withdraw Request'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: upiController,
                decoration: const InputDecoration(labelText: 'UPI ID'),
              ),
              TextField(
                controller: amountController,
                decoration: const InputDecoration(labelText: 'Amount (₹)'),
                keyboardType: TextInputType.number,
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                final uid = context.read<AuthProvider>().user!.uid;
                final amountRupees = double.tryParse(amountController.text.trim());
                final upiId = upiController.text.trim();
                if (amountRupees == null || amountRupees < 100 || upiId.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Enter valid UPI and minimum ₹100')),
                  );
                  return;
                }
                final requestedPoints = (amountRupees * 1000).round();
                if (points < requestedPoints) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Insufficient points')),
                  );
                  return;
                }
                await FirebaseFirestore.instance.collection('withdrawalRequests').add({
                  'uid': uid,
                  'upiId': upiId,
                  'amount': amountRupees,
                  'status': 'pending',
                  'createdAt': FieldValue.serverTimestamp(),
                });
                if (context.mounted) Navigator.pop(context);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Withdrawal request submitted')),
                  );
                }
              },
              child: const Text('Submit'),
            ),
          ],
        );
      },
    );
  }
}

