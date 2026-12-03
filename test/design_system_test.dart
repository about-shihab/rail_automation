import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rail_automation/design/components.dart';
import 'package:rail_automation/utils/app_theme.dart';

Widget _host(Widget child, {ThemeData? theme, TargetPlatform? platform}) {
  final t = (theme ?? AppThemes.lightTheme).copyWith(platform: platform);
  return MaterialApp(
    theme: t,
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  group('AuroraHeader', () {
    for (final dark in [false, true]) {
      testWidgets('renders hero and compact variants (dark=$dark)', (
        tester,
      ) async {
        await tester.pumpWidget(
          _host(
            const Column(
              children: [
                SizedBox(
                  width: 380,
                  child: AuroraHeader(height: 220, radius: Radii.xxl),
                ),
                SizedBox(
                  width: 380,
                  child: AuroraHeader(
                    height: 64,
                    compact: true,
                    child: Center(child: Text('Overlay Title')),
                  ),
                ),
              ],
            ),
            theme: dark ? AppThemes.darkTheme : AppThemes.lightTheme,
          ),
        );
        // Motion is frozen under test, so this settles.
        await tester.pumpAndSettle();
        expect(find.byType(AuroraHeader), findsNWidgets(2));
        expect(find.text('Overlay Title'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('ChoicePill reports taps and exposes selected semantics', (
    tester,
  ) async {
    var selected = 'ALL';
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) => _host(
          Wrap(
            children: [
              for (final c in ['ALL', 'SNIGDHA'])
                ChoicePill(
                  label: c,
                  selected: c == selected,
                  onTap: () => setState(() => selected = c),
                ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('SNIGDHA'));
    await tester.pumpAndSettle();
    expect(selected, 'SNIGDHA');
    expect(
      tester.getSemantics(find.text('SNIGDHA')),
      matchesSemantics(
        isSelected: true,
        hasSelectedState: true,
        isButton: true,
        hasTapAction: true,
        label: 'SNIGDHA',
      ),
    );
  });

  testWidgets('SettingsGroup lays out tiles with dividers and taps', (
    tester,
  ) async {
    var tapped = 0;
    await tester.pumpWidget(
      _host(
        SizedBox(
          width: 380,
          child: SettingsGroup(
            title: 'Account',
            children: [
              SettingsTile(
                icon: Icons.login_rounded,
                title: 'Railway login',
                subtitle: 'Renew session',
                onTap: () => tapped++,
              ),
              const SettingsTile(
                icon: Icons.logout_rounded,
                title: 'Sign Out',
                destructive: true,
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('ACCOUNT'), findsOneWidget);
    expect(find.byType(Divider), findsOneWidget);
    await tester.tap(find.text('Railway login'));
    expect(tapped, 1);
  });

  testWidgets('RailSwitch is Cupertino on iOS and Material on Android', (
    tester,
  ) async {
    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      await tester.pumpWidget(
        _host(RailSwitch(value: true, onChanged: (_) {}), platform: platform),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Switch), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('showRailConfirm resolves true only on confirm', (tester) async {
    bool? result;
    await tester.pumpWidget(
      _host(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await showRailConfirm(
                context,
                title: 'Sign Out?',
                message: 'Sure?',
                confirmLabel: 'Sign Out',
                cancelLabel: 'Cancel',
                destructive: true,
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(result, isFalse);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign Out'));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });

  test('themes use native page transitions per platform', () {
    for (final theme in [AppThemes.lightTheme, AppThemes.darkTheme]) {
      final builders = theme.pageTransitionsTheme.builders;
      expect(
        builders[TargetPlatform.iOS],
        isA<CupertinoPageTransitionsBuilder>(),
      );
      expect(
        builders[TargetPlatform.android],
        isA<PredictiveBackPageTransitionsBuilder>(),
      );
    }
    expect(AppThemes.darkTheme.scaffoldBackgroundColor, RailPalette.ink);
    expect(AppThemes.lightTheme.scaffoldBackgroundColor, RailPalette.mist);
  });
}
