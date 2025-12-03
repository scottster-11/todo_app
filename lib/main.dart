import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:todo_app/pages/home/home_page.dart';
import 'package:todo_app/pages/sign_in/sign_in_page.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:todo_app/theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: const FirebaseOptions(
    apiKey: "AIzaSyCtsTnOEPfvrl_DkWFK2tXXNVdS3XlmBtc",
    authDomain: "vedppa-7f456.firebaseapp.com",
    projectId: "vedppa-7f456",
    storageBucket: "vedppa-7f456.firebasestorage.app",
    messagingSenderId: "996691625775",
    appId: "1:996691625775:web:16c78290bfb61e611f83da",
    ),
  );
  tz.initializeTimeZones();
  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Color>(
      valueListenable: AppTheme.accentColor,
      builder: (context, seed, _) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            colorSchemeSeed: seed,
            textTheme: GoogleFonts.robotoTextTheme(),
            useMaterial3: true,
          ),
          darkTheme: ThemeData(
            brightness: Brightness.dark,
            colorSchemeSeed: seed,
            textTheme: GoogleFonts.robotoTextTheme().apply(bodyColor: Colors.white),
            useMaterial3: true,
          ),
          themeMode: ThemeMode.system,
          title: 'Veddpa',
          home: StreamBuilder(
            stream: FirebaseAuth.instance.authStateChanges(),
            builder: (context, asyncSnapshot) {
              if (asyncSnapshot.connectionState == ConnectionState.waiting) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }
              if (asyncSnapshot.hasData && asyncSnapshot.data != null) {
                return const HomePage();
              }
              return SignInPage();
            },
          ),
        );
      },
    );
  }
}
