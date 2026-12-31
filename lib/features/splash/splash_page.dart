import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../state/store.dart';

class SplashPage extends ConsumerWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(storeProvider.select((s) => s.loadState));
    final problem = switch (state) {
      LoadState.offline => 'You are offline. Check your connection, then try again.',
      LoadState.failed => 'Mambanda could not load. Please try again.',
      _ => null,
    };
    return Scaffold(
      backgroundColor: C.bg,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: .82, end: 1),
              duration: const Duration(milliseconds: 650),
              curve: Curves.easeOutBack,
              builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
              child: Image.asset('assets/logo.png', width: 104, height: 104, fit: BoxFit.contain),
            ),
            const SizedBox(height: 20),
            Text('MAMBANDA', style: display(21, w: FontWeight.w800, color: C.lime)),
            const SizedBox(height: 8),
            Text(problem ?? 'Music from home, for everywhere.', textAlign: TextAlign.center, style: const TextStyle(color: C.mute)),
            const SizedBox(height: 28),
            if (problem == null)
              const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: C.lime))
            else
              FilledButton(onPressed: ref.read(storeProvider).retry, child: const Text('Try again')),
          ]),
        ),
      ),
    );
  }
}
