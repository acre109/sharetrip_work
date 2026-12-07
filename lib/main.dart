
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/constants/app_colors.dart';
import 'screens/login_screen.dart';
import 'config/supabase_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Supabase.initialize(
      url: SupabaseConfig.url,
      publishableKey: SupabaseConfig.publishableKey,
    );

    runApp(const ShareTripApp(backendConfigured: true));
  } catch (e, stackTrace) {
    debugPrint('Supabase initialization failed: $e');
    debugPrintStack(stackTrace: stackTrace);

    runApp(const ShareTripApp(backendConfigured: false));
  }
}

class ShareTripApp extends StatelessWidget {
  final bool backendConfigured;

  const ShareTripApp({
    super.key,
    required this.backendConfigured,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ShareTrip',
      theme: ThemeData(
        fontFamily: 'Inter',
        scaffoldBackgroundColor: AppColors.bgLight,
      ),
      home: backendConfigured
          ? const LoginScreen()
          : const _BackendSetupScreen(),
    );
  }
}

class _BackendSetupScreen extends StatelessWidget {
  const _BackendSetupScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
        backgroundColor: AppColors.bgLight,
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.cloud_off_outlined,
                size: 54,
                color: AppColors.primaryPurple,
              ),
              SizedBox(height: 18),
              Text(
                'Supabase connection failed',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 10),
              Text(
                'Check your Supabase URL and publishable key, '
                'then restart ShareTrip.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
