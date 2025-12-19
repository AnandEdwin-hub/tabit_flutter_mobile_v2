// lib/features/root/tabit_root_screen.dart

import 'package:flutter/material.dart';

import '../home/recent_expenses_home_screen.dart';
import '../groups/groups_screen.dart';
import '../account/account_screen.dart'; // 👈 add this import

class TabitRootScreen extends StatefulWidget {
  const TabitRootScreen({super.key});

  @override
  State<TabitRootScreen> createState() => _TabitRootScreenState();
}

class _TabitRootScreenState extends State<TabitRootScreen> {
  int _currentIndex = 0;

  final List<Widget> _screens = const [
    GroupsScreen(),
    RecentExpensesHomeScreen(),
    AccountScreen(), // 👈 new tab
  ];

  void _onTabSelected(int index) {
    if (index == _currentIndex) return;
    setState(() {
      _currentIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: _screens[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: _onTabSelected,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: theme.colorScheme.primary,
        unselectedItemColor:
            theme.colorScheme.onSurface.withOpacity(0.6),
        showUnselectedLabels: true,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.group),
            label: 'Groups',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.list),
            label: 'Recent',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person),
            label: 'Account', // 👈 new tab
          ),
        ],
      ),
    );
  }
}
