import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rail_automation/models/auth_session.dart';
import 'package:rail_automation/services/credit_service.dart';
import 'package:rail_automation/services/firebase_user_service.dart';
import 'package:rail_automation/services/language_service.dart';
import 'package:rail_automation/services/monitor_service.dart';
import 'package:rail_automation/services/pro_service.dart';
import 'package:rail_automation/services/route_memory.dart';
import 'package:rail_automation/services/theme_service.dart';
import 'package:rail_automation/services/trip_history_service.dart';
import 'package:rail_automation/utils/app_theme.dart';
import 'package:rail_automation/views/app_shell.dart';
import 'package:rail_automation/views/home_screen.dart';
import 'package:rail_automation/views/search_screen.dart';

/// Renders every main section of the redesigned app (light and dark) to
/// build/design-preview so the layout can be reviewed without a device.
void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'app_language_code': 'en',
      'rps_last_from_station': 'Dhaka',
      'rps_last_to_station': 'Chattogram',
      RouteMemory.recentKey: ['Dhaka|Sylhet', 'Chattogram|Dhaka'],
      RouteMemory.favouriteKey: ['Dhaka|Chattogram'],
    });
    FlutterSecureStorage.setMockInitialValues({});
    RouteMemory.instance.resetForTesting();
    await LanguageService.instance.setLanguage(AppLanguage.en);
    await AuthSession.save(
      AuthSession(token: 'demo', deviceId: 'demo', deviceKey: 'demo'),
    );
    CreditService().setCreditsForTesting(12);
  });

  testWidgets('capture redesigned sections', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(() async {
      for (final family in ['Roboto']) {
        final font = FontLoader(family);
        for (final path in [
          '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
          '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',
        ]) {
          final f = File(path);
          if (await f.exists()) {
            font.addFont(f.readAsBytes().then(ByteData.sublistView));
          }
        }
        try {
          await font.load();
        } catch (_) {}
      }
      try {
        await (FontLoader(
          'MaterialIcons',
        )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
      } catch (_) {}
    });

    final monitor = MonitorService(proService: ProService());
    final themes = ThemeService();
    final key = GlobalKey();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: monitor),
          ChangeNotifierProvider.value(value: LanguageService()),
          ChangeNotifierProvider.value(value: themes),
          ChangeNotifierProvider.value(value: CreditService()),
          ChangeNotifierProvider.value(value: TripHistoryService()),
          ChangeNotifierProvider.value(value: FirebaseUserService()),
        ],
        child: Consumer<ThemeService>(
          builder: (context, t, _) => MaterialApp(
            debugShowCheckedModeBanner: false,
            themeMode: t.themeMode,
            theme: AppThemes.lightTheme,
            darkTheme: AppThemes.darkTheme,
            builder: (context, child) =>
                RepaintBoundary(key: key, child: child!),
            home: const AppShell(initialTab: AppShell.tabHome),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => precacheImage(
        const AssetImage('assets/icons/app_icon.jpg'),
        key.currentContext!,
      ),
    );
    await tester.pumpAndSettle();

    Future<void> capture(String name) => tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final file = File('build/design-preview/redesign-$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes!.buffer.asUint8List());
    });

    expect(find.byType(HomeScreen), findsOneWidget);
    await capture('home-light');
    final homeScroll = find.descendant(
      of: find.byType(HomeScreen),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('Favourite routes'),
      300,
      scrollable: homeScroll.first,
    );
    await tester.drag(homeScroll.first, const Offset(0, -200));
    await tester.pumpAndSettle();
    await capture('home-routes-light');

    // Picking a favourite on Home loads it into the planner.
    await tester.tap(find.text('Chattogram').first);
    await tester.pumpAndSettle();
    expect(AppShell.tab.value, AppShell.tabSearch);
    final planner = tester.state(find.byType(SearchScreen));
    expect(planner, isNotNull);
    await capture('plan-light');

    for (final tab in [AppShell.tabMonitor, AppShell.tabTrips]) {
      AppShell.tab.value = tab;
      await tester.pumpAndSettle();
      await capture(tab == AppShell.tabMonitor ? 'live-light' : 'trips-light');
    }

    await themes.toggleTheme();
    await tester.pumpAndSettle();
    for (final (tab, name) in [
      (AppShell.tabHome, 'home-dark'),
      (AppShell.tabSearch, 'plan-dark'),
      (AppShell.tabMore, 'profile-dark'),
    ]) {
      AppShell.tab.value = tab;
      await tester.pumpAndSettle();
      await capture(name);
    }

    // A live watch shows on the departure board.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      MonitorService.preferenceKey,
      jsonEncode({
        'id': 'demo-watch',
        'from': 'Dhaka',
        'to': 'Chattogram',
        'date': '27-Oct-2026',
        'train': 'SONAR BANGLA EXPRESS (788)',
        'trains': ['SONAR BANGLA EXPRESS (788)'],
        'seat': 'SNIGDHA',
        'active': true,
        'expires': DateTime.now()
            .add(const Duration(hours: 2))
            .toIso8601String(),
      }),
    );
    await tester.runAsync(() => monitor.restore(startTimers: false));
    AppShell.tab.value = AppShell.tabHome;
    await tester.pumpAndSettle();
    await tester.drag(homeScroll.first, const Offset(0, 4000));
    await tester.pumpAndSettle();
    expect(find.text('NO ACTIVE WATCH'), findsNothing);
    expect(find.text('Open live tracker'), findsOneWidget);
    await capture('home-live-dark');
    AppShell.tab.value = AppShell.tabMonitor;
    await tester.pumpAndSettle();
    await capture('live-dark');
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    monitor.dispose();
  });
}
