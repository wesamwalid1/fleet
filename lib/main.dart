import 'package:driver_portal_app/core/connectivity/data/connectivity_plus_monitor.dart';
import 'package:driver_portal_app/core/connectivity/data/http_internet_reachability.dart';
import 'package:driver_portal_app/core/connectivity/domain/internet_reachability.dart';
import 'package:driver_portal_app/core/connectivity/domain/network_interface_monitor.dart';
import 'package:driver_portal_app/core/connectivity/presentation/bloc/connectivity_bloc.dart';
import 'package:driver_portal_app/core/connectivity/presentation/bloc/connectivity_event.dart';
import 'package:driver_portal_app/core/errors/friendly_error_view.dart';
import 'package:driver_portal_app/core/locale/data/locale_repository_impl.dart';
import 'package:driver_portal_app/core/locale/domain/locale_repository.dart';
import 'package:driver_portal_app/core/locale/presentation/bloc/locale_bloc.dart';
import 'package:driver_portal_app/core/locale/presentation/bloc/locale_event.dart';
import 'package:driver_portal_app/core/locale/presentation/bloc/locale_state.dart';
import 'package:driver_portal_app/core/routing/app_router.dart';
import 'package:driver_portal_app/core/theme/always_scrollbar_behavior.dart';
import 'package:driver_portal_app/core/theme/app_theme.dart';
import 'package:driver_portal_app/core/theme/data/theme_repository_impl.dart';
import 'package:driver_portal_app/core/theme/domain/theme_repository.dart';
import 'package:driver_portal_app/core/theme/presentation/bloc/theme_bloc.dart';
import 'package:driver_portal_app/core/theme/presentation/bloc/theme_state.dart';
import 'package:driver_portal_app/features/auth/data/datasources/auth_session_local_data_source.dart';
import 'package:driver_portal_app/features/auth/data/datasources/mock_auth_data_source.dart';
import 'package:driver_portal_app/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:driver_portal_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:driver_portal_app/features/auth/domain/usecases/login_use_case.dart';
import 'package:driver_portal_app/features/auth/domain/usecases/logout_use_case.dart';
import 'package:driver_portal_app/features/auth/domain/usecases/restore_session_use_case.dart';
import 'package:driver_portal_app/features/notifications/domain/local_notification_publisher.dart';
import 'package:driver_portal_app/features/notifications/presentation/app_notification_publisher.dart';
import 'package:driver_portal_app/features/notifications/presentation/notification_tap_intents.dart';
import 'package:driver_portal_app/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

/// Session restore and theme preference are loaded before [runApp], so the
/// platform's native splash stays up until the first frame, no extra Flutter
/// splash shows, and the first [MaterialApp] frame already uses the saved
/// theme. Session restore is time-bounded and falls back to Login on any
/// failure, so [runApp] is always reached.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  installFriendlyErrorWidget();
  const authRepository = AuthRepositoryImpl(
    MockAuthDataSource(),
    SharedPreferencesAuthSessionDataSource(),
  );
  const themeRepository = ThemeRepositoryImpl();
  // Parallel: theme read must not serialize behind session restore.
  final startup = await (
    AppRoute.initialRouteFor(const RestoreSessionUseCase(authRepository)),
    themeRepository.read(),
  ).wait;
  final initialRoute = startup.$1;
  final initialThemeMode = startup.$2 ?? ThemeMode.light;
  runApp(
    DriverPortalApp(
      authRepository: authRepository,
      themeRepository: themeRepository,
      initialRoute: initialRoute,
      initialThemeMode: initialThemeMode,
    ),
  );
}

class DriverPortalApp extends StatelessWidget {
  final Locale? locale;
  final AuthRepository? authRepository;
  final LocaleRepository? localeRepository;
  final ThemeRepository? themeRepository;
  final NetworkInterfaceMonitor? networkMonitor;
  final InternetReachability? internetReachability;

  /// Route shown at launch, resolved from the persisted session by [main].
  final String initialRoute;

  /// Theme mode for the first [MaterialApp] frame. Production [main] loads this
  /// from [ThemeRepository] before [runApp]; tests pass an explicit seed.
  final ThemeMode initialThemeMode;

  const DriverPortalApp({
    super.key,
    this.locale,
    this.authRepository,
    this.localeRepository,
    this.themeRepository,
    this.networkMonitor,
    this.internetReachability,
    this.initialRoute = AppRoute.login,
    this.initialThemeMode = ThemeMode.light,
  });

  @override
  Widget build(BuildContext context) {
    return RepositoryProvider<LocaleRepository>(
      create: (_) => localeRepository ?? const LocaleRepositoryImpl(),
      child: RepositoryProvider<ThemeRepository>(
        create: (_) => themeRepository ?? const ThemeRepositoryImpl(),
        child: RepositoryProvider<AuthRepository>(
          create: (_) =>
              authRepository ??
              const AuthRepositoryImpl(
                MockAuthDataSource(),
                SharedPreferencesAuthSessionDataSource(),
              ),
          child: RepositoryProvider<NetworkInterfaceMonitor>(
            // Disposal is owned by [ConnectivityBloc.close], after in-flight
            // probes finish — do not dispose here (avoids double-dispose).
            create: (_) => networkMonitor ?? ConnectivityPlusMonitor(),
            child: RepositoryProvider<InternetReachability>(
              create: (_) => internetReachability ?? HttpInternetReachability(),
              child: _AppNotificationPublisher(
                child: Builder(
                  builder: (context) {
                    return MultiBlocProvider(
                      providers: [
                        BlocProvider(
                          create: (context) =>
                              LocaleBloc(context.read<LocaleRepository>())
                                ..add(const LocaleStarted()),
                        ),
                        BlocProvider(
                          create: (context) => ThemeBloc(
                            context.read<ThemeRepository>(),
                            initialMode: initialThemeMode,
                          ),
                        ),
                        BlocProvider(
                          create: (context) => ConnectivityBloc(
                            monitor: context.read<NetworkInterfaceMonitor>(),
                            reachability: context.read<InternetReachability>(),
                          )..add(const ConnectivityStarted()),
                        ),
                      ],
                      child: RepositoryProvider<LoginUseCase>(
                        create: (_) =>
                            LoginUseCase(context.read<AuthRepository>()),
                        child: RepositoryProvider<LogoutUseCase>(
                          create: (_) =>
                              LogoutUseCase(context.read<AuthRepository>()),
                          child: _DriverMaterialApp(
                            locale: locale,
                            initialRoute: initialRoute,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DriverMaterialApp extends StatelessWidget {
  final Locale? locale;
  final String initialRoute;

  const _DriverMaterialApp({required this.locale, required this.initialRoute});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LocaleBloc, LocaleState>(
      builder: (context, localeState) {
        return BlocBuilder<ThemeBloc, ThemePreferenceState>(
          builder: (context, themeState) {
            return MaterialApp(
              navigatorKey: _RootNavigator.of(context),
              debugShowCheckedModeBanner: false,
              title: 'Fleet',
              locale: localeState.locale ?? locale,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              initialRoute: initialRoute,
              // Without this, '/login' or '/home' also builds a '/' route beneath
              // it, which is unknown and shows Page Not Found when navigated back
              // to.
              onGenerateInitialRoutes: (initialRoute) => [
                AppRoute.onGenerateRoute(RouteSettings(name: initialRoute)),
              ],
              onGenerateRoute: AppRoute.onGenerateRoute,
              scrollBehavior: const AlwaysScrollbarBehavior(),
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              themeMode: themeState.mode,
            );
          },
        );
      },
    );
  }
}

/// Creates the tray publisher once and keeps the navigator key used to read
/// the app locale when a notification is posted.
class _AppNotificationPublisher extends StatefulWidget {
  final Widget child;

  const _AppNotificationPublisher({required this.child});

  @override
  State<_AppNotificationPublisher> createState() =>
      _AppNotificationPublisherState();
}

class _AppNotificationPublisherState extends State<_AppNotificationPublisher> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final AppNotificationServices _services;

  @override
  void initState() {
    super.initState();
    _services = createAppNotificationServices(localeOf: _localeOf);
  }

  Locale _localeOf() {
    final current = _navigatorKey.currentContext;
    if (current != null) return Localizations.localeOf(current);
    return WidgetsBinding.instance.platformDispatcher.locale;
  }

  @override
  Widget build(BuildContext context) {
    return _RootNavigator(
      navigatorKey: _navigatorKey,
      child: RepositoryProvider<LocalNotificationPublisher>.value(
        value: _services.publisher,
        child: RepositoryProvider<NotificationTapIntents>.value(
          value: _services.taps,
          child: widget.child,
        ),
      ),
    );
  }
}

class _RootNavigator extends InheritedWidget {
  final GlobalKey<NavigatorState> navigatorKey;

  const _RootNavigator({required this.navigatorKey, required super.child});

  static GlobalKey<NavigatorState> of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_RootNavigator>();
    assert(scope != null, 'Root navigator is missing');
    return scope!.navigatorKey;
  }

  @override
  bool updateShouldNotify(_RootNavigator oldWidget) {
    return navigatorKey != oldWidget.navigatorKey;
  }
}
