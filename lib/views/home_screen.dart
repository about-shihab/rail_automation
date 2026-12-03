import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../design/components.dart';
import '../design/train_art.dart';
import '../services/credit_service.dart';
import '../services/firebase_user_service.dart';
import '../services/language_service.dart';
import '../services/monitor_service.dart';
import '../services/route_memory.dart';
import '../services/theme_service.dart';
import '../utils/app_theme.dart';
import 'app_shell.dart';
import 'recharge_credit_dialog.dart';

/// Home tab — "the platform".
///
/// A living railway panorama with a train rolling through it, a split-flap
/// departure board that reports the live seat watch, ticket-stub shortcuts
/// and the traveller's favourite, recent and popular routes.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _memory = RouteMemory.instance;

  @override
  void initState() {
    super.initState();
    if (!_memory.loaded) _memory.load();
  }

  void _openPlanner([RailRoute? route]) {
    if (route != null) _memory.prefill(route);
    AppShell.tab.value = AppShell.tabSearch;
  }

  String _greeting(LanguageService lang) {
    final h = DateTime.now().hour;
    if (h < 5) return lang.tr('Good night', 'শুভ রাত্রি');
    if (h < 12) return lang.tr('Good morning', 'শুভ সকাল');
    if (h < 17) return lang.tr('Good afternoon', 'শুভ অপরাহ্ন');
    return lang.tr('Good evening', 'শুভ সন্ধ্যা');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = isDarkOf(context);
    final lang = context.watch<LanguageService>();
    final credit = context.watch<CreditService>();
    final monitor = context.watch<MonitorService>();
    final theme = context.watch<ThemeService>();
    final top = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg(isDark),
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: CustomScrollView(
          physics: railScrollPhysics(context),
          paintOrder: SliverPaintOrder.lastIsTop,
          slivers: [
            SliverToBoxAdapter(
              child: RailwayScene(
                height: top + 300,
                radius: Radii.xxl,
                coaches: 4,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, top + 10, 12, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const AppBrandIcon(size: 38),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'Rail Pro',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.4,
                                shadows: [
                                  Shadow(color: Colors.black38, blurRadius: 8),
                                ],
                              ),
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
                            onTap: theme.toggleTheme,
                          ),
                          NavAction(
                            icon: Icons.person_rounded,
                            tooltip: lang.tr('Profile', 'প্রোফাইল'),
                            onTap: () => AppShell.tab.value = AppShell.tabMore,
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      Text(
                        _greeting(lang),
                        style: TextStyle(
                          color: const Color(0xFFFDE68A).withValues(alpha: .95),
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          shadows: const [
                            Shadow(color: Colors.black45, blurRadius: 8),
                          ],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        lang.tr(
                          'All aboard —\nyour seat is on the way',
                          'উঠে পড়ুন —\nআপনার আসন আসছে',
                        ),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 27,
                          height: 1.12,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.7,
                          shadows: [
                            Shadow(color: Colors.black45, blurRadius: 14),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
              sliver: SliverList.list(
                children: [
                  Transform.translate(
                    offset: const Offset(0, -28),
                    child: _DepartureBoard(
                      monitor: monitor,
                      lang: lang,
                      onPlan: () => _openPlanner(),
                      onLive: () => AppShell.tab.value = AppShell.tabMonitor,
                    ),
                  ),
                  _QuickStubs(
                    lang: lang,
                    credits: credit.credits,
                    isLive: monitor.isMonitoring,
                    onPlan: () => _openPlanner(),
                    onLive: () => AppShell.tab.value = AppShell.tabMonitor,
                    onTickets: () => AppShell.tab.value = AppShell.tabTrips,
                    onTopUp: () => RechargeCreditDialog.show(context),
                  ),
                  ListenableBuilder(
                    listenable: _memory,
                    builder: (context, _) => _RouteShelves(
                      memory: _memory,
                      lang: lang,
                      onOpen: _openPlanner,
                    ),
                  ),
                  _WhyRailPro(lang: lang),
                  if (context.watch<FirebaseUserService>().isBlocked)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: AppCard(
                        borderColor: AppColors.error.withValues(alpha: .5),
                        child: Row(
                          children: [
                            const IconBadge(
                              icon: Icons.block_rounded,
                              color: AppColors.error,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                lang.tr(
                                  'Your account is suspended. Contact support.',
                                  'আপনার অ্যাকাউন্ট স্থগিত। সহায়তায় যোগাযোগ করুন।',
                                ),
                                style: const TextStyle(
                                  color: AppColors.error,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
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
// Departure board
// ─────────────────────────────────────────────────────────────────────────────

class _DepartureBoard extends StatelessWidget {
  final MonitorService monitor;
  final LanguageService lang;
  final VoidCallback onPlan, onLive;

  const _DepartureBoard({
    required this.monitor,
    required this.lang,
    required this.onPlan,
    required this.onLive,
  });

  @override
  Widget build(BuildContext context) {
    final active = monitor.isMonitoring || monitor.dateOfJourney.isNotEmpty;
    final scheduled = monitor.isScheduled;
    final live = monitor.isMonitoring && !scheduled;
    final status = !active
        ? lang.tr('NO ACTIVE WATCH', 'কোনো অনুসন্ধান নেই')
        : scheduled
        ? lang.tr('SCHEDULED', 'নির্ধারিত')
        : live
        ? lang.tr('WATCHING SEATS', 'আসন খোঁজা হচ্ছে')
        : lang.tr('PAUSED', 'স্থগিত');
    final tone = !active
        ? Colors.white54
        : scheduled
        ? const Color(0xFFA5B4FC)
        : live
        ? RailPalette.emerald
        : RailPalette.amber;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.xl),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0B1222), Color(0xFF111C33)],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.departure_board_rounded,
                color: Color(0xFFFDE68A),
                size: 16,
              ),
              const SizedBox(width: 6),
              Text(
                lang.tr('DEPARTURE BOARD', 'ডিপারচার বোর্ড'),
                style: const TextStyle(
                  color: Color(0xFFFDE68A),
                  fontSize: 11,
                  letterSpacing: 1.6,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const Spacer(),
              if (live) LiveDot(color: tone, size: 7),
              Text(
                status,
                style: TextStyle(
                  color: tone,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              SplitFlapText(
                active ? stationCode(monitor.fromCity) : 'RAIL',
                size: 22,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  color: Colors.white.withValues(alpha: 0.6),
                ),
              ),
              SplitFlapText(
                active ? stationCode(monitor.toCity) : 'PRO',
                size: 22,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            active
                ? '${monitor.fromCity} → ${monitor.toCity} · ${monitor.dateOfJourney}'
                : lang.tr(
                    'Plan a journey and we will watch every seat for you.',
                    'যাত্রা ঠিক করুন — আমরা প্রতিটি আসনের খোঁজ রাখব।',
                  ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.72),
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
          RouteTrack(progress: live ? null : (active ? 0.5 : 0.0)),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: PrimaryButton(
              height: 48,
              icon: active ? Icons.radar_rounded : Icons.explore_rounded,
              label: active
                  ? lang.tr('Open live tracker', 'লাইভ ট্র্যাকার খুলুন')
                  : lang.tr('Plan a journey', 'যাত্রা পরিকল্পনা'),
              onPressed: active ? onLive : onPlan,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Ticket-stub shortcuts
// ─────────────────────────────────────────────────────────────────────────────

class _QuickStubs extends StatelessWidget {
  final LanguageService lang;
  final int credits;
  final bool isLive;
  final VoidCallback onPlan, onLive, onTickets, onTopUp;

  const _QuickStubs({
    required this.lang,
    required this.credits,
    required this.isLive,
    required this.onPlan,
    required this.onLive,
    required this.onTickets,
    required this.onTopUp,
  });

  @override
  Widget build(BuildContext context) {
    final items = [
      (
        Icons.explore_rounded,
        RailPalette.emerald,
        lang.tr('Plan', 'পরিকল্পনা'),
        lang.tr('Find trains', 'ট্রেন খুঁজুন'),
        onPlan,
      ),
      (
        Icons.radar_rounded,
        RailPalette.indigo,
        lang.tr('Live', 'লাইভ'),
        isLive
            ? lang.tr('Watching now', 'এখন খোঁজা চলছে')
            : lang.tr('Seat watch', 'আসন পর্যবেক্ষণ'),
        onLive,
      ),
      (
        Icons.confirmation_number_rounded,
        RailPalette.sky,
        lang.tr('Tickets', 'টিকেট'),
        lang.tr('Trips & PNRs', 'ট্রিপ ও PNR'),
        onTickets,
      ),
      (
        Icons.bolt_rounded,
        RailPalette.amber,
        lang.tr('Wallet', 'ওয়ালেট'),
        lang.tr('$credits credits', '$credits ক্রেডিট'),
        onTopUp,
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          eyebrow: lang.tr('Booking office', 'টিকেট কাউন্টার'),
          title: lang.tr('Where to start', 'কোথা থেকে শুরু'),
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
        ),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.75,
          children: [
            for (final it in items)
              _TicketStub(
                icon: it.$1,
                color: it.$2,
                title: it.$3,
                subtitle: it.$4,
                onTap: it.$5,
              ),
          ],
        ),
      ],
    );
  }
}

/// A card cut like a railway ticket: semicircle notches and a perforation.
class _TicketStub extends StatefulWidget {
  final IconData icon;
  final Color color;
  final String title, subtitle;
  final VoidCallback onTap;

  const _TicketStub({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  State<_TicketStub> createState() => _TicketStubState();
}

class _TicketStubState extends State<_TicketStub> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final dark = isDarkOf(context);
    return AnimatedScale(
      scale: _down ? 0.96 : 1,
      duration: Motion.of(context, Motion.fast),
      child: PhysicalShape(
        clipper: const _StubClipper(),
        color: AppColors.cardBg(dark),
        elevation: dark ? 0 : 3,
        shadowColor: Colors.black.withValues(alpha: 0.25),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: () {
              HapticFeedback.lightImpact();
              widget.onTap();
            },
            onHighlightChanged: (v) => setState(() => _down = v),
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: 5,
                  child: ColoredBox(color: widget.color),
                ),
                Positioned(
                  right: 50,
                  top: 10,
                  bottom: 10,
                  child: CustomPaint(
                    size: const Size(1, double.infinity),
                    painter: _PerforationPainter(
                      color: AppColors.cardBorder(dark),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.2,
                                color: AppColors.textPrimary(dark),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textMuted(dark),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      IconBadge(
                        icon: widget.icon,
                        color: widget.color,
                        size: 36,
                        filled: true,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StubClipper extends CustomClipper<Path> {
  const _StubClipper();

  @override
  Path getClip(Size s) {
    const r = 18.0, notch = 8.0;
    final notchX = s.width - 50;
    final path = Path()
      ..moveTo(r, 0)
      ..lineTo(notchX - notch, 0)
      ..arcToPoint(
        Offset(notchX + notch, 0),
        radius: const Radius.circular(notch),
        clockwise: false,
      )
      ..lineTo(s.width - r, 0)
      ..quadraticBezierTo(s.width, 0, s.width, r)
      ..lineTo(s.width, s.height - r)
      ..quadraticBezierTo(s.width, s.height, s.width - r, s.height)
      ..lineTo(notchX + notch, s.height)
      ..arcToPoint(
        Offset(notchX - notch, s.height),
        radius: const Radius.circular(notch),
        clockwise: false,
      )
      ..lineTo(r, s.height)
      ..quadraticBezierTo(0, s.height, 0, s.height - r)
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(_StubClipper old) => false;
}

class _PerforationPainter extends CustomPainter {
  final Color color;
  _PerforationPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color;
    for (double y = 0; y < size.height; y += 6) {
      canvas.drawCircle(Offset(0, y), 1.2, p);
    }
  }

  @override
  bool shouldRepaint(_PerforationPainter old) => old.color != color;
}

// ─────────────────────────────────────────────────────────────────────────────
// Routes
// ─────────────────────────────────────────────────────────────────────────────

class _RouteShelves extends StatelessWidget {
  final RouteMemory memory;
  final LanguageService lang;
  final ValueChanged<RailRoute> onOpen;

  const _RouteShelves({
    required this.memory,
    required this.lang,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final fav = memory.favourites;
    final recent = memory.recent.where((r) => !fav.contains(r)).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (fav.isNotEmpty) ...[
          SectionHeader(
            eyebrow: lang.tr('Saved', 'সংরক্ষিত'),
            title: lang.tr('Favourite routes', 'প্রিয় রুট'),
          ),
          for (final r in fav)
            _RouteRow(route: r, memory: memory, lang: lang, onOpen: onOpen),
        ],
        if (recent.isNotEmpty) ...[
          SectionHeader(
            eyebrow: lang.tr('Jump back in', 'আবার যান'),
            title: lang.tr('Recent routes', 'সাম্প্রতিক রুট'),
            trailing: TextButton(
              onPressed: memory.clearRecent,
              child: Text(lang.tr('Clear', 'মুছুন')),
            ),
          ),
          for (final r in recent.take(4))
            _RouteRow(route: r, memory: memory, lang: lang, onOpen: onOpen),
        ],
        SectionHeader(
          eyebrow: lang.tr('Popular corridors', 'জনপ্রিয় রুট'),
          title: lang.tr('Where Bangladesh travels', 'সবাই যেখানে যায়'),
        ),
        SizedBox(
          height: 96,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: RouteMemory.popular.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final r = RouteMemory.popular[i];
              return _PopularCard(route: r, index: i, onTap: () => onOpen(r));
            },
          ),
        ),
      ],
    );
  }
}

class _RouteRow extends StatelessWidget {
  final RailRoute route;
  final RouteMemory memory;
  final LanguageService lang;
  final ValueChanged<RailRoute> onOpen;

  const _RouteRow({
    required this.route,
    required this.memory,
    required this.lang,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final dark = isDarkOf(context);
    final fav = memory.isFavourite(route);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
        onTap: () => onOpen(route),
        child: Row(
          children: [
            Column(
              children: [
                const Icon(
                  Icons.trip_origin_rounded,
                  size: 12,
                  color: RailPalette.emerald,
                ),
                Container(
                  width: 2,
                  height: 14,
                  color: AppColors.cardBorder(dark),
                ),
                const Icon(
                  Icons.location_on_rounded,
                  size: 14,
                  color: RailPalette.rose,
                ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    route.from,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                      color: AppColors.textPrimary(dark),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    route.to,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                      color: AppColors.textSecondary(dark),
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: lang.tr('Return journey', 'ফিরতি যাত্রা'),
              icon: Icon(
                Icons.swap_horiz_rounded,
                color: AppColors.textMuted(dark),
              ),
              onPressed: () => onOpen(route.reversed),
            ),
            IconButton(
              tooltip: fav
                  ? lang.tr('Remove favourite', 'প্রিয় থেকে সরান')
                  : lang.tr('Save as favourite', 'প্রিয় হিসেবে রাখুন'),
              icon: AnimatedSwitcher(
                duration: Motion.of(context, Motion.base),
                transitionBuilder: (c, a) =>
                    ScaleTransition(scale: a, child: c),
                child: Icon(
                  fav ? Icons.star_rounded : Icons.star_outline_rounded,
                  key: ValueKey(fav),
                  color: fav ? RailPalette.amber : AppColors.textMuted(dark),
                ),
              ),
              onPressed: () {
                HapticFeedback.selectionClick();
                memory.toggleFavourite(route);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _PopularCard extends StatelessWidget {
  final RailRoute route;
  final int index;
  final VoidCallback onTap;

  const _PopularCard({
    required this.route,
    required this.index,
    required this.onTap,
  });

  static const _tints = [
    [Color(0xFF065F46), Color(0xFF0E7490)],
    [Color(0xFF9A3412), Color(0xFFDB2777)],
    [Color(0xFF14532D), Color(0xFF4D7C0F)],
    [Color(0xFF312E81), Color(0xFF7C3AED)],
    [Color(0xFF0C4A6E), Color(0xFF0369A1)],
    [Color(0xFF7C2D12), Color(0xFFB45309)],
  ];

  @override
  Widget build(BuildContext context) {
    final tint = _tints[index % _tints.length];
    return Material(
      borderRadius: BorderRadius.circular(Radii.lg),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        width: 150,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: tint,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              Positioned(
                right: -10,
                bottom: -6,
                child: Icon(
                  Icons.train_rounded,
                  size: 64,
                  color: Colors.white.withValues(alpha: 0.12),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${stationCode(route.from)} → ${stationCode(route.to)}',
                      style: const TextStyle(
                        color: Color(0xFFFDE68A),
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      route.to,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 17,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ],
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
// Why Rail Pro
// ─────────────────────────────────────────────────────────────────────────────

class _WhyRailPro extends StatelessWidget {
  final LanguageService lang;
  const _WhyRailPro({required this.lang});

  @override
  Widget build(BuildContext context) {
    final dark = isDarkOf(context);
    final items = [
      (
        Icons.radar_rounded,
        RailPalette.emerald,
        lang.tr('Round-the-clock watch', 'সার্বক্ষণিক নজর'),
        lang.tr(
          'Released and newly added seats are caught the moment they appear.',
          'ফেরত বা নতুন আসন আসামাত্র ধরা পড়ে।',
        ),
      ),
      (
        Icons.campaign_rounded,
        RailPalette.indigo,
        lang.tr('Whistle & voice alert', 'হুইসেল ও কণ্ঠ সতর্কতা'),
        lang.tr(
          'A train whistle and a Bangla voice tell you seats were found.',
          'ট্রেনের হুইসেল ও বাংলা কণ্ঠে জানিয়ে দেয়।',
        ),
      ),
      (
        Icons.bolt_rounded,
        RailPalette.amber,
        lang.tr('Auto-book up to 4 seats', 'সর্বোচ্চ ৪টি আসন অটো-বুক'),
        lang.tr(
          'Reserve automatically, then pay on the official portal.',
          'স্বয়ংক্রিয় রিজার্ভ, তারপর অফিসিয়াল পোর্টালে পেমেন্ট।',
        ),
      ),
      (
        Icons.alt_route_rounded,
        RailPalette.sky,
        lang.tr('Split-route rescue', 'বিকল্প রুট'),
        lang.tr(
          'Sold out? We check two-leg journeys through stops in between.',
          'আসন শেষ? মাঝের স্টেশন হয়ে দুই ধাপের যাত্রা খুঁজি।',
        ),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          eyebrow: lang.tr('On board', 'যাত্রাপথে'),
          title: lang.tr('What Rail Pro does', 'রেল প্রো যা করে'),
        ),
        SizedBox(
          height: 150,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              final it = items[i];
              return SizedBox(
                width: 220,
                child: AppCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      IconBadge(icon: it.$1, color: it.$2, size: 38),
                      const SizedBox(height: 10),
                      Text(
                        it.$3,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: AppColors.textPrimary(dark),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Expanded(
                        child: Text(
                          it.$4,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.35,
                            color: AppColors.textMuted(dark),
                          ),
                        ),
                      ),
                    ],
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
