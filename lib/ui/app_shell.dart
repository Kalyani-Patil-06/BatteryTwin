import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/state/twin_controller.dart';
import '../main.dart';
import 'screens/mission_runner_screen.dart';
import 'screens/proof_screen.dart';
import 'screens/simulator_screen.dart';
import 'screens/twin_dashboard_screen.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _tabIndex = 0;

  static const _screens = [
    TwinDashboardScreen(),
    SimulatorScreen(),
    MissionRunnerScreen(),
    ProofScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final safePct = ref.watch(
      twinControllerProvider.select(
        (s) => s.policyPlan.optimizedForecast.successPercent,
      ),
    );

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 62,
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: AppColors.darkSurface,
                borderRadius: BorderRadius.circular(9),
              ),
              child: const Icon(
                Icons.bolt_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'BatteryTwin',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 18,
                color: AppColors.textPrimary,
                letterSpacing: -0.3,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.mintSoft,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.mintBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.verified_user_outlined,
                    size: 14,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '$safePct% Safe',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: _tabIndex,
        children: _screens,
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(
            top: BorderSide(color: AppColors.cardBorder, width: 1),
          ),
        ),
        child: NavigationBar(
          height: 66,
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          indicatorColor: AppColors.mintSoft,
          selectedIndex: _tabIndex,
          onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined, color: AppColors.textSecondary),
              selectedIcon: Icon(Icons.home_rounded, color: AppColors.primary),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.route_outlined, color: AppColors.textSecondary),
              selectedIcon: Icon(Icons.route_rounded, color: AppColors.primary),
              label: 'Plan',
            ),
            NavigationDestination(
              icon: Icon(Icons.play_circle_outline_rounded,
                  color: AppColors.textSecondary),
              selectedIcon: Icon(Icons.play_circle_filled_rounded,
                  color: AppColors.primary),
              label: 'Runner',
            ),
            NavigationDestination(
              icon: Icon(Icons.show_chart_rounded,
                  color: AppColors.textSecondary),
              selectedIcon:
                  Icon(Icons.insights_rounded, color: AppColors.primary),
              label: 'Proof',
            ),
          ],
        ),
      ),
    );
  }
}
