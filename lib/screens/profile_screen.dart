
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:share_plus/share_plus.dart';

import '../state/expense_store.dart';
import '../theme/app_colors.dart';
import '../main.dart' show appThemeMode, changeAppTheme;

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _showAppearance(BuildContext context) async {
    await showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (context) {
        return ValueListenableBuilder<ThemeMode>(
          valueListenable: appThemeMode,
          builder: (context, selectedTheme, _) {
            final colors = AppColors.of(context);

            return Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Appearance',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: colors.textDark,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _themeTile(
                    context,
                    'Light',
                    Icons.light_mode_rounded,
                    ThemeMode.light,
                    selectedTheme,
                  ),
                  _themeTile(
                    context,
                    'Dark',
                    Icons.dark_mode_rounded,
                    ThemeMode.dark,
                    selectedTheme,
                  ),
                  _themeTile(
                    context,
                    'System Default',
                    Icons.settings_brightness_rounded,
                    ThemeMode.system,
                    selectedTheme,
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _themeTile(
    BuildContext context,
    String label,
    IconData icon,
    ThemeMode mode,
    ThemeMode selectedTheme,
  ) {
    final colors = AppColors.of(context);

    return ListTile(
      leading: Icon(icon, color: colors.textMuted),
      title: Text(
        label,
        style: TextStyle(color: colors.textDark),
      ),
      trailing: selectedTheme == mode
          ? const Icon(
              Icons.check_circle_rounded,
              color: AppColors.primary,
            )
          : null,
      onTap: () async {
        await changeAppTheme(mode);
        if (context.mounted) {
          Navigator.pop(context);
        }
      },
    );
  }

  // ---------------------------------------------------------------
  // EXPORT DATA

  Future<void> _exportData(BuildContext context) async {
    try {
      final transactions = store.allTxns;

      if (transactions.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('There are no transactions to export yet.'),
          ),
        );
        return;
      }

      final rows = <List<dynamic>>[
        [
          'Date',
          'Title',
          'Category',
          'Type',
          'Amount',
        ],
      ];

      for (final transaction in transactions) {
        rows.add([
          transaction.date.toIso8601String(),
          transaction.title,
          transaction.category.label,
          transaction.isIncome ? 'Income' : 'Expense',
          transaction.amount.toStringAsFixed(2),
        ]);
      }

      // Convert transaction rows into CSV format.
      final csvData = rows.map((row) {
        return row.map((value) {
          final text = value.toString();

          if (text.contains(',') ||
              text.contains('"') ||
              text.contains('\n')) {
            return '"${text.replaceAll('"', '""')}"';
          }

          return text;
        }).join(',');
      }).join('\r\n');

      final now = DateTime.now();

      final fileName =
          'daily_expense_tracker_${now.year}'
          '${now.month.toString().padLeft(2, '0')}'
          '${now.day.toString().padLeft(2, '0')}_'
          '${now.hour.toString().padLeft(2, '0')}'
          '${now.minute.toString().padLeft(2, '0')}.csv';

      final file = File(
        '${Directory.systemTemp.path}/$fileName',
      );

      await file.writeAsString(
        '\uFEFF$csvData',
        encoding: utf8,
        flush: true,
      );

      await SharePlus.instance.share(
        ShareParams(
          title: 'Export Daily Expense Tracker Data',
          subject: 'My Expense Tracker Transactions',
          files: [
            XFile(file.path),
          ],
        ),
      );
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not export your transactions.'),
        ),
      );

      debugPrint('EXPORT ERROR: $e');
    }
  }

  // ---------------------------------------------------------------
  // LOG OUT

  Future<void> _logout(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text(
          'Are you sure you want to log out of your account?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await FirebaseAuth.instance.signOut();
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not log out.')),
      );
    }
  }

  // ---------------------------------------------------------------
  // ABOUT APP

  void _showAbout(BuildContext context) {
    showAboutDialog(
      context: context,
      applicationName: 'Daily Expense Tracker',
      applicationVersion: '1.0.0',
      applicationLegalese: 'A student project.',
    );
  }

  // ---------------------------------------------------------------
  // PROFILE SCREEN

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final colors = AppColors.of(context);

    final displayName = user?.displayName ?? 'Your Wallet';
    final email = user?.email ?? 'No email available';
    final photoUrl = user?.photoURL;

    return Container(
      color: colors.background,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 100),
        children: [
          Center(
            child: CircleAvatar(
              radius: 38,
              backgroundColor: AppColors.primary,
              backgroundImage:
                  photoUrl != null ? NetworkImage(photoUrl) : null,
              child: photoUrl == null
                  ? const Icon(
                      Icons.person_rounded,
                      size: 40,
                      color: Colors.white,
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              displayName,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: colors.textDark,
              ),
            ),
          ),
          Center(
            child: Text(
              email,
              style: TextStyle(color: colors.textMuted),
            ),
          ),
          const SizedBox(height: 18),

          _profileTile(
            context: context,
            icon: Icons.palette_rounded,
            label: 'Appearance',
            onTap: () => _showAppearance(context),
          ),
          _profileTile(
            context: context,
            icon: Icons.download_rounded,
            label: 'Export Data',
            onTap: () => _exportData(context),
          ),
          _profileTile(
            context: context,
            icon: Icons.info_outline_rounded,
            label: 'About App',
            onTap: () => _showAbout(context),
          ),

          const SizedBox(height: 24),

          SizedBox(
            width: double.infinity,
            height: 52,
            child: OutlinedButton.icon(
              onPressed: () => _logout(context),
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Log out'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.expense,
                side: const BorderSide(color: AppColors.expense),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _profileTile({
    required BuildContext context,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final colors = AppColors.of(context);

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        color: colors.surface,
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
              color: colors.primarySoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              color: AppColors.primary,
            ),
          ),
          title: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: colors.textDark,
            ),
          ),
          trailing: Icon(
            Icons.chevron_right_rounded,
            color: colors.textMuted,
          ),
          onTap: onTap,
        ),
      ),
    );
  }
}
