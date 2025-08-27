import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/user_provider.dart';
import '../services/firebase_service.dart';
import '../widgets/banner_ad_widget.dart';

class WalletScreen extends StatelessWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<UserProvider>().currentUser;
    final int points = user?.points ?? 0;
    final double rupees = points / 1000.0;
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Balance', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                Text('$points pts (₹${rupees.toStringAsFixed(2)})',
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: user == null
                      ? null
                      : () => _showWithdrawSheet(context),
                  child: const Text('Withdraw'),
                ),
              ],
            ),
          ),
        ),
        const BannerAdWidget(),
      ],
    );
  }

  void _showWithdrawSheet(BuildContext context) {
    final user = context.read<UserProvider>().currentUser!;
    final formKey = GlobalKey<FormState>();
    final amountController = TextEditingController();
    final upiController = TextEditingController(text: user.upiId);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
            left: 16,
            right: 16,
            top: 16,
          ),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Withdrawal Request', style: Theme.of(ctx).textTheme.titleLarge),
                const SizedBox(height: 12),
                TextFormField(
                  controller: upiController,
                  decoration: const InputDecoration(labelText: 'UPI ID'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter UPI ID' : null,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: amountController,
                  decoration: const InputDecoration(labelText: 'Amount (₹)', hintText: 'Min ₹100'),
                  keyboardType: TextInputType.number,
                  validator: (v) {
                    final val = int.tryParse(v ?? '');
                    if (val == null) return 'Enter valid amount';
                    if (val < 100) return 'Minimum ₹100';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () async {
                    if (!formKey.currentState!.validate()) return;
                    final int amount = int.parse(amountController.text);
                    try {
                      await FirebaseService().submitWithdrawalRequest(
                        uid: user.uid,
                        upiId: upiController.text.trim(),
                        amountInRupees: amount,
                      );
                      if (context.mounted) {
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Request submitted')), 
                        );
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Failed: $e')),
                        );
                      }
                    }
                  },
                  child: const Text('Submit'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

