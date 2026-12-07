import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/constants/app_colors.dart';
import 'screens/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  final backendConfigured = supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  if (backendConfigured) {
    await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
  }

  runApp(ShareTripApp(backendConfigured: backendConfigured));
}

class ShareTripApp extends StatelessWidget {
  final bool backendConfigured;
  const ShareTripApp({super.key, required this.backendConfigured});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ShareTrip',
      theme: ThemeData(
        fontFamily: 'Inter',
        scaffoldBackgroundColor: AppColors.bgLight,
      ),
      home: backendConfigured ? const LoginScreen() : const _BackendSetupScreen(),
    );
  }
}

class _BackendSetupScreen extends StatelessWidget {
  const _BackendSetupScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: const [
            Icon(Icons.cloud_off_outlined, size: 54, color: AppColors.primaryPurple),
            SizedBox(height: 18),
            Text('Supabase is not configured', style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
            SizedBox(height: 10),
            Text('Create the new Supabase project, then run the app with SUPABASE_URL and SUPABASE_ANON_KEY dart-defines.', textAlign: TextAlign.center),
          ]),
        ),
      ),
    );
  }
}
