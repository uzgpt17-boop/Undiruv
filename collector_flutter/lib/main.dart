import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/app_controller.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';

const Color ink = Color(0xFF111315);
const Color canvas = Color(0xFFF5F6F7);
const Color line = Color(0xFFE5E7EA);
const Color muted = Color(0xFF777E87);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Intl locale data is not initialized automatically in a native Flutter app.
  // The customer card displays dates and currency using Uzbek locale data.
  await initializeDateFormatting('uz_UZ');

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint('UNDIRUV Flutter framework error: ${details.exceptionAsString()}');
    debugPrintStack(stackTrace: details.stack);
  };
  PlatformDispatcher.instance.onError = (error, stackTrace) {
    debugPrint('UNDIRUV uncaught async error: $error');
    debugPrintStack(stackTrace: stackTrace);
    return true;
  };

  // Never leave a broken widget subtree looking like a blank white page.
  // Show a readable diagnostic fallback and keep the route recoverable.
  ErrorWidget.builder = (details) {
    debugPrint('UNDIRUV Flutter build error: ${details.exceptionAsString()}');
    return _BuildErrorFallback(details: details);
  };

  final controller = AppController.instance;
  String? startupError;
  try {
    await controller.initialize();
  } catch (e) {
    startupError = e.toString();
  }
  runApp(UndiruvApp(controller: controller, startupError: startupError));
}

class UndiruvApp extends StatelessWidget {
  const UndiruvApp({super.key, required this.controller, this.startupError});

  final AppController controller;
  final String? startupError;

  @override
  Widget build(BuildContext context) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: canvas,
      colorScheme: const ColorScheme.light(
        primary: ink,
        onPrimary: Colors.white,
        secondary: Color(0xFF4B535D),
        surface: Colors.white,
        onSurface: ink,
        error: Color(0xFFB42318),
      ),
      textTheme: const TextTheme(
        headlineSmall: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: ink, letterSpacing: -0.6),
        titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink, letterSpacing: -0.4),
        titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ink),
        bodyLarge: TextStyle(fontSize: 14, color: ink, height: 1.4),
        bodyMedium: TextStyle(fontSize: 13, color: Color(0xFF444B53), height: 1.35),
        bodySmall: TextStyle(fontSize: 11, color: muted, height: 1.35),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: canvas,
        foregroundColor: ink,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: line),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF7F8F9),
        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: line)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: line)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: ink, width: 1.4)),
        errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: Color(0xFFB42318))),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: ink,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 50),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          minimumSize: const Size(44, 46),
          side: const BorderSide(color: line),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      dividerTheme: const DividerThemeData(color: line, thickness: 1, space: 1),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ink,
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );

    return MaterialApp(
      title: 'UNDIRUV Yig‘uvchi',
      debugShowCheckedModeBanner: false,
      theme: base,
      home: startupError != null
          ? _StartupError(message: startupError!)
          : AnimatedBuilder(
              animation: controller,
              builder: (context, _) {
                if (controller.profile == null) return LoginScreen(controller: controller);
                return HomeScreen(controller: controller);
              },
            ),
    );
  }
}

class _BuildErrorFallback extends StatelessWidget {
  const _BuildErrorFallback({required this.details});

  final FlutterErrorDetails details;

  @override
  Widget build(BuildContext context) {
    final message = details.exceptionAsString();
    return Material(
      color: Colors.white,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  size: 42,
                  color: Color(0xFFB42318),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Bu oynani ko‘rsatishda xatolik yuz berdi',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                SelectableText(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: Color(0xFF667085)),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () {
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  },
                  icon: const Icon(Icons.arrow_back_rounded),
                  label: const Text('Mijozlar ro‘yxatiga qaytish'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StartupError extends StatelessWidget {
  const _StartupError({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline_rounded, size: 44),
                const SizedBox(height: 16),
                const Text('Ilova ishga tushmadi', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text(message, textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      );
}
