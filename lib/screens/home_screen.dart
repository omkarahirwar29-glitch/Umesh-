import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/user_provider.dart';
import '../services/ads_service.dart';
import 'profile_screen.dart';
import 'spin_screen.dart';
import 'wallet_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    final ads = context.read<AdsService>();
    ads.loadInterstitial();
    ads.loadRewarded();
  }

  @override
  Widget build(BuildContext context) {
    final pages = const [
      SpinScreen(),
      WalletScreen(),
      ProfileScreen(),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Spin Rewards'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => context.read<UserProvider>().signOut(),
          ),
        ],
      ),
      body: pages[_currentIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.casino), label: 'Spin'),
          NavigationDestination(icon: Icon(Icons.account_balance_wallet), label: 'Wallet'),
          NavigationDestination(icon: Icon(Icons.person), label: 'Profile'),
        ],
        onDestinationSelected: (idx) async {
          if (idx != _currentIndex) {
            await context.read<AdsService>().maybeShowInterstitial();
          }
          setState(() => _currentIndex = idx);
        },
      ),
    );
  }
}

