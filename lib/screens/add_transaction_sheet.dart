
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/category.dart';
import '../state/expense_store.dart';
import '../theme/app_colors.dart';

/// Opens the "Add transaction" bottom sheet.
/// Returns true for income, false for expense, or null if cancelled.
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

  Future<void> _save() async {
    final amount = double.tryParse(_amountCtrl.text.trim());

    if (amount == null || !amount.isFinite || amount <= 0) {
      setState(() {
        _error = 'Enter an amount greater than zero';
      });
      return;
    }

    final title = _titleCtrl.text.trim();

    try {
      await store.add(
        title: title.isEmpty ? _category.label : title,
        category: _category,
        amount: amount,
        isIncome: _isIncome,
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

/// Expense | Income switch.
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
