// lib/main.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'config/app_gate.dart';
import 'config/edition.dart';
import 'screens/activation_screen.dart';
import 'screens/login_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/new_invoice_screen.dart';
import 'screens/home_screen.dart';
import 'screens/history_screen.dart';
import 'screens/stats_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/tutorial_screen.dart';
import 'services/auth_service.dart';
import 'services/client_service.dart';
import 'services/demo_service.dart';
import 'services/document_settings_service.dart';
import 'services/invoice_repository.dart';
import 'services/license_service.dart';
import 'services/payment_settings_service.dart';
import 'services/product_image_store.dart';
import 'theme/app_colors.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';
import 'utils/focus_observer.dart';
import 'state/history_filter_request.dart';
import 'widgets/demo_banner.dart';
import 'widgets/floating_pill_nav.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('fr_FR', null);
  // Thème choisi par l'utilisateur (Système / Clair / Sombre).
  await ThemeController.instance.load();
  // Dossier durable des images produit + migration des anciens chemins.
  await ProductImageStore.instance.init();
  // Chargement unique de la source de données des factures.
  await InvoiceRepository().load();
  // Réglages du document de facture (PDF & images).
  await DocumentSettingsService.instance.loadSettings();
  // Fiches clients et réglages des paiements.
  await ClientService.instance.load();
  await PaymentSettingsService.instance.loadSettings();
  runApp(const InvoiceApp());
}

class InvoiceApp extends StatefulWidget {
  const InvoiceApp({
    super.key,
    this.edition,
    this.authService,
    this.licenseService,
    this.demoService,
    this.documentSettingsService,
  });

  final Edition? edition;
  final AuthService? authService;
  final LicenseService? licenseService;
  final DemoService? demoService;
  final DocumentSettingsService? documentSettingsService;

  @override
  State<InvoiceApp> createState() => _InvoiceAppState();
}

class _InvoiceAppState extends State<InvoiceApp> {
  final ThemeController _themeController = ThemeController.instance;

  @override
  void initState() {
    super.initState();
    _themeController.addListener(_onThemeChanged);
  }

  @override
  void dispose() {
    _themeController.removeListener(_onThemeChanged);
    super.dispose();
  }

  void _onThemeChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: (widget.edition ?? Edition.current).appName,
      debugShowCheckedModeBanner: false,
      locale: const Locale('fr', 'FR'),
      supportedLocales: const [Locale('fr', 'FR'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.lightFor(_themeController.accent),
      darkTheme: AppTheme.darkFor(
        _themeController.accent,
        variant: _themeController.darkVariant,
      ),
      themeMode: _themeController.value,
      navigatorObservers: [UnfocusNavigatorObserver()],
      home: AuthChecker(
        edition: widget.edition,
        authService: widget.authService,
        licenseService: widget.licenseService,
        demoService: widget.demoService,
        documentSettingsService: widget.documentSettingsService,
      ),
    );
  }
}

class AuthChecker extends StatefulWidget {
  const AuthChecker({
    super.key,
    this.edition,
    this.authService,
    this.licenseService,
    this.demoService,
    this.documentSettingsService,
  });

  final Edition? edition;
  final AuthService? authService;
  final LicenseService? licenseService;
  final DemoService? demoService;
  final DocumentSettingsService? documentSettingsService;

  @override
  State<AuthChecker> createState() => _AuthCheckerState();
}

class _AuthCheckerState extends State<AuthChecker> {
  late final Edition _edition = widget.edition ?? Edition.current;
  late final AuthService _authService =
      widget.authService ?? AuthService(edition: _edition);
  late final LicenseService _licenseService =
      widget.licenseService ?? LicenseService();
  late final DemoService _demoService =
      widget.demoService ?? DemoService.instance;
  late final DocumentSettingsService _documentSettingsService =
      widget.documentSettingsService ?? DocumentSettingsService.instance;
  bool _isLoading = true;
  late AppGateState _gateState;
  LicenseSnapshot? _licenseSnapshot;
  String? _gateError;

  @override
  void initState() {
    super.initState();
    _demoService.addListener(_onDemoChanged);
    _checkAuth();
  }

  @override
  void dispose() {
    _demoService.removeListener(_onDemoChanged);
    super.dispose();
  }

  Future<void> _checkAuth() async {
    if (mounted && !_isLoading) {
      setState(() => _isLoading = true);
    }
    LicenseSnapshot? licenseSnapshot;
    var demoRemaining = Duration.zero;
    var onboardingDone = false;
    var tutorialDone = false;
    try {
      if (_edition.isClient) {
        licenseSnapshot = await _licenseService.load();
        if (!mounted) return;

        if (!licenseSnapshot.isLicensed) {
          demoRemaining = await _demoService.initialize();
          if (!mounted) return;
        }
        final prefs = await SharedPreferences.getInstance();
        if (!mounted) return;
        onboardingDone = prefs.getBool('onboarding_done') ?? false;
        tutorialDone = prefs.getBool('tutorial_done') ?? false;
      }

      final authenticated = await _authService.isAuthenticatedToday();
      if (!mounted) return;
      final passwordEnabled = await _authService.isPasswordEnabled;
      if (!mounted) return;
      setState(() {
        _licenseSnapshot = licenseSnapshot;
        _gateError = null;
        _gateState = AppGateState(
          edition: _edition,
          isLicensed: licenseSnapshot?.isLicensed ?? false,
          demoRemaining: demoRemaining,
          onboardingDone: onboardingDone,
          tutorialDone: tutorialDone,
          isPasswordEnabled: passwordEnabled,
          isAuthenticatedToday: authenticated,
        );
        _isLoading = false;
      });
      if (_edition.isClient) {
        _demoService.setLicensed(licenseSnapshot?.isLicensed ?? false);
      }
    } on LicenseIdentityException catch (error) {
      _setGateError(error.message);
    } on PlatformException catch (error) {
      _setGateError('Erreur de stockage : ${error.message}');
    } on MissingPluginException {
      _setGateError('Un service de stockage requis est indisponible.');
    }
  }

  void _setGateError(String message) {
    if (!mounted) return;
    setState(() {
      _gateError = message;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_gateError != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_gateError!, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _retry,
                  child: const Text('Réessayer'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    switch (AppGate.resolve(_gateState)) {
      case AppGateDestination.login:
        return LoginScreen(
          onLoginSuccess: _onLoginSuccess,
          edition: _edition,
          authService: _authService,
        );
      case AppGateDestination.principal:
        return MainScreen(
          onLogout: _onLogout,
          onPasswordChanged: _checkAuth,
          edition: _edition,
          demoService: _edition.isClient ? _demoService : null,
        );
      case AppGateDestination.principalDemo:
        return MainScreen(
          isDemo: true,
          onDemoExpired: _onDemoExpired,
          onActivateLicense: _openActivationScreen,
          onPasswordChanged: _checkAuth,
          edition: _edition,
          demoService: _edition.isClient ? _demoService : null,
        );
      case AppGateDestination.license:
        return ActivationScreen(
          service: _licenseService,
          snapshot: _licenseSnapshot!,
          onActivated: _checkAuth,
          demoService: _demoService,
        );
      case AppGateDestination.assistant:
        return OnboardingScreen(
          onCompleted: _checkAuth,
          authService: _authService,
          documentSettingsService: _documentSettingsService,
        );
      case AppGateDestination.tutorial:
        return TutorialScreen(onCompleted: _checkAuth, edition: _edition);
    }
  }

  Future<void> _retry() async {
    setState(() {
      _isLoading = true;
      _gateError = null;
    });
    await _checkAuth();
  }

  void _openActivationScreen() {
    final snapshot = _licenseSnapshot;
    if (snapshot == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ActivationScreen(
          service: _licenseService,
          snapshot: snapshot,
          onActivated: _checkAuth,
        ),
      ),
    );
  }

  Future<void> _onDemoExpired() => _checkAuth();

  void _onDemoChanged() {
    if (!mounted ||
        _isLoading ||
        !_edition.isClient ||
        _licenseSnapshot?.isLicensed != false ||
        !_demoService.isExpired) {
      return;
    }
    if (AppGate.resolve(_gateState) == AppGateDestination.principalDemo) {
      setState(() {
        _gateState = _gateState.copyWith(demoRemaining: Duration.zero);
      });
    }
  }

  void _onLoginSuccess() {
    setState(() {
      _gateState = _gateState.copyWith(isAuthenticatedToday: true);
    });
  }

  void _onLogout() {
    setState(() {
      _gateState = _gateState.copyWith(isAuthenticatedToday: false);
    });
  }
}

class MainScreen extends StatefulWidget {
  /// Appelé après une déconnexion depuis les paramètres.
  final VoidCallback? onLogout;
  final Future<void> Function()? onPasswordChanged;
  final bool isDemo;
  final Edition? edition;
  final DemoService? demoService;
  final VoidCallback? onDemoExpired;
  final VoidCallback? onActivateLicense;

  const MainScreen({
    super.key,
    this.onLogout,
    this.onPasswordChanged,
    this.isDemo = false,
    this.edition,
    this.demoService,
    this.onDemoExpired,
    this.onActivateLicense,
  });
  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;
  bool _navRetracted = false;
  double _scrollAnchor = 0;
  final ValueNotifier<int> _homeRefreshTick = ValueNotifier<int>(0);
  final ValueNotifier<String?> _highlightInvoice = ValueNotifier<String?>(null);

  @override
  void dispose() {
    _homeRefreshTick.dispose();
    _highlightInvoice.dispose();
    super.dispose();
  }

  void _onInvoiceUpdated() {}

  void _selectTab(int index) {
    // Changer d'onglet ne doit jamais rouvrir le clavier.
    FocusManager.instance.primaryFocus?.unfocus();
    _scrollAnchor = 0;
    setState(() {
      _currentIndex = index;
      _navRetracted = false;
    });
  }

  /// Rétracte doucement la barre au défilement vers le bas et la ramène au
  /// défilement vers le haut ou à l'arrêt. Les listes horizontales sont
  /// ignorées.
  bool _onScrollNotification(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical || notification.depth > 0) {
      return false;
    }
    if (notification is ScrollStartNotification) {
      _scrollAnchor = notification.metrics.pixels;
      return false;
    }
    if (notification is ScrollUpdateNotification) {
      final delta = notification.metrics.pixels - _scrollAnchor;
      if (delta > 8 && !_navRetracted && notification.metrics.pixels > 8) {
        _scrollAnchor = notification.metrics.pixels;
        setState(() => _navRetracted = true);
      } else if (delta < -8 && _navRetracted) {
        _scrollAnchor = notification.metrics.pixels;
        setState(() => _navRetracted = false);
      }
      return false;
    }
    if (notification is ScrollEndNotification && _navRetracted) {
      setState(() => _navRetracted = false);
    }
    return false;
  }

  Future<void> _openNewInvoice() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final createdId = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => NewInvoiceScreen(
          onInvoiceCreated: () {},
          showSuccessCheck: true,
        ),
      ),
    );
    if (!mounted) return;
    _homeRefreshTick.value++;
    if (createdId != null) {
      _highlightInvoice.value = createdId;
      setState(() => _currentIndex = 1);
    }
  }

  void _openHistoryFiltered(HistoryFilterRequest request) {
    FocusManager.instance.primaryFocus?.unfocus();
    historyFilterRequest.value = request;
    setState(() => _currentIndex = 1);
  }

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final screens = [
      HomeScreen(
        key: const ValueKey('home'),
        onNewInvoice: _openNewInvoice,
        onOpenSettings: () => _selectTab(3),
        onOpenHistory: _openHistoryFiltered,
        refreshTick: _homeRefreshTick,
      ),
      HistoryScreen(
        key: const ValueKey('history'),
        onInvoiceUpdated: _onInvoiceUpdated,
        demoService: widget.demoService,
        highlightNotifier: _highlightInvoice,
      ),
      const StatsScreen(key: ValueKey('stats')),
      SettingsScreen(
        key: const ValueKey('settings'),
        onDataRestored: _onInvoiceUpdated,
        onLogout: widget.onLogout,
        onPasswordChanged: widget.onPasswordChanged,
        edition: widget.edition ?? Edition.current,
      ),
    ];

    return Scaffold(
      backgroundColor: AppColors.of(context).canvas,
      extendBody: true,
      body: NotificationListener<ScrollNotification>(
        onNotification: _onScrollNotification,
        child: widget.isDemo
            ? Column(
                children: [
                  DemoBanner(
                    service: widget.demoService ?? DemoService.instance,
                    onExpired: widget.onDemoExpired ?? () {},
                    onActivate: widget.onActivateLicense ?? () {},
                  ),
                  Expanded(
                    child: LazyIndexedStack(
                      index: _currentIndex,
                      children: screens,
                    ),
                  ),
                ],
              )
            : LazyIndexedStack(index: _currentIndex, children: screens),
      ),
      bottomNavigationBar: keyboardOpen
          ? null
          : FloatingPillNav(
              selectedIndex: _currentIndex,
              onDestinationSelected: _selectTab,
              onNewInvoice: _openNewInvoice,
              retracted: _navRetracted,
            ),
    );
  }
}

/// IndexedStack paresseux : un onglet n'est construit qu'à sa première visite,
/// puis reste vivant (Offstage + TickerMode) comme avec un IndexedStack.
class LazyIndexedStack extends StatefulWidget {
  final int index;
  final List<Widget> children;

  const LazyIndexedStack({
    super.key,
    required this.index,
    required this.children,
  });

  @override
  State<LazyIndexedStack> createState() => _LazyIndexedStackState();
}

class _LazyIndexedStackState extends State<LazyIndexedStack> {
  /// Un booléen par onglet : vrai dès qu'il a été construit une première fois.
  late List<bool> _built;

  @override
  void initState() {
    super.initState();
    _built = List<bool>.filled(widget.children.length, false);
    _markBuilt(widget.index);
  }

  @override
  void didUpdateWidget(covariant LazyIndexedStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.children.length != widget.children.length) {
      final previous = _built;
      _built = List<bool>.filled(widget.children.length, false);
      for (var i = 0; i < previous.length && i < _built.length; i++) {
        _built[i] = previous[i];
      }
    }
    _markBuilt(widget.index);
  }

  void _markBuilt(int index) {
    if (index >= 0 && index < _built.length) _built[index] = true;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.children.isEmpty) return const SizedBox.shrink();
    final index = widget.index.clamp(0, widget.children.length - 1);
    _markBuilt(index);
    return Stack(
      fit: StackFit.expand,
      children: [
        for (var i = 0; i < widget.children.length; i++)
          if (_built[i])
            Offstage(
              offstage: i != index,
              child: TickerMode(
                enabled: i == index,
                child: widget.children[i],
              ),
            ),
      ],
    );
  }
}
