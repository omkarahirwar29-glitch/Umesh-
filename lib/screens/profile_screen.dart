import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/user_provider.dart';
import '../services/firebase_service.dart';
import '../widgets/banner_ad_widget.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _upiController = TextEditingController();
  final _referralController = TextEditingController();
  bool _savingUpi = false;
  bool _applyingReferral = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final user = context.read<UserProvider>().currentUser;
    _upiController.text = user?.upiId ?? '';
  }

  @override
  void dispose() {
    _upiController.dispose();
    _referralController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<UserProvider>().currentUser;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Profile', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                Text('Name: ${user?.name ?? ''}'),
                Text('Email: ${user?.email ?? ''}'),
                const SizedBox(height: 16),
                TextField(
                  controller: _upiController,
                  decoration: const InputDecoration(labelText: 'UPI ID'),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: (user == null || _savingUpi)
                      ? null
                      : () async {
                          setState(() => _savingUpi = true);
                          try {
                            await FirebaseService().updateUpiId(
                              uid: user.uid,
                              upiId: _upiController.text.trim(),
                            );
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('UPI updated')),
                              );
                            }
                          } catch (e) {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Failed: $e')),
                              );
                            }
                          } finally {
                            if (mounted) setState(() => _savingUpi = false);
                          }
                        },
                  child: _savingUpi
                      ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Save UPI'),
                ),
                const Divider(height: 32),
                Text('Your Referral Code', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                SelectableText(user?.myReferralCode ?? ''),
                const SizedBox(height: 16),
                Text('Apply Referral Code (one-time)', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                TextField(
                  controller: _referralController,
                  decoration: const InputDecoration(hintText: 'Enter code'),
                  enabled: (user?.referredBy == null) && !_applyingReferral,
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: (user == null || user.referredBy != null || _applyingReferral)
                      ? null
                      : () async {
                          setState(() => _applyingReferral = true);
                          try {
                            await FirebaseService().applyReferralCode(
                              currentUid: user.uid,
                              code: _referralController.text.trim(),
                            );
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Referral applied')),
                              );
                            }
                          } catch (e) {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Failed: $e')),
                              );
                            }
                          } finally {
                            if (mounted) setState(() => _applyingReferral = false);
                          }
                        },
                  child: _applyingReferral
                      ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Apply'),
                ),
              ],
            ),
          ),
        ),
        const BannerAdWidget(),
      ],
    );
  }
}

