import 'package:flutter/material.dart';

import 'api.dart';
import 'i18n.dart';
import 'theme.dart';
import 'widgets.dart';
import 'screens/auth_screen.dart';
import 'screens/lobby_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ApiClient.instance.loadSettings();
  await loadLang();
  runApp(const PattiApp());
}

class PattiApp extends StatelessWidget {
  const PattiApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Rebuild the whole app when the language toggles so every screen
    // re-renders with the new strings and digit style.
    return ValueListenableBuilder<String>(
      valueListenable: langNotifier,
      builder: (context, _, __) {
        return MaterialApp(
          title: 'Patti Circle',
          theme: AppTheme.theme,
          debugShowCheckedModeBanner: false,
          home: const SplashScreen(),
        );
      },
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (!mounted) return;
      final api = ApiClient.instance;
      final next = (api.token != null && api.currentUser != null)
          ? const LobbyScreen()
          : const AuthScreen();
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => next),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppTheme.bg, AppTheme.feltDark],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [AppTheme.gold, AppTheme.goldDark],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.gold.withValues(alpha: 0.5),
                      blurRadius: 24,
                      spreadRadius: 4,
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: const Text(
                  '♠',
                  style: TextStyle(fontSize: 52, color: Colors.black),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'PATTI CIRCLE',
                style: TextStyle(
                  color: AppTheme.gold,
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 3,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'পাত্তি সার্কেল • Teen Patti & More',
                style: TextStyle(color: AppTheme.cream, fontSize: 14),
              ),
              const SizedBox(height: 28),
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PokerChip(value: 100),
                  SizedBox(width: 10),
                  PokerChip(value: 500),
                  SizedBox(width: 10),
                  PokerChip(value: 1000),
                ],
              ),
              const SizedBox(height: 32),
              const CircularProgressIndicator(color: AppTheme.gold),
            ],
          ),
        ),
      ),
    );
  }
}
