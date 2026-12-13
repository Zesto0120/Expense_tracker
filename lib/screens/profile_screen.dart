import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Profile tab: simple placeholder. Each row is ready for you to build out.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  static const _items = [
    (Icons.notifications_rounded, 'Reminders'),
    (Icons.currency_exchange_rounded, 'Currency'),
    (Icons.download_rounded, 'Export data'),
    (Icons.lock_rounded, 'Privacy'),
  ];

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 100),
      children: [
        const Center(
          child: CircleAvatar(
            radius: 38,
            backgroundColor: AppColors.primary,
            child: Icon(Icons.person_rounded, size: 40, color: Colors.white),
          ),
        ),
        const SizedBox(height: 12),
        const Center(
          child: Text(
            'Your Wallet',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
        ),
        const Center(
          child: Text(
            'Daily expense tracker',
            style: TextStyle(color: AppColors.textMuted),
          ),
        ),
        const SizedBox(height: 18),
        ..._items.map((item) {
          final (icon, label) = item;
          return Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Material(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: AppColors.primary),
                ),
                title: Text(
                  label,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textMuted,
                ),
                onTap: () {
                  ScaffoldMessenger.of(context)
                    ..clearSnackBars()
                    ..showSnackBar(
                      SnackBar(content: Text('$label: coming soon')),
                    );
                },
              ),
            ),
          );
        }),
      ],
    );
  }
}
