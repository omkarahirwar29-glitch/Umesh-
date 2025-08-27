import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';

class SpinScreen extends StatefulWidget {
  const SpinScreen({super.key});

  @override
  State<SpinScreen> createState() => _SpinScreenState();
}

class _SpinScreenState extends State<SpinScreen> with SingleTickerProviderStateMixin {
  final List<int> _rewards = const [10, 25, 50, 100];
  final Random _random = Random();
  late final AnimationController _controller;
  late final Animation<double> _rotation;
  bool _spinning = false;
  RewardedAd? _rewardedAd;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 3500));
    _rotation = CurvedAnimation(parent: _controller, curve: Curves.easeOutQuart);
    _loadRewarded();
  }

  void _loadRewarded() {
    RewardedAd.load(
      adUnitId: RewardedAd.testAdUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) => _rewardedAd = ad,
        onAdFailedToLoad: (_) => _rewardedAd = null,
      ),
    );
  }

  Future<void> _handleSpin() async {
    if (_spinning) return;
    final auth = context.read<AuthProvider>();
    final uid = auth.user!.uid;
    final userRef = FirebaseFirestore.instance.collection('users').doc(uid);

    // enforce daily limit
    final canSpin = await FirebaseFirestore.instance.runTransaction<bool>((tx) async {
      final snap = await tx.get(userRef);
      final data = snap.data() ?? {};
      final now = DateTime.now();
      final lastSpin = (data['lastSpinDate'] as Timestamp?)?.toDate();
      int spinsToday = (data['spinsToday'] ?? 0) as int;
      final isDifferentDay = lastSpin == null ||
          lastSpin.year != now.year || lastSpin.month != now.month || lastSpin.day != now.day;
      if (isDifferentDay) {
        spinsToday = 0;
      }
      if (spinsToday >= 5) {
        return false;
      }
      tx.update(userRef, {
        'spinsToday': spinsToday + 1,
        'lastSpinDate': Timestamp.fromDate(now),
      });
      return true;
    });

    if (!canSpin) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Daily spin limit reached')));
      }
      return;
    }

    // animate spin
    setState(() => _spinning = true);
    final rewardIndex = _random.nextInt(_rewards.length);
    final spins = 6 + rewardIndex + _random.nextInt(3);
    _controller.reset();
    await _controller.animateTo(1.0);

    final pointsWon = _rewards[rewardIndex];

    // show rewarded ad
    await _rewardedAd?.show(onUserEarnedReward: (ad, reward) {});
    _rewardedAd?.dispose();
    _loadRewarded();

    // credit points
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final snap = await tx.get(userRef);
      final data = snap.data() ?? {};
      final currentPoints = (data['points'] ?? 0) as int;
      tx.update(userRef, {
        'points': currentPoints + pointsWon,
        'totalEarnings': (data['totalEarnings'] ?? 0) + pointsWon,
        'todayEarning': (data['todayEarning'] ?? 0) + pointsWon,
      });
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('You won $pointsWon points!')));
    }
    setState(() => _spinning = false);
  }

  @override
  void dispose() {
    _rewardedAd?.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final wheelSize = min(size.width, 320.0);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox(
          width: wheelSize,
          height: wheelSize,
          child: AnimatedBuilder(
            animation: _rotation,
            builder: (_, child) {
              return Transform.rotate(
                angle: _rotation.value * pi * 2 * 5, // arbitrary spins
                child: child,
              );
            },
            child: _buildWheel(wheelSize),
          ),
        ),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: _spinning ? null : _handleSpin,
          child: const Text('Spin'),
        ),
      ],
    );
  }

  Widget _buildWheel(double size) {
    final colors = [Colors.red, Colors.green, Colors.blue, Colors.orange];
    return CustomPaint(
      size: Size(size, size),
      painter: _WheelPainter(_rewards, colors),
    );
  }
}

class _WheelPainter extends CustomPainter {
  final List<int> rewards;
  final List<Color> colors;
  _WheelPainter(this.rewards, this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    final center = rect.center;
    final radius = size.width / 2;
    final sweep = 2 * pi / rewards.length;
    final paint = Paint()..style = PaintingStyle.fill;
    final textPainter = TextPainter(textAlign: TextAlign.center, textDirection: TextDirection.ltr);

    for (int i = 0; i < rewards.length; i++) {
      paint.color = colors[i % colors.length];
      canvas.drawArc(rect, i * sweep, sweep, true, paint);

      final angle = (i + 0.5) * sweep;
      final dx = center.dx + (radius * 0.6) * cos(angle);
      final dy = center.dy + (radius * 0.6) * sin(angle);
      textPainter.text = TextSpan(
        text: '${rewards[i]}',
        style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(dx - textPainter.width / 2, dy - textPainter.height / 2));
    }

    // pointer
    final pointerPaint = Paint()..color = Colors.black;
    final path = Path()
      ..moveTo(center.dx + radius + 8, center.dy)
      ..lineTo(center.dx + radius - 8, center.dy - 8)
      ..lineTo(center.dx + radius - 8, center.dy + 8)
      ..close();
    canvas.drawPath(path, pointerPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

