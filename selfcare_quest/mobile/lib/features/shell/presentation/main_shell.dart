import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';
import '../../dashboard/presentation/dashboard_page.dart';
import '../../profile/presentation/profile_page.dart';
import '../../progress/presentation/progress_page.dart';
import '../../reminders/presentation/reminders_page.dart';

class MainShell extends StatefulWidget {
  const MainShell({this.onSignOut, super.key});

  final Future<void> Function()? onSignOut;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;

  static const _destinations = [
    _Destination('Today', Icons.space_dashboard_rounded),
    _Destination('Activities', Icons.checklist_rounded),
    _Destination('Progress', Icons.insights_rounded),
    _Destination('Profile', Icons.person_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardPage(onSelectTab: _selectTab),
      const RemindersPage(),
      const ProgressPage(),
      ProfilePage(onSignOut: widget.onSignOut),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 760;
        return Scaffold(
          body: Row(
            children: [
              if (isWide)
                SafeArea(
                  right: false,
                  child: NavigationRail(
                    selectedIndex: _selectedIndex,
                    onDestinationSelected: _selectTab,
                    labelType: NavigationRailLabelType.all,
                    backgroundColor: AppTheme.cardColor(context),
                    leading: Padding(
                      padding: const EdgeInsets.only(top: 18, bottom: 26),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppTheme.lavenderSoft,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          Icons.spa_rounded,
                          color: AppTheme.lavender,
                        ),
                      ),
                    ),
                    destinations: _destinations
                        .map(
                          (destination) => NavigationRailDestination(
                            icon: Icon(destination.icon),
                            selectedIcon: Icon(destination.icon),
                            label: Text(destination.label),
                          ),
                        )
                        .toList(),
                  ),
                ),
              Expanded(
                child: IndexedStack(
                  index: _selectedIndex,
                  children: pages,
                ),
              ),
            ],
          ),
          bottomNavigationBar: isWide
              ? null
              : NavigationBar(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: _selectTab,
                  destinations: _destinations
                      .map(
                        (destination) => NavigationDestination(
                          icon: Icon(destination.icon),
                          selectedIcon: Icon(destination.icon),
                          label: destination.label,
                        ),
                      )
                      .toList(),
                ),
        );
      },
    );
  }

  void _selectTab(int index) => setState(() => _selectedIndex = index);
}

class _Destination {
  const _Destination(this.label, this.icon);

  final String label;
  final IconData icon;
}
