import 'dart:math';

import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:provider/provider.dart';

import '../providers/user_provider.dart';
import '../services/ads_service.dart';
import '../services/firebase_service.dart';

class SpinScreen extends StatefulWidget {
  const SpinScreen({super.key});

  @override
  State<SpinScreen> createState() => _SpinScreenState();
}

class _SpinScreenState extends State<SpinScreen> with SingleTickerProviderStateMixin {
  final List<int> _rewards = const [10, 25, 50, 100];
  late AnimationController _controller;
  late Animation<double> _animation;
  bool _spinning = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(seconds: 4));
    _animation = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _randomTurns() {
    final rng = Random();
    return 3 + rng.nextDouble() * 4; // 3-7 turns
  }

  Future<void> _spin(BuildContext context) async {
    if (_spinning) return;
    final user = context.read<UserProvider>().currentUser;
    if (user == null) return;
    setState(() => _spinning = true);
    try {
      _controller.reset();
      await _controller.animateTo(1.0, duration: const Duration(milliseconds: 300), curve: Curves.linear);
      await _controller.animateTo(_randomTurns(), duration: const Duration(seconds: 4), curve: Curves.easeOutQuart);

      final reward = await FirebaseService().startSpinAndGetReward(uid: user.uid, options: _rewards);

      await context.read<AdsService>().showRewarded(onEarned: (AdWithoutView ad, RewardItem item) {});

      if (mounted) {
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Congratulations!'),
            content: Text('You won $reward points'),
            actions: [
              TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('OK')),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _spinning = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final wheelSize = size.width * 0.8;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: wheelSize,
            height: wheelSize,
            child: AnimatedBuilder(
              animation: _animation,
              builder: (context, child) {
                return Transform.rotate(
                  angle: _animation.value * 2 * pi,
                  child: child,
                );
              },
              child: CustomPaint(
                painter: _WheelPainter(rewards: _rewards),
              ),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _spinning ? null : () => _spin(context),
            child: _spinning
                ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Spin'),
          ),
        ],
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  final List<int> rewards;
  _WheelPainter({required this.rewards});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = size.width / 2;
    final sweep = 2 * pi / rewards.length;
    final paint = Paint()..style = PaintingStyle.fill;
    final textPainter = TextPainter(textAlign: TextAlign.center, textDirection: TextDirection.ltr);
    for (int i = 0; i < rewards.length; i++) {
      paint.color = i.isEven ? Colors.indigo : Colors.deepOrange;
      final start = i * sweep;
      canvas.drawArc(Rect.fromCircle(center: center, radius: radius), start, sweep, true, paint);
      final textSpan = TextSpan(text: '${rewards[i]}', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold));
      textPainter.text = textSpan;
      textPainter.layout();
      final angle = start + sweep / 2;
      final textOffset = center + Offset(cos(angle), sin(angle)) * radius * 0.6 - Offset(textPainter.width / 2, textPainter.height / 2);
      textPainter.paint(canvas, textOffset);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

