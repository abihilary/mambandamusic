import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../widgets/app_bottom_nav.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;
  @override
  Widget build(BuildContext context) => PopScope(
        canPop: shell.currentIndex == 0,
        // The phone's Back button goes to Home before it leaves the app.
        onPopInvokedWithResult: (left, _) { if (!left) shell.goBranch(0); },
        child: Scaffold(extendBody: true, body: shell, bottomNavigationBar: AppBottomArea(shell: shell)),
      );
}
