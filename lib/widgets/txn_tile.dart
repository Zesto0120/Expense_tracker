
import 'package:flutter/material.dart';

import '../models/txn.dart';
import '../state/expense_store.dart';
import '../theme/app_colors.dart';
import '../utils/format.dart';

/// Deletes a transaction and shows an "Undo" bar at the bottom.
Future<void> deleteWithUndo(BuildContext context, Txn txn) async {
  final messenger = ScaffoldMessenger.of(context);

  try {
    final removed = await store.remove(txn.id);
    if (removed == null) return;

    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text('Deleted "${removed.title}"'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () async {
              try {
                await store.restore(removed);
              } catch (e) {
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text('Could not restore transaction.'),
                  ),
                );
              }
            },
          ),
        ),
      );
  } catch (e) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Could not delete transaction.'),
      ),
    );
  }
}

/// One row in a transaction list.
class TxnTile extends StatelessWidget {
  const TxnTile({super.key, required this.txn});

  final Txn txn;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final amountColor =
        txn.isIncome ? AppColors.income : AppColors.expense;

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: txn.category.color.withAlpha(34),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              txn.category.icon,
              color: txn.category.color,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  txn.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: colors.textDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${txn.category.label} • ${dateLabel(txn.date)}',
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '${txn.isIncome ? '+' : '-'}${peso(txn.amount)}',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 15,
              color: amountColor,
            ),
          ),
          IconButton(
            onPressed: () => deleteWithUndo(context, txn),
            tooltip: 'Delete',
            visualDensity: VisualDensity.compact,
            icon: Icon(
              Icons.delete_outline_rounded,
              size: 20,
              color: colors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
