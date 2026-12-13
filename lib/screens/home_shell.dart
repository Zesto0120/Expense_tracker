import 'package:flutter/material.dart';

import '../state/expense_store.dart';
import '../theme/app_colors.dart';
import 'add_transaction_sheet.dart';
import 'budget_screen.dart';
import 'dashboard_screen.dart';
import 'history_screen.dart';
import 'profile_screen.dart';

/// The frame around the app: bottom navigation + the round "+" button.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0; // 0 Home, 1 History, 2 Budget, 3 Profile

  void _goTo(int i) => setState(() => _index = i);

  Future<void> _addTransaction() async {
    final isIncome = await showAddTransactionSheet(context);
    if (!mounted || isIncome == null) return; // cancelled

    // After saving from Budget/Profile, jump back to Home so the user sees it.
    if (_index > 1) setState(() => _index = 0);

    // Warn the user if this expense is past any of their limits.
    final over = isIncome ? <Period>[] : store.exceededLimits;
    final names = over.map((p) => p.label.toLowerCase()).join(', ');

    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(
            over.isEmpty
                ? (isIncome ? 'Income added' : 'Expense added')
                : 'Warning: you are over your limit for $names',
          ),
          backgroundColor: over.isEmpty ? null : AppColors.expense,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      DashboardScreen(onSeeAll: () => _goTo(1)),
      const HistoryScreen(),
      const BudgetScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      body: SafeArea(bottom: false, child: pages[_index]),
      floatingActionButton: FloatingActionButton(
        onPressed: _addTransaction,
        tooltip: 'Add transaction',
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        shape: const CircleBorder(),
        child: const Icon(Icons.add_rounded, size: 30),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: BottomAppBar(
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: const CircularNotchedRectangle(),
        notchMargin: 8,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            _NavItem(
              icon: Icons.dashboard_rounded,
              label: 'Home',
              selected: _index == 0,
              onTap: () => _goTo(0),
            ),
            _NavItem(
              icon: Icons.swap_horiz_rounded,
              label: 'History',
              selected: _index == 1,
              onTap: () => _goTo(1),
            ),
            const SizedBox(width: 72), // empty space under the + button
            _NavItem(
              icon: Icons.pie_chart_rounded,
              label: 'Budget',
              selected: _index == 2,
              onTap: () => _goTo(2),
            ),
            _NavItem(
              icon: Icons.person_rounded,
              label: 'Profile',
              selected: _index == 3,
              onTap: () => _goTo(3),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primary : AppColors.textMuted;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: color,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
