import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ui/app_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: BatteryTwinApp()));
}

class AppColors {
  const AppColors._();

  static const scaffold = Color(0xFFF6F9F8);
  static const card = Color(0xFFFFFFFF);
  static const cardBorder = Color(0xFFE2EBE7);
  static const darkSurface = Color(0xFF0F2922);
  static const darkSurfaceMuted = Color(0xFF1A3A31);
  static const primary = Color(0xFF128061);
  static const mintSoft = Color(0xFFE6F4EF);
  static const mintBorder = Color(0xFFA7DFCA);
  static const mintText = Color(0xFF34D399);
  static const danger = Color(0xFFD9464F);
  static const dangerSoft = Color(0xFFFDF2F2);
  static const dangerBorder = Color(0xFFF3BFC2);
  static const chartBlue = Color(0xFF136F8A);
  static const saverBlue = Color(0xFF2563EB);
  static const textPrimary = Color(0xFF0F241F);
  static const textSecondary = Color(0xFF5D706B);
  static const pillTrack = Color(0xFFEAF1EE);
}

class BatteryTwinApp extends StatelessWidget {
  const BatteryTwinApp({super.key});

  @override
  Widget build(BuildContext context) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        brightness: Brightness.light,
        surface: AppColors.card,
      ),
      scaffoldBackgroundColor: AppColors.scaffold,
    );

    return MaterialApp(
      title: 'BatteryTwin',
      debugShowCheckedModeBanner: false,
      theme: base.copyWith(
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.scaffold,
          foregroundColor: AppColors.textPrimary,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          color: AppColors.card,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: AppColors.cardBorder, width: 1),
          ),
        ),
        sliderTheme: SliderThemeData(
          activeTrackColor: AppColors.darkSurface,
          inactiveTrackColor: AppColors.pillTrack,
          thumbColor: AppColors.darkSurface,
          overlayColor: AppColors.primary.withValues(alpha: 0.14),
          trackHeight: 4,
        ),
      ),
      home: const AppShell(),
    );
  }
}
