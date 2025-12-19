import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'firebase_options.dart';
import 'models/group.dart';
import 'models/member.dart';
import 'models/expense.dart';
import 'theme/tabit_theme.dart';
import 'features/root/tabit_root_screen.dart';
import 'features/onboarding/onboarding_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1) Firebase core
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // 2) Hive local storage
  await Hive.initFlutter();
  Hive.registerAdapter(GroupAdapter());
  Hive.registerAdapter(MemberAdapter());
  Hive.registerAdapter(ExpenseAdapter());

  await Hive.openBox<Group>('groups_box');
  await Hive.openBox<Member>('members_box');
  await Hive.openBox<Expense>('expenses_box');
  await Hive.openBox('settings_box'); // simple key/value

  // 3) Run app
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final settingsBox = Hive.box('settings_box');
    final hasSeenOnboarding =
        settingsBox.get('hasSeenOnboarding', defaultValue: false) as bool;

    return MaterialApp(
      title: 'Tabit',
      debugShowCheckedModeBanner: false,
      theme: TabitTheme.light,
      // Use AuthGate as the real entry point
      home: hasSeenOnboarding ? const AuthGate() : const AuthGate(),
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
        // While waiting for auth
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        // If signed out: show onboarding and let it create anon/real user
        if (!snapshot.hasData) {
          return OnboardingScreen(
            onGetStarted: () async {
              Hive.box('settings_box').put('hasSeenOnboarding', true);
              await FirebaseAuth.instance.signInAnonymously();
            },
          );
        }

        // Signed-in user (anonymous or real): show main app
        return const TabitRootScreen();
      },
    );
  }
}
