import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A station pair.
@immutable
class RailRoute {
  final String from;
  final String to;
  const RailRoute(this.from, this.to);

  RailRoute get reversed => RailRoute(to, from);

  String encode() => '$from|$to';

  static RailRoute? decode(String raw) {
    final p = raw.split('|');
    if (p.length != 2 || p[0].trim().isEmpty || p[1].trim().isEmpty) {
      return null;
    }
    return RailRoute(p[0].trim(), p[1].trim());
  }

  @override
  bool operator ==(Object other) =>
      other is RailRoute &&
      other.from.toLowerCase() == from.toLowerCase() &&
      other.to.toLowerCase() == to.toLowerCase();

  @override
  int get hashCode => Object.hash(from.toLowerCase(), to.toLowerCase());
}

/// Remembers the traveller's recent and favourite routes and lets any screen
/// hand a route to the journey planner.
class RouteMemory extends ChangeNotifier {
  RouteMemory._();
  static final RouteMemory instance = RouteMemory._();

  static const recentKey = 'rps_recent_routes';
  static const favouriteKey = 'rps_favourite_routes';
  static const maxRecent = 6;

  /// Popular intercity corridors offered as one-tap suggestions.
  static const popular = [
    RailRoute('Dhaka', 'Chattogram'),
    RailRoute('Dhaka', "Cox's Bazar"),
    RailRoute('Dhaka', 'Sylhet'),
    RailRoute('Dhaka', 'Rajshahi'),
    RailRoute('Dhaka', 'Khulna'),
    RailRoute('Dhaka', 'Rangpur'),
  ];

  List<RailRoute> _recent = const [];
  List<RailRoute> _favourites = const [];
  bool _loaded = false;

  /// A route waiting to be applied by the planner (consumed once).
  final ValueNotifier<RailRoute?> pendingPrefill = ValueNotifier(null);

  List<RailRoute> get recent => _recent;
  List<RailRoute> get favourites => _favourites;
  bool get loaded => _loaded;

  bool isFavourite(RailRoute r) => _favourites.contains(r);

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _recent = _read(prefs, recentKey);
      _favourites = _read(prefs, favouriteKey);
    } catch (_) {}
    _loaded = true;
    notifyListeners();
  }

  static List<RailRoute> _read(SharedPreferences prefs, String key) =>
      (prefs.getStringList(key) ?? const [])
          .map(RailRoute.decode)
          .whereType<RailRoute>()
          .toList();

  Future<void> _write(String key, List<RailRoute> routes) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(key, routes.map((r) => r.encode()).toList());
    } catch (_) {}
  }

  Future<void> remember(RailRoute route) async {
    _recent = [
      route,
      ..._recent.where((r) => r != route),
    ].take(maxRecent).toList();
    notifyListeners();
    await _write(recentKey, _recent);
  }

  Future<void> toggleFavourite(RailRoute route) async {
    _favourites = isFavourite(route)
        ? _favourites.where((r) => r != route).toList()
        : [route, ..._favourites];
    notifyListeners();
    await _write(favouriteKey, _favourites);
  }

  Future<void> clearRecent() async {
    _recent = const [];
    notifyListeners();
    await _write(recentKey, _recent);
  }

  /// Ask the planner to load [route].
  void prefill(RailRoute route) => pendingPrefill.value = route;

  @visibleForTesting
  void resetForTesting() {
    _recent = const [];
    _favourites = const [];
    _loaded = false;
    pendingPrefill.value = null;
  }
}
