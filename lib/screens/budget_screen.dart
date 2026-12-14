
import 'package:flutter/material.dart';

import '../models/category.dart';
import '../state/expense_store.dart';
import '../theme/app_colors.dart';
import '../utils/format.dart';
import '../widgets/limit_card.dart';

/// Opens the same category budget editor from anywhere in the app.
Future<void> showCategoryBudgetEditor(
  BuildContext context,
  Category category,
) async {
  final currentLimit = store.categoryLimitFor(category);

  final newLimit = await showDialog<double>(
    context: context,
    builder: (_) => _EditBudgetDialog(
      category: category,
      initialLimit: currentLimit,
    ),
  );

  if (newLimit == null || !context.mounted) return;

  try {
    await store.setCategoryLimit(category, newLimit);

    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${category.label} budget updated successfully!'),
      ),
    );
  } catch (e) {
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Failed to update budget: $e')),
    );
  }
}

class BudgetScreen extends StatelessWidget {
  const BudgetScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final categories = Category.expenseOptions;
    final colors = AppColors.of(context);

    return Container(
      color: colors.background,
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
            children: [
              Text(
                'Spending Limits',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: colors.textDark,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Tap a card to set your limit',
                style: TextStyle(color: colors.textMuted),
              ),
              const SizedBox(height: 6),
              ...Period.values.map((p) => LimitCard(period: p)),
              const SizedBox(height: 24),
              Text(
                'Category Budget (this month)',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: colors.textDark,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Track and edit your monthly category limits',
                style: TextStyle(color: colors.textMuted),
              ),
              const SizedBox(height: 6),
              ...categories.map(
                (category) => _BudgetCard(
                  category: category,
                  spent: store.spentThisMonth(category),
                  limit: store.categoryLimitFor(category),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _BudgetCard extends StatelessWidget {
  const _BudgetCard({
    required this.category,
    required this.spent,
    required this.limit,
  });

  final Category category;
  final double spent;
  final double? limit;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    final hasLimit = limit != null && limit! > 0;
    final ratio = hasLimit
        ? (spent / limit!).clamp(0.0, 1.0)
        : 0.0;

    final over = hasLimit && spent > limit!;

    final barColor = over
        ? AppColors.expense
        : ratio >= 0.8
            ? AppColors.accent
            : category.color;

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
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
                child: Icon(
                  category.icon,
                  color: category.color,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.label,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: colors.textDark,
                      ),
                    ),
                    Text(
                      hasLimit
                          ? '${peso(spent)} of ${peso(limit!)}'
                          : '${peso(spent)} spent • No limit set',
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (hasLimit)
                Text(
                  over ? 'Over' : '${(ratio * 100).round()}%',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: over
                        ? AppColors.expense
                        : colors.textDark,
                  ),
                ),
              IconButton(
                onPressed: () => showCategoryBudgetEditor(
                  context,
                  category,
                ),
                icon: const Icon(
                  Icons.edit_rounded,
                  size: 19,
                ),
                color: AppColors.primary,
                tooltip: 'Edit ${category.label} budget',
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: colors.border,
              valueColor: AlwaysStoppedAnimation<Color>(
                hasLimit ? barColor : colors.border,
              ),
            ),
          ),
          if (!hasLimit)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Tap the pencil to set a monthly limit.',
                  style: TextStyle(
                    fontSize: 11,
                    color: colors.textMuted,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _EditBudgetDialog extends StatefulWidget {
  const _EditBudgetDialog({
    required this.category,
    required this.initialLimit,
  });

  final Category category;
  final double? initialLimit;

  @override
  State<_EditBudgetDialog> createState() => _EditBudgetDialogState();
}

class _EditBudgetDialogState extends State<_EditBudgetDialog> {
  late final TextEditingController _controller;
  String? _errorText;

  @override
  void initState() {
    super.initState();

    _controller = TextEditingController(
      text: widget.initialLimit?.toStringAsFixed(0) ?? '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final amount = double.tryParse(_controller.text.trim());

    if (amount == null || !amount.isFinite || amount <= 0) {
      setState(() {
        _errorText = 'Enter a valid amount greater than zero.';
      });
      return;
    }

    Navigator.of(context).pop(amount);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return AlertDialog(
      backgroundColor: colors.surface,
      title: Text(
        '${widget.initialLimit == null ? 'Set' : 'Edit'} '
        '${widget.category.label} Budget',
        style: TextStyle(color: colors.textDark),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(
          decimal: true,
        ),
        style: TextStyle(color: colors.textDark),
        decoration: InputDecoration(
          labelText: 'Monthly spending limit',
          labelStyle: TextStyle(color: colors.textMuted),
          prefixText: '₱ ',
          prefixStyle: TextStyle(color: colors.textDark),
          border: const OutlineInputBorder(),
          errorText: _errorText,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
