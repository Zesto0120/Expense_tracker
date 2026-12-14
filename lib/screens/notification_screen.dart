
import 'package:flutter/material.dart';

import '../models/category.dart';
import '../state/expense_store.dart';
import '../theme/app_colors.dart';
import '../utils/format.dart';
import 'budget_screen.dart';

class NotificationScreen extends StatelessWidget {
  const NotificationScreen({super.key});

  Future<void> _updateLimit(
    BuildContext context,
    Category category,
  ) async {
    await showCategoryBudgetEditor(context, category);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

  

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Notifications',
          style: TextStyle(
            color: colors.textDark,
            fontWeight: FontWeight.w700,
          ),
        ),
        iconTheme: IconThemeData(
          color: colors.textDark,
        ),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final alerts = store.budgetAlerts;

          if (alerts.isEmpty) {
            return _emptyState(colors);
          }

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Budget Reminders',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: colors.textDark,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Keep track of your monthly category spending.',
                style: TextStyle(
                  color: colors.textMuted,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 16),
              ...alerts.map(
                (alert) => _AlertCard(
                  alert: alert,
                  colors: colors,
                  onUpdateLimit: () => _updateLimit(
                    context,
                    alert.category,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _emptyState(AppPalette colors) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.notifications_none_rounded,
              size: 64,
              color: colors.textMuted.withAlpha(120),
            ),
            const SizedBox(height: 16),
            Text(
              'You’re all caught up!',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: colors.textDark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'No category budgets are approaching their limits.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({
    required this.alert,
    required this.colors,
    required this.onUpdateLimit,
  });

  final BudgetAlert alert;
  final AppPalette colors;
  final VoidCallback onUpdateLimit;

  Color get alertColor {
    switch (alert.level) {
      case BudgetAlertLevel.approaching:
        return Colors.orange;
      case BudgetAlertLevel.reached:
        return Colors.deepOrange;
      case BudgetAlertLevel.exceeded:
        return AppColors.expense;
    }
  }

  String get status {
    switch (alert.level) {
      case BudgetAlertLevel.approaching:
        return 'Approaching limit';
      case BudgetAlertLevel.reached:
        return 'Budget reached';
      case BudgetAlertLevel.exceeded:
        return 'Budget exceeded';
    }
  }

  @override
  Widget build(BuildContext context) {
    final ratio = (alert.spent / alert.limit).clamp(0.0, 1.0);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: alert.category.color.withAlpha(34),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  alert.category.icon,
                  color: alert.category.color,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      alert.category.label,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: colors.textDark,
                      ),
                    ),
                    Text(
                      status,
                      style: TextStyle(
                        fontSize: 12,
                        color: alertColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${alert.percentage}%',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: alertColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            '${peso(alert.spent)} spent of ${peso(alert.limit)}',
            style: TextStyle(
              color: colors.textDark,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 9),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 9,
              backgroundColor: colors.background,
              valueColor: AlwaysStoppedAnimation<Color>(alertColor),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            alert.message,
            style: TextStyle(
              fontSize: 12,
              color: colors.textMuted,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onUpdateLimit,
              icon: const Icon(Icons.edit_rounded, size: 17),
              label: const Text('Update Limit'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: BorderSide(
                  color: AppColors.primary.withAlpha(130),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
