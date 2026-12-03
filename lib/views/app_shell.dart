import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design/components.dart';
import '../services/app_update_service.dart';
import '../services/language_service.dart';
import '../services/monitor_service.dart';
import '../utils/app_theme.dart';
import '../widgets/app_update_dialog.dart';
import '../widgets/train_navigation_bar.dart';
import 'monitor_dashboard_screen.dart';
import 'profile_screen.dart';
import 'search_screen.dart';
import 'trips_screen.dart';

export 'profile_screen.dart' show ProfileTab;

/// Root of the signed-in app: four tabs (Plan · Live · Trips · Profile) held
/// in an [IndexedStack] above a floating frosted dock.
class AppShell extends StatefulWidget {
  final int initialTab;
  const AppShell({super.key, this.initialTab = 0});

  static const tabSearch = 0,
      tabMonitor = 1,
      tabAlerts = 2,
      tabTrips = 2,
      tabMore = 3;
  static final ValueNotifier<int> tab = ValueNotifier<int>(0);
  static bool _alive = false;

  /// Switch the root shell to [index] using [navigator].
  static void openTab(NavigatorState navigator, int index) {
    tab.value = index;
    if (_alive) {
      navigator.popUntil((r) => r.isFirst);
    } else {
      navigator.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => AppShell(initialTab: index)),
        (_) => false,
      );
    }
  }

  /// Close any pushed pages and switch to [index].
  static void goTo(BuildContext context, int index) {
    openTab(Navigator.of(context), index);
  }

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  @override
  void initState() {
    super.initState();
    AppShell._alive = true;
    AppShell.tab.value = widget.initialTab;
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkForUpdates());
  }

  Future<void> _checkForUpdates() async {
    final updates = AppUpdateService.instance;
    await updates.initialize();
    if (!mounted) return;
    if (updates.required) {
      AppUpdateDialog.show(context, force: true);
    } else if (updates.hasUpdate) {
      final prefs = await SharedPreferences.getInstance();
      final dismissed = prefs.getString('dismissed_update_version');
      final currentTarget = updates.policy?.version;
      if (dismissed != currentTarget && mounted) {
        AppUpdateDialog.show(context, force: false);
      }
    }
  }

  @override
  void dispose() {
    AppShell._alive = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final monitor = context.watch<MonitorService>();
    final lang = context.watch<LanguageService>();
    return ValueListenableBuilder<int>(
      valueListenable: AppShell.tab,
      builder: (context, index, _) => Scaffold(
        extendBody: true,
        body: Column(
          children: [
            if (monitor.needsTurnstile)
              _SecurityCheckBanner(
                label: lang.tr(
                  'Security check · Continue',
                  'নিরাপত্তা যাচাই · চালিয়ে যান',
                ),
                onTap: () => context.read<MonitorService>().resolveTurnstile(),
              ),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: monitor.needsTurnstile,
                child: IndexedStack(
                  index: index,
                  children: const [
                    SearchScreen(),
                    MonitorDashboardScreen(),
                    TripsScreen(),
                    ProfileTab(),
                  ],
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: TrainNavigationBar(
          selectedIndex: index,
          onDestinationSelected: (i) => AppShell.tab.value = i,
          destinations: [
            TrainDestination(
              icon: const Icon(Icons.explore_outlined),
              selectedIcon: const Icon(Icons.explore_rounded),
              label: lang.tr('Search', 'অনুসন্ধান'),
            ),
            TrainDestination(
              icon: const Icon(Icons.radar_rounded),
              selectedIcon: const Icon(Icons.radar_rounded),
              label: lang.tr('Tickets', 'টিকেট'),
              showBadge: monitor.isMonitoring,
              badgeColor: AppColors.primary,
            ),
            TrainDestination(
              icon: const Icon(Icons.confirmation_number_outlined),
              selectedIcon: const Icon(Icons.confirmation_number_rounded),
              label: lang.tr('Trips', 'ট্রিপস'),
              showBadge: monitor.needsTurnstile,
              badgeColor: AppColors.error,
            ),
            TrainDestination(
              icon: const Icon(Icons.person_outline_rounded),
              selectedIcon: const Icon(Icons.person_rounded),
              label: lang.tr('Profile', 'প্রোফাইল'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Urgent, tappable strip shown when Railway needs a human verification.
class _SecurityCheckBanner extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _SecurityCheckBanner({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      child: Ink(
        decoration: const BoxDecoration(gradient: RailGradients.danger),
        child: InkWell(
          onTap: onTap,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              child: Row(
                children: [
                  const LiveDot(color: Colors.white, size: 7),
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.shield_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
