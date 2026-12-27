import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:get/get.dart';
import 'package:nb_utils/nb_utils.dart';
import 'configs.dart';
import 'screens/auth/login_screen.dart';
import 'screens/home_shell.dart';
import 'services/prescription_service.dart';
import 'services/storage_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initialize();
  final storage = await Get.putAsync(() => StorageService().init());
  Get.put(PrescriptionService().init());

  runApp(ConsultIAApp(initialLoggedIn: storage.isLoggedIn.value));
}

class ConsultIAApp extends StatelessWidget {
  final bool initialLoggedIn;

  const ConsultIAApp({super.key, required this.initialLoggedIn});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: APP_NAME,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      locale: const Locale('fr', 'FR'),
      supportedLocales: const [
        Locale('fr', 'FR'),
        Locale('en', 'US'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: initialLoggedIn ? const HomeShell() : const LoginScreen(),
    );
  }
}
