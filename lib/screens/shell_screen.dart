import 'package:flutter/material.dart';

import 'finance/finance_screen.dart';
import 'home/home_screen.dart';
import 'more/more_screen.dart';
import 'tasks/tasks_screen.dart';

class ShellScreen extends StatefulWidget {
  const ShellScreen({super.key});

  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen> {
  int _selectedIndex = 0;
  late final PageController _pageController;
  late final List<Widget?> _screenCache =
      List<Widget?>.filled(_destinations.length, null);

  static const _destinations = <NavigationDestination>[
    NavigationDestination(
      icon: Icon(Icons.home_outlined),
      selectedIcon: Icon(Icons.home),
      label: 'Inicio',
    ),
    NavigationDestination(
      icon: Icon(Icons.task_alt_outlined),
      selectedIcon: Icon(Icons.task_alt),
      label: 'Tarefas',
    ),
    NavigationDestination(
      icon: Icon(Icons.account_balance_wallet_outlined),
      selectedIcon: Icon(Icons.account_balance_wallet),
      label: 'Financas',
    ),
    NavigationDestination(
      icon: Icon(Icons.tune_outlined),
      selectedIcon: Icon(Icons.tune),
      label: 'Mais',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _selectedIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final useSidebar = width >= 900;
    final railExtended = width >= 1280;

    if (useSidebar) {
      return Scaffold(
        body: SafeArea(
          child: Row(
            children: [
              NavigationRail(
                selectedIndex: _selectedIndex,
                extended: railExtended,
                labelType: railExtended
                    ? NavigationRailLabelType.none
                    : NavigationRailLabelType.selected,
                useIndicator: true,
                onDestinationSelected: _onDestinationSelected,
                destinations: _destinations
                    .map(
                      (destination) => NavigationRailDestination(
                        icon: destination.icon,
                        selectedIcon: destination.selectedIcon,
                        label: Text(destination.label),
                      ),
                    )
                    .toList(growable: false),
              ),
              const VerticalDivider(width: 1),
              Expanded(
                child: _buildPageView(),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: _buildPageView(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _onDestinationSelected,
        destinations: _destinations,
      ),
    );
  }

  Widget _buildPageView() {
    return PageView.builder(
      controller: _pageController,
      itemCount: _destinations.length,
      physics: const NeverScrollableScrollPhysics(),
      onPageChanged: (index) {
        if (_selectedIndex != index) {
          setState(() => _selectedIndex = index);
        }
      },
      itemBuilder: (context, index) {
        return TickerMode(
          enabled: _selectedIndex == index,
          child: _screenForIndex(index),
        );
      },
    );
  }

  Widget _screenForIndex(int index) {
    return _screenCache[index] ??= switch (index) {
      0 => const HomeScreen(),
      1 => const TasksScreen(),
      2 => const FinanceScreen(),
      3 => const MoreScreen(),
      _ => const SizedBox.shrink(),
    };
  }

  Future<void> _onDestinationSelected(int index) async {
    if (_selectedIndex == index) {
      return;
    }

    setState(() => _selectedIndex = index);
    await _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 360),
      curve: Curves.easeInOutCubic,
    );
  }
}
