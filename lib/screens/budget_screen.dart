import 'package:flutter/material.dart';

import '../models/category.dart';
import '../state/expense_store.dart';
import '../theme/app_colors.dart';
import '../utils/format.dart';
import '../widgets/limit_card.dart';

/// Budget tab: one progress bar per category for the current month.
class BudgetScreen extends StatelessWidget {
  const BudgetScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final budgeted = Category.values
        .where((c) => c.monthlyLimit != null)
        .toList();

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
          children: [
            const Text(
              'Spending Limits',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 2),
            const Text(
              'Tap a card to set your limit',
              style: TextStyle(color: AppColors.textMuted),
            ),
            const SizedBox(height: 6),
            ...Period.values.map((p) => LimitCard(period: p)),
            const SizedBox(height: 24),
            const Text(
              'Category Budget (this month)',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 2),
            const Text(
              'Bars turn amber near the limit and red when over',
              style: TextStyle(color: AppColors.textMuted),
            ),
            const SizedBox(height: 6),
            ...budgeted.map(
              (c) => _BudgetCard(category: c, spent: store.spentThisMonth(c)),
            ),
          ],
        );
      },
    );
  }
}

class _BudgetCard extends StatelessWidget {
  const _BudgetCard({required this.category, required this.spent});

  final Category category;
  final double spent;

  @override
  Widget build(BuildContext context) {
    final limit = category.monthlyLimit!;
    final ratio = (spent / limit).clamp(0.0, 1.0);
    final over = spent > limit;
    final barColor = over
        ? AppColors.expense
        : ratio > 0.8
        ? AppColors.accent
        : category.color;

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: category.color.withAlpha(34),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(category.icon, color: category.color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.label,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textDark,
                      ),
                    ),
                    Text(
                      '${peso(spent)} of ${peso(limit)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                over ? 'Over' : '${(ratio * 100).round()}%',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: over ? AppColors.expense : AppColors.textDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: AppColors.background,
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
        ],
      ),
    );
  }
}
