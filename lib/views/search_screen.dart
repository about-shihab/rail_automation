import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design/components.dart';
import '../design/train_art.dart';
import '../services/route_memory.dart';
import '../models/auth_session.dart';
import '../services/api_service.dart';
import '../services/app_config.dart';
import '../services/booking_service.dart';
import '../services/credit_service.dart';
import '../services/firebase_user_service.dart';
import '../services/journey_schedule.dart';
import '../services/language_service.dart';
import '../services/login_flow.dart';
import '../services/login_recovery_required.dart';
import '../services/monitor_service.dart';
import '../services/notification_service.dart';
import '../services/rail_api_client.dart';
import '../services/railway_credentials_rejected.dart';
import '../services/secure_store.dart';
import '../services/web_session_service.dart';
import '../utils/app_theme.dart';
import '../utils/railway_stations.dart';
import '../widgets/journey_search_button.dart';
import '../widgets/station_autocomplete.dart';
import 'app_shell.dart';
import 'recharge_credit_dialog.dart';
import 'train_selection_screen.dart';
import 'watch_options_dialog.dart';
import 'webview_login_screen.dart';

/// Home tab: the journey planner.
///
/// An aurora hero greets the traveller; a boarding-pass style planner card
/// overlaps it with From/To stations, a swipeable date strip, seat-class
/// pills and the search call-to-action. Recent routes sit below for
/// one-tap reuse.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen>
    with TickerProviderStateMixin {
  static const _dateStripDays = 30;

  List<String> get _stations {
    final fromConfig = AppConfig.instance.strings('stations');
    if (fromConfig.length >= railwayStations.length) return fromConfig;
    return railwayStations;
  }

  List<String> get _classes => AppConfig.instance.strings('seat_classes');

  String _fromCity = '';
  String _toCity = '';
  DateTime _date = _today().add(const Duration(days: 3));
  String _selectedClass = 'ALL';
  AuthSession? _auth;
  bool _loading = false;
  final _memory = RouteMemory.instance;

  final _dateScroll = ScrollController();

  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  )..forward();

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void initState() {
    super.initState();
    _initSession();
    if (!_memory.loaded) _memory.load();
    _memory.pendingPrefill.addListener(_applyPrefill);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _applyPrefill();
      _scrollDateIntoView();
    });
  }

  @override
  void dispose() {
    _memory.pendingPrefill.removeListener(_applyPrefill);
    _enter.dispose();
    _dateScroll.dispose();
    super.dispose();
  }

  // ── Session & history ────────────────────────────────────────────────────

  Future<void> _initSession() async {
    final session = await AuthSession.load();
    if (!mounted) return;
    if (session == null) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => const WebviewLoginScreen(clearSession: true),
        ),
      );
      return;
    }
    setState(() => _auth = session);
    unawaited(FirebaseUserService().syncUserOnLogin(session));

    try {
      final prefs = await SharedPreferences.getInstance();
      final savedFrom = prefs.getString('rps_last_from_station');
      final savedTo = prefs.getString('rps_last_to_station');
      if (mounted && _memory.pendingPrefill.value == null) {
        setState(() {
          if (savedFrom != null && savedFrom.trim().isNotEmpty) {
            _fromCity = savedFrom.trim();
          }
          if (savedTo != null && savedTo.trim().isNotEmpty) {
            _toCity = savedTo.trim();
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _saveStationHistory(String from, String to) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (from.trim().isNotEmpty) {
        await prefs.setString('rps_last_from_station', from.trim());
      }
      if (to.trim().isNotEmpty) {
        await prefs.setString('rps_last_to_station', to.trim());
      }
    } catch (_) {}
  }

  Future<void> _rememberRoute(String from, String to) =>
      _memory.remember(RailRoute(from.trim(), to.trim()));

  /// Apply a route handed over from Home (favourites, recent, popular).
  void _applyPrefill() {
    final r = _memory.pendingPrefill.value;
    if (r == null || !mounted) return;
    _memory.pendingPrefill.value = null;
    _useRoute(r);
  }

  Future<void> _logout() async {
    await context.read<MonitorService>().clearSearch();
    try {
      await WebSessionService.clear();
    } catch (_) {}
    await FirebaseUserService().clearSession();
    await CreditService().onLogout();
    await AuthSession.clear();
    await BookingService.clear();
    await SecureStore.delete('rail_action_token');
    await SecureStore.delete('rail_hold_seconds');
    await SecureStore.delete('rail_user');
    await NotificationService().clearAlerts();
    if (mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => const WebviewLoginScreen(clearSession: true),
        ),
        (_) => false,
      );
    }
  }

  // ── Search ───────────────────────────────────────────────────────────────

  void _toast(String message, {Color? color, IconData? icon, int secs = 3}) {
    showRailToast(
      context,
      message,
      color: color,
      icon: icon ?? Icons.info_outline_rounded,
      duration: Duration(seconds: secs),
    );
  }

  Future<void> _search() async {
    if (_loading) return;
    final lang = LanguageService.of(context, listen: false);
    if (CreditService().credits <= 0) {
      RechargeCreditDialog.show(context);
      _toast(
        lang.tr(
          'You have 0 credits. Please buy credits to search and auto-book.',
          'আপনার কোনো ক্রেডিট নেই। টিকেট অনুসন্ধান ও বুকিং করতে ক্রেডিট কিনুন।',
        ),
        color: AppColors.error,
        icon: Icons.bolt_rounded,
      );
      return;
    }
    if (_fromCity.trim().isEmpty || _toCity.trim().isEmpty) {
      _toast(
        lang.tr(
          'Please select both departure and arrival stations.',
          'অনুগ্রহ করে যাত্রা শুরুর ও গন্তব্যের স্টেশন নির্বাচন করুন।',
        ),
        color: AppColors.error,
        icon: Icons.place_outlined,
      );
      return;
    }
    if (_fromCity.trim().toLowerCase() == _toCity.trim().toLowerCase()) {
      _toast(
        lang.tr(
          'Departure and arrival stations cannot be the same. Choose different stations.',
          'যাত্রা শুরুর এবং গন্তব্যের স্টেশন একই হতে পারে না।',
        ),
        color: AppColors.error,
        icon: Icons.swap_vert_rounded,
      );
      return;
    }
    final remainingSec = RailApiClient.cooldownRemaining.inSeconds;
    if (remainingSec > 0) {
      _toast(
        lang.tr(
          'Server is busy. Please slow down and wait $remainingSec seconds.',
          'সার্ভারে অতিরিক্ত চাপ। গতি কমিয়ে $remainingSec সেকেন্ড পর চেষ্টা করুন।',
        ),
        color: AppColors.warning,
        icon: Icons.hourglass_top_rounded,
      );
      return;
    }
    await _saveStationHistory(_fromCity, _toCity);
    unawaited(_rememberRoute(_fromCity, _toCity));
    if (_auth == null) {
      _logout();
      return;
    }
    setState(() => _loading = true);
    final date = DateFormat('dd-MMM-yyyy').format(_date);
    try {
      if (JourneySchedule.isOutsideWindow(date)) {
        setState(() => _loading = false);
        if (await BookingService.pending() != null) {
          if (mounted) AppShell.goTo(context, AppShell.tabMonitor);
          return;
        }
        if (!mounted) return;
        final monitor = context.read<MonitorService>();
        final startsAt = JourneySchedule.salesOpenAt(date)!;
        final intent = await showWatchOptions(
          context,
          seatClass: _selectedClass,
          scheduledStart: JourneySchedule.formatStart(startsAt),
        );
        if (intent == null || !mounted) return;
        if (monitor.isMonitoring) {
          final replace = await showRailConfirm(
            context,
            title: lang.tr(
              'Replace current search?',
              'বর্তমান অনুসন্ধান বদলাবেন?',
            ),
            message: lang.tr(
              'This schedule will replace your current monitored journey.',
              'এই সময়সূচি বর্তমান যাত্রার অনুসন্ধানের পরিবর্তে চালু হবে।',
            ),
            confirmLabel: lang.tr('Schedule', 'সময়সূচি করুন'),
            cancelLabel: lang.tr('Cancel', 'বাতিল'),
          );
          if (!replace || !mounted) return;
        }
        monitor.startMonitoring(
          fromCity: _fromCity,
          toCity: _toCity,
          dateOfJourney: date,
          targetSeatClass: _selectedClass,
          intent: intent,
        );
        AppShell.goTo(context, AppShell.tabMonitor);
        return;
      }
      final result = await ApiService.searchTrips(
        fromCity: _fromCity,
        toCity: _toCity,
        dateOfJourney: date,
        seatClass: _selectedClass,
        authSession: _auth!,
      );
      if (mounted) {
        setState(() => _loading = false);
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => TrainSelectionScreen(
              searchResponse: result,
              fromCity: _fromCity,
              toCity: _toCity,
              dateOfJourney: date,
              initialClass: _selectedClass,
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      if (LoginFlow.needsLogin(e)) {
        final ok = await LoginFlow.openManualLogin(
          credentialsRejected: RailwayCredentialsRejected.isError(e),
        );
        if (ok && mounted) {
          final fresh = await AuthSession.load();
          if (fresh != null && mounted) setState(() => _auth = fresh);
        }
        return;
      }
      showRailToast(
        context,
        e.toString().replaceAll('Exception: ', ''),
        color: AppColors.error,
        icon: Icons.error_outline_rounded,
        action: e is LoginRecoveryRequired
            ? SnackBarAction(
                label: LanguageService.instance.tr('Log in', 'লগইন'),
                textColor: Colors.white,
                onPressed: () =>
                    NotificationService().openBooking('rail://login'),
              )
            : null,
      );
    }
  }

  // ── Station handlers ─────────────────────────────────────────────────────

  void _swappedNotice() {
    final lang = LanguageService.of(context, listen: false);
    _toast(
      lang.tr(
        'Swapped stations: From and To cannot be the same.',
        'স্টেশন অদলবদল করা হয়েছে: শুরুর ও গন্তব্যের স্টেশন এক হতে পারে না।',
      ),
      icon: Icons.swap_vert_rounded,
      secs: 2,
    );
  }

  void _handleFromChanged(String station) {
    if (station.trim().isNotEmpty &&
        station.trim().toLowerCase() == _toCity.trim().toLowerCase()) {
      setState(() {
        final prev = _fromCity;
        _fromCity = station;
        _toCity = prev;
      });
      _saveStationHistory(_fromCity, _toCity);
      _swappedNotice();
    } else {
      setState(() => _fromCity = station);
      _saveStationHistory(station, _toCity);
    }
  }

  void _handleToChanged(String station) {
    if (station.trim().isNotEmpty &&
        station.trim().toLowerCase() == _fromCity.trim().toLowerCase()) {
      setState(() {
        final prev = _toCity;
        _toCity = station;
        _fromCity = prev;
      });
      _saveStationHistory(_fromCity, _toCity);
      _swappedNotice();
    } else {
      setState(() => _toCity = station);
      _saveStationHistory(_fromCity, station);
    }
  }

  void _swap() {
    HapticFeedback.selectionClick();
    setState(() {
      final t = _fromCity;
      _fromCity = _toCity;
      _toCity = t;
    });
    _saveStationHistory(_fromCity, _toCity);
  }

  void _useRoute(RailRoute r) {
    HapticFeedback.selectionClick();
    setState(() {
      _fromCity = r.from;
      _toCity = r.to;
    });
    _saveStationHistory(r.from, r.to);
  }

  // ── Dates ────────────────────────────────────────────────────────────────

  void _setDate(DateTime d) {
    setState(() => _date = DateTime(d.year, d.month, d.day));
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollDateIntoView());
  }

  void _scrollDateIntoView() {
    if (!_dateScroll.hasClients) return;
    final idx = _date.difference(_today()).inDays;
    if (idx < 0 || idx >= _dateStripDays) return;
    const itemExtent = 64.0 + 8.0;
    final target = (idx * itemExtent - 24).clamp(
      0.0,
      _dateScroll.position.maxScrollExtent,
    );
    _dateScroll.animateTo(
      target,
      duration: Motion.of(context, Motion.slow),
      curve: Motion.curve,
    );
  }

  Future<void> _pickDate() async {
    final p = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: _today(),
      lastDate: _today().add(const Duration(days: 365)),
    );
    if (p != null) _setDate(p);
  }

  // ── Build ────────────────────────────────────────────────────────────────

  Widget _reveal(int order, Widget child) {
    return AnimatedBuilder(
      animation: _enter,
      child: child,
      builder: (context, child) {
        if (MediaQuery.disableAnimationsOf(context)) return child!;
        final start = (order * 0.12).clamp(0.0, 0.6);
        final t = Curves.easeOutCubic.transform(
          ((_enter.value - start) / (1 - start)).clamp(0.0, 1.0),
        );
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(-28 * (1 - t), 0),
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = isDarkOf(context);
    final credit = context.watch<CreditService>();
    final monitor = context.watch<MonitorService>();
    final lang = context.watch<LanguageService>();
    final outside = JourneySchedule.isOutsideWindow(
      DateFormat('dd-MMM-yyyy').format(_date),
    );
    final hasFrom = _fromCity.trim().isNotEmpty;
    final hasTo = _toCity.trim().isNotEmpty;
    final progress = (hasFrom ? 0.45 : 0.0) + (hasTo ? 0.55 : 0.0);
    final route = RailRoute(_fromCity.trim(), _toCity.trim());
    final canFavourite = hasFrom && hasTo;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg(isDark),
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Column(
          children: [
            _StationBoardHeader(
              from: _fromCity,
              to: _toCity,
              progress: progress,
              credits: credit.credits,
              lang: lang,
            ),
            Expanded(
              child: SingleChildScrollView(
                physics: railScrollPhysics(context),
                padding: const EdgeInsets.fromLTRB(14, 18, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (monitor.isMonitoring)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: _LiveSearchBanner(monitor: monitor, lang: lang),
                      ),
                    _reveal(
                      0,
                      _Stop(
                        number: 1,
                        title: lang.tr('Route', 'রুট'),
                        done: hasFrom && hasTo,
                        trailing: canFavourite
                            ? ListenableBuilder(
                                listenable: _memory,
                                builder: (context, _) {
                                  final fav = _memory.isFavourite(route);
                                  return IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: fav
                                        ? lang.tr(
                                            'Remove favourite',
                                            'প্রিয় থেকে সরান',
                                          )
                                        : lang.tr(
                                            'Save as favourite',
                                            'প্রিয় হিসেবে রাখুন',
                                          ),
                                    onPressed: () {
                                      HapticFeedback.selectionClick();
                                      _memory.toggleFavourite(route);
                                    },
                                    icon: Icon(
                                      fav
                                          ? Icons.star_rounded
                                          : Icons.star_outline_rounded,
                                      color: fav
                                          ? RailPalette.amber
                                          : AppColors.textMuted(isDark),
                                    ),
                                  );
                                },
                              )
                            : null,
                        child: Stack(
                          alignment: Alignment.centerRight,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(right: 54),
                              child: Column(
                                children: [
                                  StationAutocomplete(
                                    label: lang.tr('From', 'কোথা থেকে'),
                                    value: _fromCity,
                                    otherValue: _toCity,
                                    icon: Icons.trip_origin_rounded,
                                    stations: _stations,
                                    onSelected: _handleFromChanged,
                                  ),
                                  const SizedBox(height: 10),
                                  StationAutocomplete(
                                    label: lang.tr('To', 'কোথায় যাবেন'),
                                    value: _toCity,
                                    otherValue: _fromCity,
                                    icon: Icons.location_on_rounded,
                                    stations: _stations,
                                    onSelected: _handleToChanged,
                                  ),
                                ],
                              ),
                            ),
                            _SwapButton(
                              onTap: _swap,
                              turnKey: '$_fromCity/$_toCity',
                              tooltip: lang.tr(
                                'Swap stations',
                                'স্টেশন অদলবদল',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    _reveal(
                      1,
                      _Stop(
                        number: 2,
                        title: lang.tr('Journey date', 'যাত্রার তারিখ'),
                        done: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _DateStrip(
                              controller: _dateScroll,
                              selected: _date,
                              days: _dateStripDays,
                              today: _today(),
                              lang: lang,
                              onSelect: _setDate,
                              onMore: _pickDate,
                            ),
                            if (outside) ...[
                              const SizedBox(height: 10),
                              _ScheduleNotice(lang: lang),
                            ],
                          ],
                        ),
                      ),
                    ),
                    _reveal(
                      2,
                      _Stop(
                        number: 3,
                        title: lang.tr('Class', 'শ্রেণি'),
                        done: true,
                        child: _ClassPicker(
                          classes: _classes,
                          selected: _selectedClass,
                          lang: lang,
                          onSelect: (v) => setState(() => _selectedClass = v),
                        ),
                      ),
                    ),
                    _reveal(
                      3,
                      _Stop(
                        number: 4,
                        title: lang.tr(
                          'Ready to depart',
                          'যাত্রার জন্য প্রস্তুত',
                        ),
                        done: hasFrom && hasTo,
                        last: true,
                        child: _TripSummary(
                          from: _fromCity,
                          to: _toCity,
                          date: _date,
                          seatClass: _selectedClass == 'ALL'
                              ? lang.tr('Any class', 'যেকোনো শ্রেণি')
                              : _selectedClass,
                          scheduled: outside,
                          lang: lang,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            _DepartBar(
              child: JourneySearchButton(
                label: credit.credits <= 0
                    ? lang.tr('Add credits', 'ক্রেডিট যোগ করুন')
                    : outside
                    ? lang.tr('Schedule Search', 'অনুসন্ধানের সময়সূচি')
                    : lang.tr('Search Trains', 'ট্রেন অনুসন্ধান'),
                icon: credit.credits <= 0
                    ? Icons.bolt_rounded
                    : outside
                    ? Icons.event_available_rounded
                    : Icons.search_rounded,
                loading: _loading,
                onPressed: _loading
                    ? null
                    : (credit.credits <= 0
                          ? () => RechargeCreditDialog.show(context)
                          : _search),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Station board header
// ─────────────────────────────────────────────────────────────────────────────

class _StationBoardHeader extends StatelessWidget {
  final String from, to;
  final double progress;
  final int credits;
  final LanguageService lang;

  const _StationBoardHeader({
    required this.from,
    required this.to,
    required this.progress,
    required this.credits,
    required this.lang,
  });

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      padding: EdgeInsets.fromLTRB(18, top + 8, 10, 12),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF081120), Color(0xFF0F1D36), Color(0xFF1A1748)],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(Radii.xxl)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.departure_board_rounded,
                color: Color(0xFFFDE68A),
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Rail Pro',
                      style: TextStyle(
                        color: Color(0xFFFDE68A),
                        fontSize: 11,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      lang.tr('Plan your journey', 'যাত্রা পরিকল্পনা'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ],
                ),
              ),
              NavCreditPill(
                credits: credits,
                onTap: () => RechargeCreditDialog.show(context),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _BoardStation(name: from, alignEnd: false)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Icon(
                  Icons.east_rounded,
                  color: Colors.white.withValues(alpha: 0.5),
                ),
              ),
              Expanded(child: _BoardStation(name: to, alignEnd: true)),
              const SizedBox(width: 8),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: RouteTrack(progress: progress, height: 44),
          ),
        ],
      ),
    );
  }
}

class _BoardStation extends StatelessWidget {
  final String name;
  final bool alignEnd;
  const _BoardStation({required this.name, required this.alignEnd});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [SplitFlapText(stationCode(name), size: 20)],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Timeline stops
// ─────────────────────────────────────────────────────────────────────────────

/// One stop on the planner's railway line: a numbered station node on a
/// vertical track, a title and its content.
class _Stop extends StatelessWidget {
  final int number;
  final String title;
  final bool done;
  final bool last;
  final Widget? trailing;
  final Widget child;

  const _Stop({
    required this.number,
    required this.title,
    required this.child,
    this.done = false,
    this.last = false,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final dark = isDarkOf(context);
    return Stack(
      children: [
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: 34,
          child: CustomPaint(
            painter: _SpinePainter(dark: dark, last: last, lit: done),
          ),
        ),
        Positioned(
          left: 3,
          top: 2,
          child: AnimatedContainer(
            duration: Motion.of(context, Motion.base),
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: done ? RailGradients.brand : null,
              color: done ? null : AppColors.cardBg(dark),
              border: Border.all(
                color: done
                    ? Colors.white.withValues(alpha: 0.4)
                    : AppColors.cardBorder(dark),
                width: 2,
              ),
              boxShadow: done
                  ? Shadows.glow(AppColors.primary, strength: .35)
                  : null,
            ),
            alignment: Alignment.center,
            child: Text(
              '$number',
              style: TextStyle(
                color: done ? Colors.white : AppColors.textMuted(dark),
                fontWeight: FontWeight.w900,
                fontSize: 12.5,
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(46, 0, 0, last ? 0 : 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 32,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.2,
                          color: AppColors.textPrimary(dark),
                        ),
                      ),
                    ),
                    ?trailing,
                  ],
                ),
              ),
              const SizedBox(height: 8),
              child,
            ],
          ),
        ),
      ],
    );
  }
}

class _SpinePainter extends CustomPainter {
  final bool dark, last, lit;
  _SpinePainter({required this.dark, required this.last, required this.lit});

  @override
  void paint(Canvas canvas, Size size) {
    if (last) return;
    const cx = 17.0;
    final top = 30.0, bottom = size.height + 2;
    final sleeper = Paint()
      ..color = dark ? const Color(0xFF2B2420) : const Color(0xFFE2D6C6);
    for (double y = top + 4; y < bottom; y += 9) {
      canvas.drawRect(Rect.fromLTWH(cx - 8, y, 16, 3), sleeper);
    }
    final rail = Paint()
      ..strokeWidth = 2
      ..color = lit
          ? RailPalette.emerald.withValues(alpha: 0.85)
          : (dark ? const Color(0xFF475569) : const Color(0xFF94A3B8));
    canvas.drawLine(Offset(cx - 5, top), Offset(cx - 5, bottom), rail);
    canvas.drawLine(Offset(cx + 5, top), Offset(cx + 5, bottom), rail);
  }

  @override
  bool shouldRepaint(_SpinePainter old) =>
      old.dark != dark || old.last != last || old.lit != lit;
}

class _ScheduleNotice extends StatelessWidget {
  final LanguageService lang;
  const _ScheduleNotice({required this.lang});

  @override
  Widget build(BuildContext context) {
    final dark = isDarkOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.indigo.withValues(alpha: dark ? 0.18 : 0.08),
        borderRadius: BorderRadius.circular(Radii.sm),
        border: Border.all(color: AppColors.indigo.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.schedule_rounded,
            size: 18,
            color: dark ? const Color(0xFFA5B4FC) : AppColors.indigo,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              lang.tr(
                'Ticket sales are not open yet. We will start searching automatically when they open.',
                'টিকেট বিক্রি এখনো শুরু হয়নি। বিক্রি শুরু হলে স্বয়ংক্রিয়ভাবে অনুসন্ধান শুরু হবে।',
              ),
              style: TextStyle(
                fontSize: 12.5,
                height: 1.35,
                color: AppColors.textSecondary(dark),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Boarding-pass summary of the trip being planned.
class _TripSummary extends StatelessWidget {
  final String from, to, seatClass;
  final DateTime date;
  final bool scheduled;
  final LanguageService lang;

  const _TripSummary({
    required this.from,
    required this.to,
    required this.date,
    required this.seatClass,
    required this.scheduled,
    required this.lang,
  });

  @override
  Widget build(BuildContext context) {
    final dark = isDarkOf(context);
    final ready = from.trim().isNotEmpty && to.trim().isNotEmpty;
    Widget cell(String label, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontSize: 10,
              letterSpacing: 1.1,
              fontWeight: FontWeight.w800,
              color: AppColors.textMuted(dark),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary(dark),
            ),
          ),
        ],
      ),
    );
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ready
                ? '${stationCode(from)}  ⟶  ${stationCode(to)}'
                : lang.tr('Choose both stations', 'দুটি স্টেশন বাছাই করুন'),
            style: TextStyle(
              fontSize: ready ? 22 : 15,
              fontWeight: FontWeight.w900,
              letterSpacing: ready ? 2 : 0,
              color: ready
                  ? AppColors.brandOn(dark)
                  : AppColors.textMuted(dark),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              cell(
                lang.tr('Date', 'তারিখ'),
                DateFormat('EEE, d MMM').format(date),
              ),
              cell(lang.tr('Seat', 'আসন'), seatClass),
              cell(
                lang.tr('Mode', 'ধরন'),
                scheduled
                    ? lang.tr('Scheduled', 'নির্ধারিত')
                    : lang.tr('Live search', 'সরাসরি'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Fixed bottom bar that holds the departure call-to-action.
class _DepartBar extends StatelessWidget {
  final Widget child;
  const _DepartBar({required this.child});

  @override
  Widget build(BuildContext context) {
    final dark = isDarkOf(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: BoxDecoration(
        color: AppColors.scaffoldBg(dark),
        border: Border(
          top: BorderSide(
            color: AppColors.cardBorder(dark).withValues(alpha: .6),
          ),
        ),
      ),
      child: child,
    );
  }
}

class _SwapButton extends StatelessWidget {
  final VoidCallback onTap;
  final String turnKey;
  final String tooltip;
  const _SwapButton({
    required this.onTap,
    required this.turnKey,
    required this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final dark = isDarkOf(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        shape: const CircleBorder(),
        color: Colors.transparent,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Ink(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RailGradients.brand,
              border: Border.all(color: AppColors.cardBg(dark), width: 3),
              boxShadow: Shadows.glow(AppColors.primary, strength: .35),
            ),
            child: AnimatedSwitcher(
              duration: Motion.of(context, Motion.base),
              transitionBuilder: (child, animation) => RotationTransition(
                turns: Tween<double>(begin: 0.5, end: 1).animate(animation),
                child: FadeTransition(opacity: animation, child: child),
              ),
              child: Icon(
                Icons.swap_vert_rounded,
                key: ValueKey(turnKey),
                color: Colors.white,
                size: 22,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Date strip
// ─────────────────────────────────────────────────────────────────────────────

class _DateStrip extends StatelessWidget {
  final ScrollController controller;
  final DateTime selected;
  final DateTime today;
  final int days;
  final LanguageService lang;
  final ValueChanged<DateTime> onSelect;
  final VoidCallback onMore;

  const _DateStrip({
    required this.controller,
    required this.selected,
    required this.today,
    required this.days,
    required this.lang,
    required this.onSelect,
    required this.onMore,
  });

  @override
  Widget build(BuildContext context) {
    final dark = isDarkOf(context);
    final locale = lang.isBangla ? 'bn' : 'en';
    final inStrip =
        !selected.isBefore(today) && selected.difference(today).inDays < days;

    return SizedBox(
      height: 78,
      child: Row(
        children: [
          Expanded(
            child: ListView.separated(
              controller: controller,
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: days,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final d = today.add(Duration(days: i));
                final isSel = DateUtils.isSameDay(d, selected);
                final top = i == 0
                    ? lang.tr('Today', 'আজ')
                    : i == 1
                    ? lang.tr('Tmrw', 'কাল')
                    : _safeFormat('EEE', locale, d);
                return _DateChip(
                  top: top,
                  day: _safeFormat('d', locale, d),
                  month: _safeFormat('MMM', locale, d),
                  selected: isSel,
                  onTap: () => onSelect(d),
                );
              },
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: !inStrip
                ? AppColors.brandOn(dark).withValues(alpha: 0.14)
                : AppColors.inputFill(dark),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Radii.md),
              side: BorderSide(
                color: !inStrip
                    ? AppColors.brandOn(dark)
                    : AppColors.inputBorder(dark),
              ),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(Radii.md),
              onTap: onMore,
              child: SizedBox(
                width: 56,
                height: 78,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.calendar_month_rounded,
                      color: AppColors.brandOn(dark),
                      size: 22,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      inStrip
                          ? lang.tr('More', 'আরও')
                          : DateFormat('d MMM').format(selected),
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textSecondary(dark),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _safeFormat(String pattern, String locale, DateTime d) {
    try {
      return DateFormat(pattern, locale).format(d);
    } catch (_) {
      return DateFormat(pattern).format(d);
    }
  }
}

class _DateChip extends StatelessWidget {
  final String top, day, month;
  final bool selected;
  final VoidCallback onTap;

  const _DateChip({
    required this.top,
    required this.day,
    required this.month,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dark = isDarkOf(context);
    final fgMuted = selected
        ? Colors.white.withValues(alpha: 0.85)
        : AppColors.textMuted(dark);
    return Semantics(
      selected: selected,
      button: true,
      label: '$top $day $month',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: Motion.of(context, Motion.base),
          curve: Motion.curve,
          width: 64,
          decoration: BoxDecoration(
            gradient: selected ? RailGradients.brand : null,
            color: selected ? null : AppColors.inputFill(dark),
            borderRadius: BorderRadius.circular(Radii.md),
            border: Border.all(
              color: selected
                  ? Colors.transparent
                  : AppColors.inputBorder(dark),
            ),
            boxShadow: selected
                ? Shadows.glow(AppColors.primary, strength: dark ? .4 : .25)
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                top,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: fgMuted,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                day,
                style: TextStyle(
                  fontSize: 21,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : AppColors.textPrimary(dark),
                ),
              ),
              Text(
                month,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: fgMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Class picker
// ─────────────────────────────────────────────────────────────────────────────

class _ClassPicker extends StatelessWidget {
  final List<String> classes;
  final String selected;
  final LanguageService lang;
  final ValueChanged<String> onSelect;

  const _ClassPicker({
    required this.classes,
    required this.selected,
    required this.lang,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final items = classes.isEmpty ? const ['ALL'] : classes;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final c in items)
          ChoicePill(
            label: c == 'ALL' ? lang.tr('Any class', 'যেকোনো শ্রেণি') : c,
            icon: c == 'ALL' ? Icons.auto_awesome_rounded : null,
            selected: c == selected,
            onTap: () => onSelect(c),
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Live search banner
// ─────────────────────────────────────────────────────────────────────────────

class _LiveSearchBanner extends StatelessWidget {
  final MonitorService monitor;
  final LanguageService lang;
  const _LiveSearchBanner({required this.monitor, required this.lang});

  @override
  Widget build(BuildContext context) {
    final dark = isDarkOf(context);
    final scheduled = monitor.isScheduled;
    final tone = scheduled ? AppColors.indigo : AppColors.primary;
    return AppCard(
      radius: Radii.lg,
      borderColor: tone.withValues(alpha: 0.45),
      onTap: () => AppShell.goTo(context, AppShell.tabMonitor),
      padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
      child: Row(
        children: [
          LiveDot(color: tone),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  lang.tr(
                    scheduled ? 'Search scheduled' : 'Watching seats',
                    scheduled ? 'অনুসন্ধান নির্ধারিত' : 'আসন খোঁজা হচ্ছে',
                  ),
                  style: TextStyle(
                    color: AppColors.textPrimary(dark),
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${monitor.fromCity} → ${monitor.toCity} · ${monitor.targetTrain ?? lang.tr("All trains", "সকল ট্রেন")}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textMuted(dark),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(Radii.pill),
            ),
            child: Text(
              lang.tr('View', 'দেখুন'),
              style: TextStyle(
                color: dark ? tone : Color.lerp(tone, Colors.black, 0.25),
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
