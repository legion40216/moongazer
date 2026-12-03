import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'providers/reminder_providers.dart';
import 'ui/theme/app_theme.dart';
import 'ui/screens/main_screen.dart';

class MoonGazerApp extends ConsumerWidget {
  const MoonGazerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Creating the scheduler starts keeping OS reminders in sync with the
    // user's preferences for as long as the app is alive.
    ref.read(reminderSchedulerProvider);

    // Force portrait + status-bar style
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppColors.background,
      systemNavigationBarIconBrightness: Brightness.light,
    ));

    return MaterialApp(
      title: 'MoonGazer',
      theme: AppTheme.dark,
      debugShowCheckedModeBanner: false,
      home: const MainScreen(),
    );
  }
}
