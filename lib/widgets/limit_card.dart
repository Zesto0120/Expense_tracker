
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../state/expense_store.dart';
import '../theme/app_colors.dart';
import '../utils/format.dart';

/// Shows the spending limit for a day, week or month. Tap to set it.
class LimitCard extends StatelessWidget {
  const LimitCard({super.key, required this.period});

  final Period period;

  Future<void> _edit(BuildContext context) async {
    final result = await showDialog<double>(
      context: context,
      builder: (_) => _LimitDialog(
        period: period,
        current: store.limitFor(period),
      ),
    );

    if (result == null) return;

    store.setLimit(period, result == 0 ? null : result);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    final limit = store.limitFor(period);
    final spent = store.spentIn(period);
    final ratio = limit == null
        ? 0.0
        : (spent / limit).clamp(0.0, 1.0);
    final over = limit != null && spent > limit;

    final color = over
        ? AppColors.expense
        : ratio >= 0.8
            ? AppColors.accent
            : AppColors.primary;

    String status;

    if (limit == null) {
      status = 'Spent ${peso(spent)} - no limit set';
    } else if (over) {
      status = 'Over by ${peso(spent - limit)} (limit ${peso(limit)})';
    } else {
      status = '${peso(limit - spent)} left of ${peso(limit)}';
    }

    return Container(
      margin: const EdgeInsets.only(top: 10),
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _edit(context),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: colors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        period.label,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: colors.textDark,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.edit_rounded,
                      size: 18,
                      color: colors.textMuted,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  status,
                  style: TextStyle(
                    fontSize: 12,
                    color: over
                        ? AppColors.expense
                        : colors.textMuted,
                  ),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 8,
                    backgroundColor: colors.border,
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LimitDialog extends StatefulWidget {
  const _LimitDialog({
    required this.period,
    required this.current,
  });

  final Period period;
  final double? current;

  @override
  State<_LimitDialog> createState() => _LimitDialogState();
}

class _LimitDialogState extends State<_LimitDialog> {
  late final _ctrl = TextEditingController(
    text: widget.current?.toStringAsFixed(2) ?? '',
  );

  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _save() {
    final amount = double.tryParse(_ctrl.text.trim());

    if (amount == null || !amount.isFinite || amount <= 0) {
      setState(() {
        _error = 'Enter an amount greater than zero';
      });
      return;
    }

    Navigator.pop(context, amount);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return AlertDialog(
      backgroundColor: colors.surface,
      title: Text(
        'Limit for ${widget.period.label.toLowerCase()}',
        style: TextStyle(color: colors.textDark),
      ),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(
          decimal: true,
        ),
        inputFormatters: [
          FilteringTextInputFormatter.allow(
            RegExp(r'^\d*\.?\d{0,2}'),
          ),
        ],
        style: TextStyle(color: colors.textDark),
        decoration: InputDecoration(
          prefixText: '₱ ',
          prefixStyle: TextStyle(color: colors.textDark),
          errorText: _error,
          labelStyle: TextStyle(color: colors.textMuted),
          enabledBorder: OutlineInputBorder(
            borderSide: BorderSide(color: colors.border),
          ),
        ),
        onSubmitted: (_) => _save(),
      ),
      actions: [
        if (widget.current != null)
          TextButton(
            onPressed: () => Navigator.pop(context, 0.0),
            child: const Text('Remove'),
          ),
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
