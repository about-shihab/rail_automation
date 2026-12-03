import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rail_automation/design/train_art.dart';
import 'package:rail_automation/services/route_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    RouteMemory.instance.resetForTesting();
  });

  test('routes encode, decode and compare case-insensitively', () {
    const r = RailRoute('Dhaka', 'Sylhet');
    expect(RailRoute.decode(r.encode()), r);
    expect(const RailRoute('dhaka', 'SYLHET'), r);
    expect(r.reversed, const RailRoute('Sylhet', 'Dhaka'));
    expect(RailRoute.decode('broken'), isNull);
    expect(RailRoute.decode('Dhaka| '), isNull);
  });

  test('recent routes move to the front, dedupe and cap', () async {
    final m = RouteMemory.instance;
    await m.load();
    for (var i = 0; i < 8; i++) {
      await m.remember(RailRoute('A$i', 'B$i'));
    }
    await m.remember(const RailRoute('a3', 'b3'));
    expect(m.recent.length, RouteMemory.maxRecent);
    expect(m.recent.first, const RailRoute('A3', 'B3'));
    expect(m.recent.where((r) => r == const RailRoute('A3', 'B3')).length, 1);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(RouteMemory.recentKey)!.first, 'a3|b3');

    await m.clearRecent();
    expect(m.recent, isEmpty);
  });

  test('favourites toggle and persist across loads', () async {
    final m = RouteMemory.instance;
    await m.load();
    const r = RailRoute('Dhaka', 'Chattogram');
    await m.toggleFavourite(r);
    expect(m.isFavourite(r), isTrue);

    m.resetForTesting();
    await m.load();
    expect(m.favourites, [r]);
    await m.toggleFavourite(r);
    expect(m.isFavourite(r), isFalse);
  });

  test('prefill hands a route to listeners', () {
    final m = RouteMemory.instance;
    RailRoute? got;
    void listener() => got = m.pendingPrefill.value;
    m.pendingPrefill.addListener(listener);
    m.prefill(const RailRoute('Dhaka', 'Khulna'));
    m.pendingPrefill.removeListener(listener);
    expect(got, const RailRoute('Dhaka', 'Khulna'));
  });

  test('station codes are short and stable', () {
    expect(stationCode('Dhaka'), 'DHK');
    expect(stationCode('Chattogram'), 'CTG');
    expect(stationCode('Sylhet'), 'SYL');
    final unknown = stationCode('Ishwardi Junction');
    expect(unknown.length, inInclusiveRange(1, 4));
    expect(unknown, unknown.toUpperCase());
  });

  testWidgets('split-flap text renders one tile per character', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Center(child: SplitFlapText('CTG'))),
    );
    await tester.pumpAndSettle();
    for (final c in ['C', 'T', 'G']) {
      expect(find.text(c), findsOneWidget);
    }
  });
}
