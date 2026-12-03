import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design/components.dart';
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
import '../services/theme_service.dart';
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
  static const _recentKey = 'rps_recent_routes';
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
  List<(String, String)> _recent = const [];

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
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollDateIntoView());
  }

  @override
  void dispose() {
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
      final recent = (prefs.getStringList(_recentKey) ?? const [])
          .map((e) => e.split('|'))
          .where((p) => p.length == 2 && p[0].isNotEmpty && p[1].isNotEmpty)
          .map((p) => (p[0], p[1]))
          .toList();
      if (mounted) {
        setState(() {
          if (savedFrom != null && savedFrom.trim().isNotEmpty) {
            _fromCity = savedFrom.trim();
          }
          if (savedTo != null && savedTo.trim().isNotEmpty) {
            _toCity = savedTo.trim();
          }
          _recent = recent;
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

  Future<void> _rememberRoute(String from, String to) async {
    final route = (from.trim(), to.trim());
    final next = [route, ..._recent.where((r) => r != route)].take(4).toList();
    if (mounted) setState(() => _recent = next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        _recentKey,
        next.map((r) => '${r.$1}|${r.$2}').toList(),
      );
    } catch (_) {}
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

  void _useRecent((String, String) r) {
    HapticFeedback.selectionClick();
    setState(() {
      _fromCity = r.$1;
      _toCity = r.$2;
    });
    _saveStationHistory(r.$1, r.$2);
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

  String _greeting(LanguageService lang) {
    final h = DateTime.now().hour;
    if (h < 5) return lang.tr('Good night', 'শুভ রাত্রি');
    if (h < 12) return lang.tr('Good morning', 'শুভ সকাল');
    if (h < 17) return lang.tr('Good afternoon', 'শুভ অপরাহ্ন');
    return lang.tr('Good evening', 'শুভ সন্ধ্যা');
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
            offset: Offset(0, 24 * (1 - t)),
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = isDarkOf(context);
    final themeService = context.watch<ThemeService>();
    final credit = context.watch<CreditService>();
    final monitor = context.watch<MonitorService>();
    final lang = context.watch<LanguageService>();
    final top = MediaQuery.paddingOf(context).top;
    final outside = JourneySchedule.isOutsideWindow(
      DateFormat('dd-MMM-yyyy').format(_date),
    );

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg(isDark),
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: CustomScrollView(
          physics: railScrollPhysics(context),
          // Later slivers paint above the hero so the overlapping card shows.
          paintOrder: SliverPaintOrder.lastIsTop,
          slivers: [
            SliverToBoxAdapter(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  AuroraHeader(
                    height: top + 236,
                    radius: Radii.xxl,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        Space.gutter,
                        top + 10,
                        12,
                        0,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const AppBrandIcon(size: 40),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text(
                                      'Rail Pro',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.3,
                                      ),
                                    ),
                                    Text(
                                      lang.tr(
                                        'Smart Rail Automation',
                                        'স্মার্ট রেল অটোমেশন',
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.white.withValues(
                                          alpha: 0.7,
                                        ),
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              NavCreditPill(
                                credits: credit.credits,
                                onTap: () => RechargeCreditDialog.show(context),
                              ),
                              NavAction(
                                icon: isDark
                                    ? Icons.light_mode_rounded
                                    : Icons.dark_mode_rounded,
                                tooltip: lang.tr('Theme', 'থিম'),
                                onTap: themeService.toggleTheme,
                              ),
                            ],
                          ),
                          const SizedBox(height: 26),
                          _reveal(
                            0,
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _greeting(lang),
                                  style: TextStyle(
                                    color: AppColors.accent.withValues(
                                      alpha: 0.95,
                                    ),
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  lang.tr(
                                    'Where are you\nheading next?',
                                    'আজ কোথায়\nযাত্রা করবেন?',
                                  ),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 30,
                                    height: 1.12,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.8,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
              sliver: SliverList.list(
                children: [
                  Transform.translate(
                    offset: const Offset(0, -34),
                    child: Column(
                      children: [
                        if (monitor.isMonitoring)
                          _reveal(
                            1,
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _LiveSearchBanner(
                                monitor: monitor,
                                lang: lang,
                              ),
                            ),
                          ),
                        _reveal(
                          1,
                          _PlannerCard(
                            fromCity: _fromCity,
                            toCity: _toCity,
                            stations: _stations,
                            lang: lang,
                            onFromChanged: _handleFromChanged,
                            onToChanged: _handleToChanged,
                            onSwap: _swap,
                            dateStrip: _DateStrip(
                              controller: _dateScroll,
                              selected: _date,
                              days: _dateStripDays,
                              today: _today(),
                              lang: lang,
                              onSelect: _setDate,
                              onMore: _pickDate,
                            ),
                            classPicker: _ClassPicker(
                              classes: _classes,
                              selected: _selectedClass,
                              lang: lang,
                              onSelect: (v) =>
                                  setState(() => _selectedClass = v),
                            ),
                            outsideWindow: outside,
                            cta: JourneySearchButton(
                              label: credit.credits <= 0
                                  ? lang.tr('Add credits', 'ক্রেডিট যোগ করুন')
                                  : outside
                                  ? lang.tr(
                                      'Schedule Search',
                                      'অনুসন্ধানের সময়সূচি',
                                    )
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
                                        ? () =>
                                              RechargeCreditDialog.show(context)
                                        : _search),
                            ),
                          ),
                        ),
                        if (_recent.isNotEmpty)
                          _reveal(
                            2,
                            _RecentRoutes(
                              routes: _recent,
                              lang: lang,
                              onTap: _useRecent,
                            ),
                          ),
                        _reveal(3, _HowItWorks(lang: lang)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Planner card
// ─────────────────────────────────────────────────────────────────────────────

class _PlannerCard extends StatelessWidget {
  final String fromCity, toCity;
  final List<String> stations;
  final LanguageService lang;
  final ValueChanged<String> onFromChanged, onToChanged;
  final VoidCallback onSwap;
  final Widget dateStrip, classPicker, cta;
  final bool outsideWindow;

  const _PlannerCard({
    required this.fromCity,
    required this.toCity,
    required this.stations,
    required this.lang,
    required this.onFromChanged,
    required this.onToChanged,
    required this.onSwap,
    required this.dateStrip,
    required this.classPicker,
    required this.cta,
    required this.outsideWindow,
  });

  @override
  Widget build(BuildContext context) {
    final dark = isDarkOf(context);
    return AppCard(
      radius: Radii.xl,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // From / To with a route rail and the swap control.
          Stack(
            alignment: Alignment.centerRight,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 56),
                child: Column(
                  children: [
                    StationAutocomplete(
                      label: lang.tr('From', 'কোথা থেকে'),
                      value: fromCity,
                      otherValue: toCity,
                      icon: Icons.trip_origin_rounded,
                      stations: stations,
                      onSelected: onFromChanged,
                    ),
                    const SizedBox(height: 10),
                    StationAutocomplete(
                      label: lang.tr('To', 'কোথায় যাবেন'),
                      value: toCity,
                      otherValue: fromCity,
                      icon: Icons.location_on_rounded,
                      stations: stations,
                      onSelected: onToChanged,
                    ),
                  ],
                ),
              ),
              _SwapButton(
                onTap: onSwap,
                turnKey: '$fromCity/$toCity',
                tooltip: lang.tr('Swap stations', 'স্টেশন অদলবদল'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _Label(
            icon: Icons.calendar_today_rounded,
            text: lang.tr('Journey date', 'যাত্রার তারিখ'),
          ),
          const SizedBox(height: 10),
          dateStrip,
          if (outsideWindow) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.indigo.withValues(alpha: dark ? 0.18 : 0.08),
                borderRadius: BorderRadius.circular(Radii.sm),
                border: Border.all(
                  color: AppColors.indigo.withValues(alpha: 0.3),
                ),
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
            ),
          ],
          const SizedBox(height: 20),
          _Label(
            icon: Icons.airline_seat_recline_extra_rounded,
            text: lang.tr('Class', 'শ্রেণি'),
          ),
          const SizedBox(height: 10),
          classPicker,
          const SizedBox(height: 20),
          cta,
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Label({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final dark = isDarkOf(context);
    return Row(
      children: [
        Icon(icon, size: 15, color: AppColors.brandOn(dark)),
        const SizedBox(width: 6),
        Text(
          text,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.2,
            color: AppColors.textSecondary(dark),
          ),
        ),
      ],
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

// ─────────────────────────────────────────────────────────────────────────────
// Recent routes
// ─────────────────────────────────────────────────────────────────────────────

class _RecentRoutes extends StatelessWidget {
  final List<(String, String)> routes;
  final LanguageService lang;
  final ValueChanged<(String, String)> onTap;

  const _RecentRoutes({
    required this.routes,
    required this.lang,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dark = isDarkOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          eyebrow: lang.tr('Quick pick', 'দ্রুত নির্বাচন'),
          title: lang.tr('Recent routes', 'সাম্প্রতিক রুট'),
        ),
        SizedBox(
          height: 64,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: routes.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final r = routes[i];
              return Material(
                color: AppColors.cardBg(dark),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(Radii.md),
                  side: BorderSide(color: AppColors.cardBorder(dark)),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(Radii.md),
                  onTap: () => onTap(r),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: [
                        const IconBadge(icon: Icons.history_rounded, size: 34),
                        const SizedBox(width: 10),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              r.$1,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary(dark),
                              ),
                            ),
                            Row(
                              children: [
                                Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 12,
                                  color: AppColors.brandOn(dark),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  r.$2,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textMuted(dark),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// How it works
// ─────────────────────────────────────────────────────────────────────────────

class _HowItWorks extends StatelessWidget {
  final LanguageService lang;
  const _HowItWorks({required this.lang});

  @override
  Widget build(BuildContext context) {
    final steps = [
      (
        Icons.radar_rounded,
        AppColors.primary,
        lang.tr('We watch for seats', 'আমরা আসন খুঁজি'),
        lang.tr(
          'Pick trains and a class — Rail Pro keeps checking for released or new seats.',
          'ট্রেন ও শ্রেণি বাছুন — রেল প্রো ফেরত বা নতুন আসনের খোঁজ রাখে।',
        ),
      ),
      (
        Icons.notifications_active_rounded,
        AppColors.indigo,
        lang.tr('Instant alert', 'সাথে সাথে জানানো'),
        lang.tr(
          'A whistle and voice alert the moment seats appear.',
          'আসন পাওয়া মাত্র হুইসেল ও কণ্ঠে জানিয়ে দেয়।',
        ),
      ),
      (
        Icons.bolt_rounded,
        AppColors.gold,
        lang.tr('Auto-book', 'স্বয়ংক্রিয় বুকিং'),
        lang.tr(
          'Optionally reserve up to four seats, then pay on the official portal.',
          'চাইলে সর্বোচ্চ চারটি আসন রিজার্ভ করে, পরে অফিসিয়াল পোর্টালে পেমেন্ট।',
        ),
      ),
    ];
    final dark = isDarkOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          eyebrow: lang.tr('How it works', 'কীভাবে কাজ করে'),
          title: lang.tr('Seats, on autopilot', 'স্বয়ংক্রিয় আসন সন্ধান'),
        ),
        for (final s in steps)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AppCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconBadge(icon: s.$1, color: s.$2, size: 42),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.$3,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary(dark),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          s.$4,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.4,
                            color: AppColors.textMuted(dark),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
