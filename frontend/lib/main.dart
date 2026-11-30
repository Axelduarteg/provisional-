import 'package:flutter/material.dart';
import 'screens/dashboard_screen.dart';

void main() {
  runApp(const EarthquakeApp());
}

class AppColors {
  static const background = Color(0xFFF7F9FC);
  static const cardBg = Colors.white;
  static const textPrimary = Color(0xFF2D3748);
  static const textSecondary = Color(0xFF718096);
  
  // Soft accents matching the images
  static const red = Color(0xFFE53E3E);
  static const green = Color(0xFF38A169);
  static const orange = Color(0xFFED8936);
  static const blue = Color(0xFF4299E1);
  static const purple = Color(0xFF9F7AEA);
}

class EarthquakeApp extends StatelessWidget {
  const EarthquakeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Grupo 7 · Análisis Sísmico',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: AppColors.background,
        colorSchemeSeed: AppColors.blue,
        useMaterial3: true,
        fontFamily: 'Segoe UI',
        textTheme: const TextTheme(
          bodyMedium: TextStyle(color: AppColors.textPrimary),
          bodySmall: TextStyle(color: AppColors.textSecondary),
        ),
        cardTheme: CardThemeData(
          color: AppColors.cardBg,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: Colors.grey.shade200),
          ),
        ),
      ),
      home: const DashboardScreen(),
    );
  }
}