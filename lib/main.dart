import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app.dart';
import 'state/lock_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false; // Poppins ships in assets/fonts
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Poppins'], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light, systemNavigationBarColor: Colors.black));
  final lockScreen = await LockScreen.start();
  runApp(ProviderScope(overrides: [lockScreenProvider.overrideWithValue(lockScreen)], child: const MambandaApp()));
}
