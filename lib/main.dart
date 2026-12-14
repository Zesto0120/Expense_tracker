
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_options.dart';
import 'state/expense_store.dart';
import 'screens/login_screen.dart';
import 'screens/home_shell.dart';
import 'theme/app_colors.dart';

final ValueNotifier<ThemeMode> appThemeMode =
    ValueNotifier(ThemeMode.system);

Future<void> changeAppTheme(ThemeMode mode) async {
  appThemeMode.value = mode;

  final prefs = await SharedPreferences.getInstance();

  final value = switch (mode) {
    ThemeMode.light => 'light',
    ThemeMode.dark => 'dark',
    ThemeMode.system => 'system',
  };

  await prefs.setString('themeMode', value);
}

Future<void> loadAppTheme() async {
  final prefs = await SharedPreferences.getInstance();
  final savedTheme = prefs.getString('themeMode');

  appThemeMode.value = switch (savedTheme) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  await loadAppTheme();

  runApp(const ExpenseApp());
}

class ExpenseApp extends StatelessWidget {
  const ExpenseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: appThemeMode,
      builder: (context, selectedTheme, _) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Expense Tracker',
          themeMode: selectedTheme,

          theme: ThemeData(
            brightness: Brightness.light,
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(
              seedColor: AppColors.primary,
              brightness: Brightness.light,
            ),
            scaffoldBackgroundColor: AppPalette.light.background,
            extensions: const <ThemeExtension<dynamic>>[
              AppPalette.light,
            ],
          ),

          darkTheme: ThemeData(
            brightness: Brightness.dark,
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(
              seedColor: AppColors.primary,
              brightness: Brightness.dark,
            ),
            scaffoldBackgroundColor: AppPalette.dark.background,
            cardColor: AppPalette.dark.surface,
            extensions: const <ThemeExtension<dynamic>>[
              AppPalette.dark,
            ],
          ),

          home: const AuthGate(),
        );
      },
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        final user = snapshot.data;

        if (user == null || user.isAnonymous) {
          return const LoginScreen();
        }

        return TransactionLoader(
          key: ValueKey(user.uid),
        );
      },
    );
  }
}

class TransactionLoader extends StatefulWidget {
  const TransactionLoader({super.key});

  @override
  State<TransactionLoader> createState() => _TransactionLoaderState();
}

class _TransactionLoaderState extends State<TransactionLoader> {
  late Future<void> _loadFuture;

  @override
  void initState() {
    super.initState();
    _loadFuture = store.loadTransactions();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _loadFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (snapshot.hasError) {
          return const Scaffold(
            body: Center(
              child: Text('Could not load your transactions.'),
            ),
          );
        }

        return const HomeShell();
      },
    );
  }
}
