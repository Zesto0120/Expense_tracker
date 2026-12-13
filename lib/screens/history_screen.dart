import 'package:flutter/material.dart';

import '../state/expense_store.dart';
import '../theme/app_colors.dart';
import '../widgets/empty_state.dart';
import '../widgets/txn_tile.dart';

/// History tab: every transaction, newest first.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final txns = store.allTxns;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
          children: [
            const Text(
              'History',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${txns.length} transactions',
              style: const TextStyle(color: AppColors.textMuted),
            ),
            if (txns.isEmpty)
              const EmptyState(
                title: 'Nothing recorded yet',
                subtitle: 'Tap the + button to add your first one',
              )
            else
              ...txns.map((t) => TxnTile(txn: t)),
          ],
        );
      },
    );
  }
}
