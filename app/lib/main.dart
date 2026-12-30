// app/lib/main.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/app_navigation.dart';
import 'core/services/analytics_service.dart';
import 'core/services/app_version.dart';
import 'core/services/reload/reload.dart';
import 'core/services/app_links.dart';
import 'core/services/loyalty_service.dart';
import 'core/services/my_stores_service.dart';
import 'core/services/catalog_service.dart';
import 'core/services/household_service.dart';
import 'core/services/observed_price_service.dart';
import 'core/services/known_price_service.dart';
import 'core/services/price_loader.dart';
import 'core/services/offer_import_service.dart';
import 'core/services/preferences_storage.dart';
import 'core/services/supabase_service.dart';
import 'core/services/telemetry.dart';
import 'features/account/account_screen.dart';
import 'features/account/auth_flow.dart';
import 'features/account/username_prompt.dart';
import 'features/expenses/expenses_screen.dart';
import 'features/my_apps/balance_scan_flow.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/profile/consent_prompt.dart';
import 'features/profile/profile_screen.dart';
import 'features/shopping_list/shopping_list_screen.dart';
import 'features/stores_map/stores_screen.dart';
import 'features/wallet/import_offers_screen.dart';
import 'features/wallet/wallet_screen.dart';
import './core/theme/app_theme.dart';
import 'core/services/store_directory.dart';
import 'core/services/my_places_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Alles Unabhängige parallel laden, damit der Start schneller geht
  await Future.wait([
    SupabaseService.initialize(), // ohne Server im Build: alles lokal
    CatalogService.loadCatalog(),
    KnownPriceService.load(), // Regalpreise aus Händlermeldungen
    ObservedPriceService.load(), // echte Bonpreise
    OfferImportService.loadMappings(), // gemerkte Zuordnungen
    MyStoresService.load(),
    StoreDirectory.load(), // Verzeichnis der Ladenkacheln (ganz Deutschland, OSM); Läden je Ausschnitt
    MyPlacesService.load(), // Zuhause/Arbeit (nur lokal)
    LoyaltyService.load(),
    Telemetry.init(), // Nutzungsdaten fürs Entwickler-Dashboard (nur mit Zustimmung)
  ]);

  // Angebote vom Übernehmen-Knopf (#import=…), nach dem Katalog für die Zuordnung
  // Auch ein gepufferter Bon vom letzten Mal (Abbruch, Neuladen)
  OfferImportService.pending = await OfferImportService.fromUriOrBuffer(Uri.base);

  // "Aktiv heute" fürs Cockpit (nur Datum), wenn angemeldet
  SupabaseService.touchLastSeen();

  // Angebote, Gemeinschafts-, offene und Prospektpreise: im Hintergrund, auch
  // nach einer späteren Anmeldung
  PriceLoader.start();

  // Neuere Version auf dem Server? (Hinweis oben in der App)
  AppVersion.watch();

  // Check onboarding status
  final hasCompletedOnboarding = await PreferencesStorage.isOnboardingCompleted();

  // Start app analytics session
  AnalyticsService.startSession(
    entryScreen: hasCompletedOnboarding ? 'shopping_list' : 'onboarding',
  );
  Telemetry.track('app_start', props: {
    'first_run': !hasCompletedOnboarding,
    'signed_in': SupabaseService.isSignedIn,
  });

  runApp(ProviderScope(
    child: EinkaufsOptimiererApp(showOnboarding: !hasCompletedOnboarding),
  ));

  // Bon/Angebote stehen jetzt im Puffer: sofort aus der Adresse nehmen, auch
  // wenn zuerst der Startbildschirm kommt. Sonst liest ein Neuladen ihn erneut.
  if (Uri.base.fragment.startsWith('import=')) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      SystemNavigator.routeInformationUpdated(uri: Uri(path: '/'), replace: true);
    });
  }
}

class EinkaufsOptimiererApp extends StatefulWidget {
  final bool showOnboarding;

  const EinkaufsOptimiererApp({
    super.key,
    this.showOnboarding = false,
  });

  @override
  State<EinkaufsOptimiererApp> createState() => _EinkaufsOptimiererAppState();
}

class _EinkaufsOptimiererAppState extends State<EinkaufsOptimiererApp> {
  final _navigator = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    SupabaseService.recoveryPending.addListener(_onRecovery);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onRecovery());
  }

  @override
  void dispose() {
    SupabaseService.recoveryPending.removeListener(_onRecovery);
    super.dispose();
  }

  /// Mail-Link beim Start (nur Notnagel, normal läuft alles per Code):
  /// Reset → neues Passwort abfragen, Bestätigung → Konto zeigen,
  /// abgelaufen → Erklärung und neuen Code anbieten. Nie still auf der Liste.
  /// Auf App-Ebene, weil Safari die App frisch öffnet (mit Begrüßung davor).
  bool _linkHandled = false;

  Future<void> _onRecovery() async {
    final nav = _navigator.currentState;
    if (nav == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _onRecovery());
      return;
    }
    final invite = _linkHandled ? null : AuthLink.inviteCode(SupabaseService.launchUri ?? Uri());
    if (invite != null && !SupabaseService.isDemoMode) {
      _linkHandled = true;
      SystemNavigator.routeInformationUpdated(uri: Uri(path: '/'), replace: true);
      return _openInvite(nav, invite);
    }
    var link = _linkHandled ? null : AuthLink.parse(SupabaseService.launchUri ?? Uri());
    if (link != null) _linkHandled = true;
    if (SupabaseService.recoveryPending.value) {
      SupabaseService.recoveryPending.value = false;
      link = const AuthLink(AuthLinkKind.recovery);
      _linkHandled = true;
    }
    if (link == null) return;
    // Token aus der Adresse entfernen, damit Neuladen nicht erneut fragt
    SystemNavigator.routeInformationUpdated(uri: Uri(path: '/'), replace: true);
    // Die Sitzung aus dem Link kann ein paar Augenblicke nach dem Start kommen
    if (link.kind != AuthLinkKind.failed && !SupabaseService.isSignedIn) {
      try {
        await SupabaseService.authChanges
            .firstWhere((_) => SupabaseService.isSignedIn)
            .timeout(const Duration(seconds: 4));
      } catch (_) {}
    }
    if (!mounted) return;
    final recoveryWithoutSession = link.kind == AuthLinkKind.recovery && !SupabaseService.isSignedIn;
    nav.push(MaterialPageRoute(
      builder: (_) => switch (link!.kind) {
        AuthLinkKind.recovery when !recoveryWithoutSession => const NewPasswordScreen(),
        AuthLinkKind.signup when SupabaseService.isSignedIn => const AccountScreen(),
        _ => AccountScreen(
            start: AuthStep.linkFailed,
            startMessage: link.message ?? 'Der Link aus der Mail hat nicht funktioniert.',
          ),
      },
    ));
  }

  /// Einladungslink (…/?einladung=CODE). Ohne Konto: Registrieren mit dem Code
  /// schon im Feld, danach direkt in die App (Start überspringen). Mit Konto:
  /// fragen und dem Haushalt beitreten.
  Future<void> _openInvite(NavigatorState nav, String code) async {
    Telemetry.track('invite_link_opened', props: {'signed_in': SupabaseService.isSignedIn});
    if (!SupabaseService.isSignedIn) {
      await nav.push(MaterialPageRoute(builder: (_) => AccountScreen(start: AuthStep.signUp, inviteCode: code)));
      if (!mounted || !SupabaseService.isSignedIn || !widget.showOnboarding) return;
      Telemetry.track('start_done', props: {'via': 'invite_link', 'signed_in': true});
      await PreferencesStorage.setOnboardingCompleted(true);
      if (!mounted) return;
      nav.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const MainNavigationShell()), (_) => false);
      return;
    }
    final ctx = nav.context;
    final messenger = ScaffoldMessenger.of(ctx);
    void say(String t) => messenger.showSnackBar(SnackBar(content: Text(t)));
    InviteInfo? info;
    try {
      info = await SupabaseService.checkInvitation(code);
    } on AccountException catch (e) {
      return say(e.message);
    }
    if (info == null) return say(AuthFlow.inviteInvalidText);
    if (info.isApp) {
      return say('Das ist eine Einladung in die App. Du hast schon ein Konto, du brauchst sie nicht.');
    }
    if (!ctx.mounted) return;
    final yes = await showDialog<bool>(
      context: ctx,
      builder: (d) => AlertDialog(
        title: const Text('Einladung'),
        content: Text('${info!.from == null ? '' : '${info.from} lädt dich ein. '}'
            'Möchtest du „${info.household}“ beitreten'
            '${info.owner ? ', mit gleichen Rechten' : ''}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Nicht jetzt')),
          FilledButton(
              key: const Key('invite_join'), onPressed: () => Navigator.pop(d, true), child: const Text('Beitreten')),
        ],
      ),
    );
    if (yes != true || !ctx.mounted) return;
    try {
      final ok = await ProviderScope.containerOf(ctx, listen: false).read(householdProvider.notifier).join(code);
      say(ok ? 'Du bist jetzt in „${info.household}“.' : AuthFlow.inviteInvalidText);
    } catch (e) {
      say('Beitreten hat nicht geklappt: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigator,
      title: 'Korbster',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      // Immer Deutsch: Standardtexte und die Sprache der Seite für VoiceOver
      locale: const Locale('de'),
      supportedLocales: const [Locale('de')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      navigatorObservers: [Telemetry.observer],
      home: widget.showOnboarding ? const OnboardingScreen() : const MainNavigationShell(),
    );
  }
}

class MainNavigationShell extends StatefulWidget {
  const MainNavigationShell({super.key});

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  int get _currentIndex => AppTab.current.value;

  static const _tabScreens = ['liste', 'karte', 'angebote', 'ausgaben', 'profil'];

  void _onTabChanged() {
    final i = _currentIndex;
    if (i < _tabScreens.length) Telemetry.screen(_tabScreens[i]);
    if (mounted) setState(() {});
  }

  late final AppLifecycleListener _lifecycle;

  /// Zurück aus einer Händler-App: Guthaben-Scan anbieten (Screenshot schon gemacht?).
  void _onResume() {
    final last = AppLinks.lastOpened;
    if (last == null || DateTime.now().difference(last.at) > const Duration(minutes: 15)) return;
    AppLinks.lastOpened = null;
    final program = LoyaltyService.byId(last.programId);
    if (program == null || program.balanceKind == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      duration: const Duration(seconds: 10),
      content: Text('Zurück von ${program.appName}. Screenshot vom Stand gemacht?'),
      action: SnackBarAction(label: 'Scannen', onPressed: () => scanBalanceFlow(context, program)),
    ));
  }

  /// Konten ohne Benutzernamen werden einmal danach gefragt
  final _username = UsernameWatcher();

  @override
  void dispose() {
    _lifecycle.dispose();
    _username.dispose();
    AppTab.current.removeListener(_onTabChanged);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _username.start(() => context);
    // Einmalige Frage zur Nutzungsmessung (nur mit Server, sonst wird nie gesendet)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) askTelemetryConsent(context);
    });
    AppTab.current.addListener(_onTabChanged);
    if (_currentIndex < _tabScreens.length) Telemetry.screen(_tabScreens[_currentIndex]);
    _lifecycle = AppLifecycleListener(onResume: _onResume);
    final batch = OfferImportService.pending;
    if (batch != null) {
      OfferImportService.pending = null;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        // Import-Daten aus der Adresse entfernen, damit Neuladen nicht erneut fragt
        SystemNavigator.routeInformationUpdated(uri: Uri(path: '/'), replace: true);
        final imported = await Navigator.of(context).push<int>(
          MaterialPageRoute(builder: (_) => ImportOffersScreen(batch: batch)),
        );
        if (imported != null && imported > 0 && mounted) {
          AppTab.current.value = batch.isReceipt ? AppTab.expenses : AppTab.offers;
        }
      });
    }
  }

  final List<Widget> _screens = const [
    ShoppingListScreen(),
    StoresScreen(),
    WalletScreen(),
    ExpensesScreen(),
    ProfileScreen(),
  ];

  /// Tabs werden erst beim ersten Öffnen gebaut (Karte mit Kacheln und
  /// Standortabfrage nicht schon beim App-Start), danach bleiben sie erhalten.
  final Set<int> _visited = {};

  @override
  Widget build(BuildContext context) {
    _visited.add(_currentIndex);
    return Scaffold(
      body: Column(children: [
        const UpdateBanner(),
        Expanded(
          child: IndexedStack(
            index: _currentIndex,
            children: [
              for (var i = 0; i < _screens.length; i++) _visited.contains(i) ? _screens[i] : const SizedBox.shrink(),
            ],
          ),
        ),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (idx) {
          AppTab.current.value = idx;
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.format_list_bulleted_outlined),
            selectedIcon: Icon(Icons.format_list_bulleted, color: AppColors.primary),
            label: 'Liste',
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map, color: AppColors.primary),
            label: 'Karte',
          ),
          NavigationDestination(
            icon: Icon(Icons.local_offer_outlined),
            selectedIcon: Icon(Icons.local_offer, color: AppColors.primary),
            label: 'Angebote',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long, color: AppColors.primary),
            label: 'Ausgaben',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outlined),
            selectedIcon: Icon(Icons.person, color: AppColors.primary),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}

/// Oben in der App, sobald ein neuerer Build bereitliegt.
class UpdateBanner extends StatelessWidget {
  const UpdateBanner({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: AppVersion.updateAvailable,
        builder: (context, available, _) => !available
            ? const SizedBox.shrink()
            : const Material(
                key: Key('update_banner'),
                color: AppColors.primary,
                child: SafeArea(
                  bottom: false,
                  child: InkWell(
                    onTap: reloadPage,
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: AppSpace.l, vertical: AppSpace.m),
                      child: Row(children: [
                        Expanded(
                          child: Text('Neue Version da', style: TextStyle(color: Colors.white, fontSize: 15)),
                        ),
                        Text('Neu laden', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w500)),
                        SizedBox(width: AppSpace.xs),
                        Icon(Icons.refresh, color: Colors.white, size: 20),
                      ]),
                    ),
                  ),
                ),
              ),
      );
}
