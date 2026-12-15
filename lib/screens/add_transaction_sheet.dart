
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/category.dart';
import '../state/expense_store.dart';
import '../theme/app_colors.dart';

Future<bool?> showAddTransactionSheet(BuildContext context) {
  final colors = AppColors.of(context);

  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: colors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (_) => const _AddSheet(),
  );
}

class _AddSheet extends StatefulWidget {
  const _AddSheet();

  @override
  State<_AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends State<_AddSheet> {
  final _amountCtrl = TextEditingController();
  final _titleCtrl = TextEditingController();

  bool _isIncome = false;
  Category _category = Category.food;

  String _selectedPeriod = 'Today';
  DateTime _transactionDate = DateTime.now();

  String? _error;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _titleCtrl.dispose();
    super.dispose();
  }

  void _setType(bool income) {
    setState(() {
      _isIncome = income;
      _category = income ? Category.salary : Category.food;
    });
  }

  void _setPeriod(String period) {
    setState(() {
      _selectedPeriod = period;
      _transactionDate = DateTime.now();
    });
  }

  DateTime _weekStart(DateTime date) {
    return DateTime(
      date.year,
      date.month,
      date.day - (date.weekday - 1),
    );
  }

  DateTime _monthStart(DateTime date) {
    return DateTime(date.year, date.month, 1);
  }

  DateTime _monthEnd(DateTime date) {
    return DateTime(date.year, date.month + 1, 0);
  }

  String _formatDate(DateTime date) {
    const months = [
      'January', 'February', 'March', 'April',
      'May', 'June', 'July', 'August',
      'September', 'October', 'November', 'December',
    ];

    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  Future<void> _selectDate() async {
    final now = DateTime.now();

    final firstDate = switch (_selectedPeriod) {
      'This Week' => _weekStart(now),
      'This Month' => _monthStart(now),
      _ => DateTime(now.year, now.month, now.day),
    };

    final lastDate = switch (_selectedPeriod) {
      'This Week' => firstDate.add(const Duration(days: 6)),
      'This Month' => _monthEnd(now),
      _ => DateTime(now.year, now.month, now.day),
    };

    final selected = await showDatePicker(
      context: context,
      initialDate: _transactionDate,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: 'Select transaction date',
    );

    if (selected != null && mounted) {
      setState(() {
        _transactionDate = selected;
      });
    }
  }

  Future<void> _save() async {
    final amount = double.tryParse(_amountCtrl.text.trim());

    if (amount == null || !amount.isFinite || amount <= 0) {
      setState(() {
        _error = 'Enter an amount greater than zero';
      });
      return;
    }

    final title = _titleCtrl.text.trim();

    // Today always uses the actual current date.
    final date = _selectedPeriod == 'Today'
        ? DateTime.now()
        : _transactionDate;

    try {
      await store.add(
        title: title.isEmpty ? _category.label : title,
        category: _category,
        amount: amount,
        isIncome: _isIncome,
        date: date,
      );

      if (!mounted) return;
      Navigator.pop(context, _isIncome);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not save transaction. Please try again.';
      });
    }
  }

  InputDecoration _decoration(
    String hint, {
    String? prefix,
    required AppPalette colors,
  }) {
    OutlineInputBorder border(Color color, [double width = 1]) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color, width: width),
      );
    }

    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: colors.textMuted),
      prefixText: prefix,
      prefixStyle: TextStyle(color: colors.textDark),
      counterText: '',
      filled: true,
      fillColor: colors.surface,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 14,
      ),
      enabledBorder: border(colors.border),
      focusedBorder: border(AppColors.primary, 2),
      border: border(colors.border),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    final options = _isIncome
        ? Category.incomeOptions
        : Category.expenseOptions;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Add transaction',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: colors.textDark,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  tooltip: 'Close',
                  icon: Icon(
                    Icons.close_rounded,
                    color: colors.textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            _TypeToggle(
              isIncome: _isIncome,
              onChanged: _setType,
            ),

            const SizedBox(height: 16),

            TextField(
              controller: _amountCtrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(
                  RegExp(r'^\d*\.?\d{0,2}'),
                ),
              ],
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: colors.textDark,
              ),
              decoration: _decoration(
                '0.00',
                prefix: '₱ ',
                colors: colors,
              ),
              onChanged: (_) {
                if (_error != null) {
                  setState(() => _error = null);
                }
              },
            ),

            const SizedBox(height: 12),

            TextField(
              controller: _titleCtrl,
              maxLength: 30,
              textCapitalization: TextCapitalization.sentences,
              style: TextStyle(color: colors.textDark),
              decoration: _decoration(
                'What was it for?',
                colors: colors,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              'Transaction period',
              style: TextStyle(
                fontSize: 12,
                color: colors.textMuted,
              ),
            ),
            const SizedBox(height: 8),

            Row(
              children: ['Today', 'This Week', 'This Month'].map((period) {
                final selected = _selectedPeriod == period;

                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _setPeriod(period),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 4,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? colors.primarySoft
                              : colors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected
                                ? AppColors.primary
                                : colors.border,
                            width: selected ? 2 : 1,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            period,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: selected
                                  ? AppColors.primary
                                  : colors.textMuted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),

            const SizedBox(height: 12),

            if (_selectedPeriod == 'Today')
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.background,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colors.border),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_rounded,
                      color: AppColors.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Today · ${_formatDate(DateTime.now())}',
                      style: TextStyle(
                        color: colors.textDark,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              )
            else
              InkWell(
                onTap: _selectDate,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 15,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: colors.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.calendar_today_rounded,
                        color: AppColors.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _formatDate(_transactionDate),
                          style: TextStyle(
                            color: colors.textDark,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.arrow_drop_down_rounded,
                        color: colors.textMuted,
                      ),
                    ],
                  ),
                ),
              ),

            const SizedBox(height: 14),

            Text(
              'Category',
              style: TextStyle(
                fontSize: 12,
                color: colors.textMuted,
              ),
            ),

            const SizedBox(height: 8),

            GridView.count(
              crossAxisCount: 4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1,
              children: options.map((c) {
                final selected = c == _category;

                return InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => setState(() => _category = c),
                  child: Container(
                    decoration: BoxDecoration(
                      color: selected
                          ? colors.primarySoft
                          : colors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selected
                            ? AppColors.primary
                            : colors.border,
                        width: selected ? 2 : 1,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(c.icon, color: c.color),
                        const SizedBox(height: 4),
                        Text(
                          c.label,
                          style: TextStyle(
                            fontSize: 11,
                            color: colors.textDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),

            SizedBox(
              height: 28,
              child: _error == null
                  ? null
                  : Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          color: AppColors.expense,
                          fontSize: 12,
                        ),
                      ),
                    ),
            ),

            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _save,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Save',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypeToggle extends StatelessWidget {
  const _TypeToggle({
    required this.isIncome,
    required this.onChanged,
  });

  final bool isIncome;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    Widget tab(String label, bool income, Color activeColor) {
      final selected = isIncome == income;

      return Expanded(
        child: GestureDetector(
          onTap: () => onChanged(income),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: selected ? activeColor : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : colors.textMuted,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          tab('Expense', false, AppColors.expense),
          tab('Income', true, AppColors.income),
        ],
      ),
    );
  }
}
