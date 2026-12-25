import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:expense_tracker/core/theme/app_colors.dart';
import 'package:expense_tracker/core/theme/app_tokens.dart';

/// Main scaffold with 5 primary navigation branches.
///
/// Uses [StatefulShellRoute.indexedStack] for state preservation across tabs.
/// Root horizontal swipe gesture was intentionally removed so list Slidable
/// drawers and horizontal charts/scroll views operate without gesture conflict.
class MainShell extends StatefulWidget {
  final StatefulNavigationShell navigationShell;

  const MainShell({super.key, required this.navigationShell});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: AppTokens.motionFast,
    );
    _fadeAnim = const AlwaysStoppedAnimation(1.0);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _switchTo(int newIndex) {
    final current = widget.navigationShell.currentIndex;
    if (newIndex == current) return;

    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    widget.navigationShell.goBranch(
      newIndex,
      initialLocation: false,
    );

    if (reduceMotion) {
      _fadeAnim = const AlwaysStoppedAnimation(1.0);
      return;
    }

    _fadeAnim = Tween<double>(begin: 0.84, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOut),
    );
    _ctrl
      ..reset()
      ..forward();
  }

  void _onNavTap(int index) {
    HapticFeedback.selectionClick();
    _switchTo(index);
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = widget.navigationShell.currentIndex;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: FadeTransition(
        opacity: _fadeAnim,
        child: widget.navigationShell,
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(
            top: BorderSide(color: AppColors.border, width: 1),
          ),
        ),
        child: SafeArea(
          top: false,
          child: BottomNavigationBar(
            currentIndex: currentIndex,
            onTap: _onNavTap,
            type: BottomNavigationBarType.fixed,
            backgroundColor: AppColors.surface,
            selectedItemColor: AppColors.primaryLight,
            unselectedItemColor: AppColors.textSecondary,
            selectedFontSize: 12,
            unselectedFontSize: 12,
            elevation: 0,
            items: [
              BottomNavigationBarItem(
                icon: Icon(
                  currentIndex == 0 ? Icons.home_rounded : Icons.home_outlined,
                ),
                label: 'Dashboard',
              ),
              BottomNavigationBarItem(
                icon: Icon(
                  currentIndex == 1
                      ? Icons.receipt_long_rounded
                      : Icons.receipt_long_outlined,
                ),
                label: 'Transactions',
              ),
              BottomNavigationBarItem(
                icon: Icon(
                  currentIndex == 2
                      ? Icons.calendar_month_rounded
                      : Icons.calendar_month_outlined,
                ),
                label: 'Calendar',
              ),
              BottomNavigationBarItem(
                icon: Icon(
                  currentIndex == 3
                      ? Icons.donut_large_rounded
                      : Icons.donut_large_outlined,
                ),
                label: 'Breakdown',
              ),
              BottomNavigationBarItem(
                icon: Icon(
                  currentIndex == 4
                      ? Icons.flight_rounded
                      : Icons.flight_outlined,
                ),
                label: 'Travel',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
