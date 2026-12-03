import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../design/components.dart';
import '../models/auth_session.dart';
import '../services/app_config.dart';
import '../services/app_update_service.dart';
import '../services/booking_service.dart';
import '../services/credit_service.dart';
import '../services/firebase_user_service.dart';
import '../services/language_service.dart';
import '../services/monitor_service.dart';
import '../services/notification_service.dart';
import '../services/secure_store.dart';
import '../services/theme_service.dart';
import '../services/web_session_service.dart';
import '../utils/app_theme.dart';
import '../widgets/app_update_dialog.dart';
import 'admin_screen.dart';
import 'recharge_credit_dialog.dart';
import 'webview_login_screen.dart';

/// Profile tab: identity card, credit wallet, preferences, support and
/// account actions — grouped like native settings on both platforms.
class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  static const _defaultDev = 'Abdulla Al Mamun';

  Future<void> _logout(BuildContext context) async {
    final lang = context.read<LanguageService>();
    final confirmed = await showRailConfirm(
      context,
      title: lang.tr('Sign Out?', 'লগআউট করতে চান?'),
      message: lang.tr(
        'Are you sure you want to sign out of your Railway account?',
        'আপনি কি নিশ্চিত যে আপনার বাংলাদেশ রেলওয়ে অ্যাকাউন্ট থেকে লগআউট করতে চান?',
      ),
      confirmLabel: lang.tr('Sign Out', 'লগআউট'),
      cancelLabel: lang.tr('Cancel', 'বাতিল'),
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;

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
    if (context.mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => const WebviewLoginScreen(clearSession: true),
        ),
        (_) => false,
      );
    }
  }

  void _showLanguageSheet(BuildContext context, LanguageService lang) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (ctx) {
        Widget option(String label, String sub, AppLanguage value) {
          final selected = (value == AppLanguage.bn) == lang.isBangla;
          return SettingsTile(
            icon: value == AppLanguage.bn
                ? Icons.translate_rounded
                : Icons.language_rounded,
            title: label,
            subtitle: sub,
            trailing: selected
                ? Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.brandOn(isDarkOf(ctx)),
                  )
                : const SizedBox(width: 24),
            onTap: () {
              lang.setLanguage(value);
              Navigator.pop(ctx);
            },
          );
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SheetHeader(
                title: lang.tr('Select Language', 'ভাষা নির্বাচন করুন'),
              ),
              SettingsGroup(
                children: [
                  option('English', 'English', AppLanguage.en),
                  option('বাংলা (Bangla)', 'Bengali', AppLanguage.bn),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openFacebook(BuildContext context, LanguageService lang) async {
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse('https://www.facebook.com/railpro'),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
    if (!opened && context.mounted) {
      showRailToast(
        context,
        lang.tr(
          'Could not open Facebook. Please try again.',
          'Facebook খোলা যায়নি। আবার চেষ্টা করুন।',
        ),
        icon: Icons.link_off_rounded,
      );
    }
  }

  Future<void> _checkUpdates(BuildContext context, LanguageService lang) async {
    final updates = AppUpdateService.instance;
    await updates.refresh(force: true);
    if (!context.mounted) return;
    if (updates.hasUpdate || updates.required) {
      AppUpdateDialog.show(context, force: updates.required);
    } else {
      showRailToast(
        context,
        lang.tr(
          'You are using the latest version.',
          'আপনি সর্বশেষ সংস্করণ ব্যবহার করছেন।',
        ),
        icon: Icons.verified_rounded,
        duration: const Duration(seconds: 2),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = isDarkOf(context);
    final theme = context.watch<ThemeService>();
    final credit = context.watch<CreditService>();
    final lang = context.watch<LanguageService>();
    final fbUser = context.watch<FirebaseUserService>();
    final top = MediaQuery.paddingOf(context).top;
    final userPhone =
        FirebaseUserService().currentPhone ??
        (lang.isBangla ? 'রেলওয়ে ব্যবহারকারী' : 'Railway User');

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
              child: AuroraHeader(
                height: top + 180,
                radius: Radii.xxl,
                compact: true,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    Space.gutter,
                    top + 14,
                    Space.gutter,
                    0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        lang.tr('Profile', 'প্রোফাইল'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                        ),
                      ),
                      const SizedBox(height: 18),
                      _IdentityRow(
                        phone: userPhone,
                        isAdmin: fbUser.isAdmin,
                        lang: lang,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
              sliver: SliverList.list(
                children: [
                  Transform.translate(
                    offset: const Offset(0, -26),
                    child: _WalletCard(
                      credits: credit.credits,
                      lang: lang,
                      onTap: () => RechargeCreditDialog.show(context),
                    ),
                  ),
                  if (fbUser.isBlocked)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: _SuspendedNotice(lang: lang),
                    ),
                  if (fbUser.isAdmin)
                    SettingsGroup(
                      title: lang.tr('Administration', 'প্রশাসন'),
                      children: [
                        SettingsTile(
                          icon: Icons.admin_panel_settings_rounded,
                          iconColor: AppColors.indigo,
                          title: lang.tr('Admin', 'অ্যাডমিন'),
                          subtitle: lang.tr(
                            'Users, credits, notifications & app configuration',
                            'ইউজার, ক্রেডিট, নোটিফিকেশন ও অ্যাপ কনফিগারেশন',
                          ),
                          trailing: const AdminPendingBadge(),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const AdminScreen(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  SettingsGroup(
                    title: lang.tr('Preferences', 'পছন্দসমূহ'),
                    children: [
                      SettingsTile(
                        icon: Icons.dark_mode_rounded,
                        iconColor: AppColors.indigo,
                        title: lang.tr('Dark mode', 'ডার্ক মোড'),
                        trailing: RailSwitch(
                          value: theme.isDarkMode,
                          onChanged: (_) => theme.toggleTheme(),
                        ),
                      ),
                      SettingsTile(
                        icon: Icons.translate_rounded,
                        iconColor: AppColors.info,
                        title: lang.tr('Language', 'ভাষা'),
                        subtitle: lang.isBangla ? 'বাংলা' : 'English',
                        onTap: () => _showLanguageSheet(context, lang),
                      ),
                    ],
                  ),
                  SettingsGroup(
                    title: lang.tr('Account', 'অ্যাকাউন্ট'),
                    children: [
                      SettingsTile(
                        icon: Icons.login_rounded,
                        title: lang.tr('Railway login', 'আবার রেলওয়ে লগইন'),
                        subtitle: lang.tr(
                          'Sign in again to renew your Railway session',
                          'রেলওয়ে সেশন নবায়ন করতে আবার লগইন করুন',
                        ),
                        onTap: () =>
                            NotificationService().openBooking('rail://login'),
                      ),
                      ListenableBuilder(
                        listenable: AppUpdateService.instance,
                        builder: (context, _) {
                          final updates = AppUpdateService.instance;
                          final installed = updates.installedVersion.isNotEmpty
                              ? updates.installedVersion
                              : '1.0.0';
                          return SettingsTile(
                            icon: Icons.system_update_rounded,
                            iconColor: AppColors.accent,
                            title: lang.tr(
                              'Check for updates',
                              'আপডেট চেক করুন',
                            ),
                            subtitle: updates.hasUpdate
                                ? lang.tr(
                                    'New version v${updates.policy?.version} is available',
                                    'নতুন সংস্করণ v${updates.policy?.version} পাওয়া গেছে',
                                  )
                                : lang.tr(
                                    'App is up to date (v$installed)',
                                    'অ্যাপটি আপডেট রয়েছে (v$installed)',
                                  ),
                            trailing: updates.hasUpdate
                                ? StatusBadge(
                                    label: lang.tr('UPDATE', 'আপডেট'),
                                    color: AppColors.primary,
                                  )
                                : null,
                            onTap: () => _checkUpdates(context, lang),
                          );
                        },
                      ),
                      SettingsTile(
                        icon: Icons.logout_rounded,
                        title: lang.tr('Sign Out', 'লগআউট'),
                        subtitle: lang.tr(
                          'Switch or disconnect Railway account',
                          'রেলওয়ে অ্যাকাউন্ট পরিবর্তন বা সংযোগ বিচ্ছিন্ন করুন',
                        ),
                        destructive: true,
                        onTap: () => _logout(context),
                      ),
                    ],
                  ),
                  SettingsGroup(
                    title: lang.tr('Community & about', 'কমিউনিটি ও তথ্য'),
                    children: [
                      SettingsTile(
                        icon: Icons.facebook_rounded,
                        iconColor: const Color(0xFF1877F2),
                        title: lang.tr(
                          'Follow us on Facebook',
                          'Facebook-এ আমাদের অনুসরণ করুন',
                        ),
                        subtitle: 'facebook.com/railpro',
                        onTap: () => _openFacebook(context, lang),
                      ),
                      _DeveloperTile(lang: lang),
                      _DisclaimerTile(lang: lang),
                    ],
                  ),
                  const SizedBox(height: 28),
                  _Footer(lang: lang),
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

class _IdentityRow extends StatelessWidget {
  final String phone;
  final bool isAdmin;
  final LanguageService lang;
  const _IdentityRow({
    required this.phone,
    required this.isAdmin,
    required this.lang,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 60,
          height: 60,
          padding: const EdgeInsets.all(2.5),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: RailGradients.signal,
          ),
          child: Container(
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFF0B1A2C),
            ),
            child: const Icon(
              Icons.person_rounded,
              color: Colors.white,
              size: 30,
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                phone,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const LiveDot(color: AppColors.primary, size: 7),
                  const SizedBox(width: 2),
                  Flexible(
                    child: Text(
                      lang.tr('Active Railway Session', 'সক্রিয় রেলওয়ে সেশন'),
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (isAdmin) ...[
                    const SizedBox(width: 8),
                    const StatusBadge(label: 'ADMIN', color: AppColors.gold),
                  ],
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _WalletCard extends StatelessWidget {
  final int credits;
  final LanguageService lang;
  final VoidCallback onTap;
  const _WalletCard({
    required this.credits,
    required this.lang,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final zero = credits <= 0;
    return AppCard(
      radius: Radii.xl,
      onTap: onTap,
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF0F2A3D), Color(0xFF13294B), Color(0xFF2A1F5C)],
      ),
      borderColor: Colors.white.withValues(alpha: 0.1),
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              gradient: RailGradients.gold,
              borderRadius: BorderRadius.circular(16),
              boxShadow: Shadows.glow(AppColors.gold, strength: .4),
            ),
            child: const Icon(
              Icons.bolt_rounded,
              color: Colors.white,
              size: 30,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  zero
                      ? lang.tr('Credits: 0', 'ক্রেডিট: ০')
                      : lang.tr('Credits', 'ক্রেডিট'),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.75),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  zero
                      ? lang.tr('Top up to start', 'শুরু করতে রিচার্জ করুন')
                      : '$credits',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: zero ? 17 : 28,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  zero
                      ? lang.tr(
                          'Recharge required to book tickets · Tap to Buy Credit',
                          'টিকেট কাটতে ক্রেডিট প্রয়োজন · রিচার্জ করতে ট্যাপ করুন',
                        )
                      : lang.tr(
                          '$credits available · Tap to recharge',
                          '$credits ক্রেডিট উপলব্ধ · রিচার্জ করতে ট্যাপ করুন',
                        ),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.6),
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              gradient: zero ? RailGradients.gold : null,
              color: zero ? null : Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(Radii.pill),
            ),
            child: Text(
              zero
                  ? lang.tr('Buy Credit', 'ক্রেডিট কিনুন')
                  : lang.tr('Top up', 'রিচার্জ'),
              style: const TextStyle(
                color: Colors.white,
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

class _SuspendedNotice extends StatelessWidget {
  final LanguageService lang;
  const _SuspendedNotice({required this.lang});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      borderColor: AppColors.error.withValues(alpha: 0.5),
      child: Row(
        children: [
          const IconBadge(icon: Icons.block_rounded, color: AppColors.error),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  lang.tr('Account Suspended', 'অ্যাকাউন্ট স্থগিত করা হয়েছে'),
                  style: const TextStyle(
                    color: AppColors.error,
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  lang.tr(
                    'Your account has been suspended by an administrator. Please contact support.',
                    'আপনার অ্যাকাউন্টটি স্থগিত করা হয়েছে। সহায়তার জন্য প্রশাসকের সাথে যোগাযোগ করুন।',
                  ),
                  style: TextStyle(
                    color: AppColors.textMuted(isDarkOf(context)),
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Collapsible developer contact row.
class _DeveloperTile extends StatefulWidget {
  final LanguageService lang;
  const _DeveloperTile({required this.lang});

  @override
  State<_DeveloperTile> createState() => _DeveloperTileState();
}

class _DeveloperTileState extends State<_DeveloperTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final lang = widget.lang;
    final dark = isDarkOf(context);
    return ListenableBuilder(
      listenable: AppConfig.instance,
      builder: (context, _) {
        final email = AppConfig.instance.rechargeContactEmail;
        final devName = AppConfig.instance.developerName;
        final isDefault = devName == ProfileTab._defaultDev;
        final localName = isDefault && lang.isBangla
            ? 'আবদুল্লাহ আল মামুন'
            : devName;
        return Column(
          children: [
            SettingsTile(
              icon: Icons.code_rounded,
              iconColor: RailPalette.violet,
              title: lang.tr('Developer Information', 'ডেভেলপার তথ্য'),
              subtitle: _expanded
                  ? lang.tr('Tap to collapse', 'সংক্ষেপ করতে ট্যাপ করুন')
                  : '$localName · ${lang.tr('Tap to expand', 'বিস্তারিত দেখতে ট্যাপ করুন')}',
              trailing: AnimatedRotation(
                turns: _expanded ? 0.5 : 0,
                duration: Motion.of(context, Motion.base),
                child: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: AppColors.textMuted(dark),
                ),
              ),
              onTap: () => setState(() => _expanded = !_expanded),
            ),
            AnimatedSize(
              duration: Motion.of(context, Motion.base),
              curve: Motion.curve,
              alignment: Alignment.topCenter,
              child: !_expanded
                  ? const SizedBox(width: double.infinity)
                  : Container(
                      width: double.infinity,
                      margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.inputFill(dark),
                        borderRadius: BorderRadius.circular(Radii.md),
                        border: Border.all(color: AppColors.cardBorder(dark)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            localName,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: AppColors.textPrimary(dark),
                            ),
                          ),
                          Text(
                            lang.tr(
                              'Lead Developer & Creator',
                              'প্রধান ডেভেলপার এবং নির্মাতা',
                            ),
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textMuted(dark),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Material(
                            color: AppColors.cardBg(dark),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(Radii.sm),
                              side: BorderSide(
                                color: AppColors.cardBorder(dark),
                              ),
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(Radii.sm),
                              onTap: () {
                                Clipboard.setData(ClipboardData(text: email));
                                HapticFeedback.lightImpact();
                                showRailToast(
                                  context,
                                  lang.tr(
                                    'Email copied to clipboard',
                                    'ইমেইল ক্লিপবোর্ডে কপি করা হয়েছে',
                                  ),
                                  icon: Icons.check_circle_rounded,
                                  color: AppColors.primaryDark,
                                  duration: const Duration(seconds: 2),
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.email_outlined,
                                      size: 18,
                                      color: AppColors.brandOn(dark),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            email,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.textPrimary(
                                                dark,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            lang.tr(
                                              'Tap to copy contact email',
                                              'ইমেইল কপি করতে ট্যাপ করুন',
                                            ),
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: AppColors.textMuted(dark),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      Icons.copy_rounded,
                                      size: 16,
                                      color: AppColors.brandOn(dark),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _DisclaimerTile extends StatefulWidget {
  final LanguageService lang;
  const _DisclaimerTile({required this.lang});

  @override
  State<_DisclaimerTile> createState() => _DisclaimerTileState();
}

class _DisclaimerTileState extends State<_DisclaimerTile> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final lang = widget.lang;
    final dark = isDarkOf(context);
    return Column(
      children: [
        SettingsTile(
          icon: Icons.info_outline_rounded,
          iconColor: AppColors.textMuted(dark),
          title: lang.tr('Disclaimer', 'দায়মুক্তি'),
          trailing: AnimatedRotation(
            turns: _open ? 0.5 : 0,
            duration: Motion.of(context, Motion.base),
            child: Icon(
              Icons.keyboard_arrow_down_rounded,
              color: AppColors.textMuted(dark),
            ),
          ),
          onTap: () => setState(() => _open = !_open),
        ),
        AnimatedSize(
          duration: Motion.of(context, Motion.base),
          curve: Motion.curve,
          alignment: Alignment.topCenter,
          child: !_open
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(68, 0, 18, 16),
                  child: Text(
                    lang.tr(
                      'Rail Pro is an independent automation and ticket assistant. It is not affiliated with Bangladesh Railway (BR) or Shohoz. Reservations and payments are handled by the official Railway portal.',
                      'রেল প্রো একটি স্বাধীন টিকেট সহায়ক। এটি বাংলাদেশ রেলওয়ে বা সহজের অনুমোদিত অ্যাপ নয়। বুকিং ও পেমেন্ট সরকারি রেলওয়ে পোর্টালে সম্পন্ন হয়।',
                    ),
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.5,
                      color: AppColors.textMuted(dark),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

class _Footer extends StatelessWidget {
  final LanguageService lang;
  const _Footer({required this.lang});

  @override
  Widget build(BuildContext context) {
    final dark = isDarkOf(context);
    return ListenableBuilder(
      listenable: AppConfig.instance,
      builder: (context, _) {
        final devName = AppConfig.instance.developerName.trim();
        final isDefault = devName.isEmpty || devName == ProfileTab._defaultDev;
        final displayName = isDefault ? ProfileTab._defaultDev : devName;
        final localizedDev = (isDefault && lang.isBangla)
            ? 'আবদুল্লাহ আল মামুন'
            : displayName;
        final updates = AppUpdateService.instance;
        final ver = updates.installedVersion.isNotEmpty
            ? updates.installedVersion
            : '1.0.0';
        final bld = updates.installedBuild > 0
            ? ' (${updates.installedBuild})'
            : '';
        return Column(
          children: [
            Opacity(opacity: 0.85, child: const AppBrandIcon(size: 34)),
            const SizedBox(height: 10),
            Text(
              lang.tr(
                'Rail Pro v$ver$bld · Developed by $displayName',
                'রেল প্রো v$ver$bld · প্রস্তুতকারক: $localizedDev',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textMuted(dark),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              lang.tr(
                'Made with care in Bangladesh',
                'বাংলাদেশে যত্ন নিয়ে তৈরি',
              ),
              style: TextStyle(
                fontSize: 11,
                color: AppColors.textMuted(dark).withValues(alpha: 0.7),
              ),
            ),
          ],
        );
      },
    );
  }
}
