import 'package:flutter/material.dart';
import 'core/theme.dart';
import 'features/splash/splash_screen.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Accountifier',
      theme: AppTheme.lightTheme, // uses your theme.dart
      debugShowCheckedModeBanner: false, // hides debug banner
      home: const SplashScreen(), // shows the splash screen
    );
  }
}
