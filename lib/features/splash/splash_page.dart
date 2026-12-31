import 'package:flutter/material.dart';
import '../../core/theme.dart';

class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: C.bg,
        body: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: .82, end: 1),
            duration: const Duration(milliseconds: 650),
            curve: Curves.easeOutBack,
            builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset('assets/logo.png', width: 104, height: 104, fit: BoxFit.contain),
                const SizedBox(height: 20),
                Text('MAMBANDA', style: display(21, w: FontWeight.w800, color: C.lime)),
                const SizedBox(height: 8),
                const Text('Music from home, for everywhere.', style: TextStyle(color: C.mute)),
                const SizedBox(height: 28),
                const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: C.lime)),
              ],
            ),
          ),
        ),
      );
}
