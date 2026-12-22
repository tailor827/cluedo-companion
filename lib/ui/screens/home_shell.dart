import 'package:flutter/material.dart';

import '../../state/game_controller.dart';
import '../widgets/log_clue_sheet.dart';
import 'clue_log_screen.dart';
import 'dashboard_screen.dart';
import 'detective_sheet_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.controller});

  final GameController controller;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedTab = 0;
  int _lastHandledBannerVersion = 0;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    _checkPendingBanner();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    _checkPendingBanner();
  }

  void _checkPendingBanner() {
    final banner = widget.controller.lastDeductionBanner;
    final version = widget.controller.bannerVersion;
    if (banner != null && version != _lastHandledBannerVersion && mounted) {
      _lastHandledBannerVersion = version;
      widget.controller.clearBanner();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(banner),
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 3),
            ),
          );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final state = controller.state;
    final totalEvidence =
        state.clues.length +
        state.clueCardEvents.length +
        state.failedAccusations.length;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Cluedo Tracker',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
            ),
            Text(
              '${state.edition.label} · ${state.players.length} Players · '
              '$totalEvidence Evidence',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 11,
              ),
            ),
          ],
        ),
        actions: [
          if (controller.canUndo)
            IconButton(
              tooltip: 'Undo',
              onPressed: controller.undo,
              icon: const Icon(Icons.undo),
            ),
          IconButton(
            tooltip: controller.isDarkMode
                ? 'Switch to light mode'
                : 'Switch to dark mode',
            onPressed: controller.toggleTheme,
            icon: Icon(
              controller.isDarkMode
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'More options',
            onSelected: (value) {
              if (value == 'new') {
                controller.openSetup();
              } else if (value == 'demo') {
                controller.loadDemoGame();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'new',
                child: Row(
                  children: [
                    Icon(Icons.add_circle_outline, size: 18),
                    SizedBox(width: 10),
                    Text('New Game Setup'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'demo',
                child: Row(
                  children: [
                    Icon(Icons.auto_awesome, size: 18),
                    SizedBox(width: 10),
                    Text('Load Demo Case'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: IndexedStack(
          index: _selectedTab,
          children: [
            DashboardScreen(
              controller: controller,
              onJumpToClueLog: () => setState(() => _selectedTab = 2),
            ),
            DetectiveSheetScreen(
              controller: controller,
              onJumpToClueLog: () => setState(() => _selectedTab = 2),
            ),
            ClueLogScreen(controller: controller),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () =>
            showLogClueSheet(context: context, controller: controller),
        icon: const Icon(Icons.add),
        label: const Text(
          'Log Clue',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedTab,
        onDestinationSelected: (idx) => setState(() => _selectedTab = idx),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.analytics_outlined),
            selectedIcon: Icon(Icons.analytics),
            label: 'Case File',
          ),
          const NavigationDestination(
            icon: Icon(Icons.grid_on_outlined),
            selectedIcon: Icon(Icons.grid_on),
            label: 'Sheet',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: totalEvidence > 0,
              label: Text('$totalEvidence'),
              child: const Icon(Icons.receipt_long_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: totalEvidence > 0,
              label: Text('$totalEvidence'),
              child: const Icon(Icons.receipt_long),
            ),
            label: 'Clue Log',
          ),
        ],
      ),
    );
  }
}
