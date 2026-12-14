import 'package:flutter/material.dart';
import 'package:innerwall_frontend/views/auth/login_screen.dart';
import 'package:innerwall_frontend/views/splash_screen.dart';

void main() {
  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'InnerWall Security',
      theme: ThemeData(
        primaryColor: const Color.fromARGB(255, 79, 209, 197),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color.fromARGB(255, 79, 209, 197),
          primary: const Color.fromARGB(255, 79, 209, 197),
        ),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          elevation: 0,
          foregroundColor: Colors.black,
        ),
      ),
      home: const SplashScreenView(),
      routes: {
        '/login': (context) => const LoginScreenView(),
        '/splash': (context) => const SplashScreenView(),
      },
    );
  }
}