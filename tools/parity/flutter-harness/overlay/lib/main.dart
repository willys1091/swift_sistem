import 'dart:convert';
import 'package:sistem_aglift/debug_env.dart';
import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:dio/dio.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:sistem_aglift/core/services/api_service.dart';
import 'package:sistem_aglift/core/services/push_notification_service.dart';
import 'package:sistem_aglift/core/services/storage_service.dart';
import 'package:sistem_aglift/core/theme/app_theme.dart';
import 'package:sistem_aglift/features/app_version/providers/app_version_provider.dart';
import 'package:sistem_aglift/features/app_version/screens/update_required_screen.dart';
import 'package:sistem_aglift/features/auth/providers/auth_provider.dart';
import 'package:sistem_aglift/features/auth/screens/login_screen.dart';
import 'package:sistem_aglift/features/auth/session_reset.dart';
import 'package:sistem_aglift/features/dashboard/providers/dashboard_provider.dart';
import 'package:sistem_aglift/features/entity/providers/entity_provider.dart';
import 'package:sistem_aglift/features/entity/screens/entity_screen.dart';
import 'package:sistem_aglift/features/locale/providers/locale_provider.dart';
import 'package:sistem_aglift/features/theme/providers/theme_provider.dart';
import 'package:sistem_aglift/features/splash/screens/splash_screen.dart';
import 'package:sistem_aglift/features/approval/providers/approval_provider.dart';
import 'package:sistem_aglift/features/my_task/providers/my_task_provider.dart';
import 'package:sistem_aglift/features/notification/providers/notification_provider.dart';
import 'package:sistem_aglift/features/notification/push_notification_router.dart';
import 'package:sistem_aglift/features/permission/providers/permission_provider.dart';
import 'package:sistem_aglift/features/project/providers/project_provider.dart';
import 'package:sistem_aglift/features/project/providers/project_discussion_provider.dart';
import 'package:sistem_aglift/features/finance_request/providers/finance_request_provider.dart';
import 'package:sistem_aglift/features/settlement/providers/settlement_provider.dart';
import 'package:sistem_aglift/features/ticket/providers/ticket_provider.dart';
import 'package:sistem_aglift/l10n/app_localizations.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

bool _isLoggingOut = false;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');
  await initializeDateFormatting('en_US');

  final storageService = StorageService();
  await storageService.init();
  await loadAglDebugEnv();
  scheduleAglViewHooks();
  debugPaintSizeEnabled = aglDebugEnv['AGLIFT_PAINT'] == '1';
  if (aglDebugEnv['AGLIFT_CLEAR'] == '1') {
    await storageService.clearAll();
  }
  final debugToken = aglDebugEnv['AGLIFT_TOKEN'];
  if (debugToken != null && debugToken.isNotEmpty) {
    await storageService.saveToken(debugToken);
    await storageService.saveUserData({'id': 1, 'name': aglDebugEnv['AGLIFT_USER_NAME'] ?? 'Demo', 'email': aglDebugEnv['AGLIFT_USER_EMAIL'] ?? 'demo@aglift.app', 'token': debugToken, 'role': null});
  }
  final debugEntity = aglDebugEnv['AGLIFT_ENTITY'];
  if (debugEntity != null && debugEntity.isNotEmpty) {
    await storageService.saveSelectedEntity(Map<String, dynamic>.from(jsonDecode(debugEntity) as Map));
  }
  final debugLocale = aglDebugEnv['AGLIFT_LOCALE'];
  if (debugLocale != null && debugLocale.isNotEmpty) {
    await storageService.setString('app_locale', debugLocale);
  }
  final debugTheme = aglDebugEnv['AGLIFT_THEME'];
  if (debugTheme != null && debugTheme.isNotEmpty) {
    await storageService.setString('theme_override', debugTheme);
  }

  final localeProvider = LocaleProvider();
  await localeProvider.init();
  if (localeProvider.isSystemDefault) {
    LocaleProvider.current = basicLocaleListResolution(
      WidgetsBinding.instance.platformDispatcher.locales,
      LocaleProvider.supported,
    );
  }

  final push = PushNotificationService();
  await push.init(
    onTap: (data) => PushNotificationRouter.open(navigatorKey, data),
    onMessage: () => PushNotificationRouter.refreshBadge(navigatorKey),
  );
  localeProvider.addListener(push.registerToken);

  final dio = Dio();
  _setupDioErrorInterceptor(dio, storageService, push);

  runApp(MyApp(dio: dio, storageService: storageService, localeProvider: localeProvider, push: push));
}

void _setupDioErrorInterceptor(Dio dio, StorageService storageService, PushNotificationService push) {
  dio.interceptors.add(
    InterceptorsWrapper(
      onError: (DioException e, ErrorInterceptorHandler handler) {
        String message;
        final l10n = lookupAppLocalizations(LocaleProvider.current);

        if (e.type == DioExceptionType.sendTimeout ||
            e.type == DioExceptionType.receiveTimeout) {
          message = l10n.serverTimeout;
        } else if (e.type == DioExceptionType.connectionError ||
            e.type == DioExceptionType.connectionTimeout ||
            e.error is SocketException) {
          message = l10n.noInternetConnection;
        } else if (e.response != null) {
          message = switch (e.response!.statusCode) {
            401 => l10n.sessionExpired,
            403 => l10n.accessDenied,
            404 => l10n.dataNotFound,
            500 => l10n.serverError,
            _ => l10n.serverErrorCode('${e.response!.statusCode}'),
          };

          if (e.response!.statusCode == 401) {
            _handleUnauthorized(storageService, push);
          }
        } else {
          message = l10n.generalError;
        }

        return handler.next(DioException(
          requestOptions: e.requestOptions,
          response: e.response,
          type: e.type,
          error: message,
          message: message,
        ));
      },
    ),
  );
}

void _handleUnauthorized(StorageService storageService, PushNotificationService push) {
  if (_isLoggingOut) return;
  _isLoggingOut = true;

  push.forgetSession();
  storageService.clearAll();

  final ctx = navigatorKey.currentContext;
  if (ctx != null) {
    // Kosongkan semua data sesi lama (izin, workspace, task, dst.) agar tidak
    // ada residual saat user berikutnya login
    try {
      captureSessionReset(ctx)();
    } catch (_) {}

    ScaffoldMessenger.of(ctx).clearSnackBars();
    ScaffoldMessenger.of(ctx).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.logout_rounded, color: Colors.white, size: 20),
            const SizedBox(width: 12),
            Expanded(child: Text(AppLocalizations.of(ctx).sessionExpired)),
          ],
        ),
        backgroundColor: Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 3),
      ),
    );

    ctx.read<AppVersionProvider>().pending.then((d) {
      final nav = navigatorKey.currentState;
      if (nav == null) return;
      final p = d.payload;
      if (d.forceUpdate && p != null) {
        nav.pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (_) => UpdateRequiredScreen(
              payload: p,
              currentVersion: d.currentVersion,
            ),
          ),
          (_) => false,
        );
      } else {
        nav.pushNamedAndRemoveUntil('/login', (_) => false);
      }
    });
  }

  Future.delayed(const Duration(seconds: 2), () => _isLoggingOut = false);
}

class MyApp extends StatefulWidget {
  final Dio dio;
  final StorageService storageService;
  final LocaleProvider localeProvider;
  final PushNotificationService push;

  const MyApp({
    super.key,
    required this.dio,
    required this.storageService,
    required this.localeProvider,
    required this.push,
  });

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final StreamSubscription<List<ConnectivityResult>> _connectivitySub;
  bool _isOffline = false;
  bool _canShowSnackbar = false;

  @override
  void initState() {
    super.initState();
    _initConnectivity();
  }

  Future<void> _initConnectivity() async {
    final result = await Connectivity().checkConnectivity();
    _isOffline = result.contains(ConnectivityResult.none);

    _connectivitySub =
        Connectivity().onConnectivityChanged.listen(_onConnectivityChanged);

    await Future.delayed(const Duration(seconds: 4));
    _canShowSnackbar = true;
  }

  @override
  void dispose() {
    _connectivitySub.cancel();
    super.dispose();
  }

  void _onConnectivityChanged(List<ConnectivityResult> results) {
    final offline = results.contains(ConnectivityResult.none);
    if (offline == _isOffline) return;
    _isOffline = offline;
    if (!_canShowSnackbar) return;

    final ctx = navigatorKey.currentContext;
    if (ctx != null) {
      ScaffoldMessenger.of(ctx).clearSnackBars();
      ScaffoldMessenger.of(ctx).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(
                offline ? Icons.wifi_off_rounded : Icons.wifi_rounded,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  offline
                      ? AppLocalizations.of(ctx).noInternetSnackbar
                      : AppLocalizations.of(ctx).internetRestored,
                ),
              ),
            ],
          ),
          backgroundColor: offline ? Colors.red.shade700 : Colors.green.shade700,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          duration: Duration(seconds: offline ? 10 : 3),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<LocaleProvider>.value(value: widget.localeProvider),
        Provider<StorageService>.value(value: widget.storageService),
        ProxyProvider<StorageService, ApiService>(
          update: (context, storage, prev) => ApiService(widget.dio, storage),
        ),
        ProxyProvider2<ApiService, StorageService, PushNotificationService>(
          update: (_, api, storage, _) => widget.push..attach(api, storage),
        ),
        ChangeNotifierProxyProvider3<ApiService, StorageService, PushNotificationService, AuthProvider>(
          create: (_) => AuthProvider(),
          update: (_, api, storage, push, prev) => (prev ?? AuthProvider())..update(api, storage, push),
        ),
        ChangeNotifierProxyProvider<StorageService, ThemeProvider>(
          create: (_) => ThemeProvider(),
          update: (_, storage, prev) => (prev ?? ThemeProvider())..update(storage),
        ),
        ..._buildFeatureProviders(),
      ],
      child: Consumer2<ThemeProvider, LocaleProvider>(
        builder: (context, themeProvider, localeProvider, _) => MaterialApp(
          navigatorKey: navigatorKey,
          debugShowCheckedModeBanner: false,
          onGenerateTitle: (context) => AppLocalizations.of(context).appName,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeProvider.themeMode,
          locale: localeProvider.locale, // null = follow device
          localeListResolutionCallback: (locales, supported) {
            final resolved = basicLocaleListResolution(locales, supported);
            LocaleProvider.current = localeProvider.locale ?? resolved;
            return resolved;
          },
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: LocaleProvider.supported,
          home: const SplashScreen(),
          routes: {
            '/login': (_) => const LoginScreen(),
            '/entity': (_) => const EntityScreen(),
          },
        ),
      ),
    );
  }

  List<ChangeNotifierProxyProvider2<ApiService, StorageService, dynamic>>
      _buildFeatureProviders() {
    return [
      _proxyProvider<AppVersionProvider>(
        create: AppVersionProvider.new,
        update: (p, api, storage) => p..update(api, storage),
      ),
      _proxyProvider<DashboardProvider>(
        create: DashboardProvider.new,
        update: (p, api, storage) => p..update(api, storage),
      ),
      _proxyProvider<EntityProvider>(
        create: EntityProvider.new,
        update: (p, api, storage) => p..update(api, storage),
      ),
      _proxyProvider<MyTaskProvider>(
        create: MyTaskProvider.new,
        update: (p, api, storage) => p..update(api, storage),
      ),
      _proxyProvider<ProjectProvider>(
        create: ProjectProvider.new,
        update: (p, api, storage) => p..update(api, storage),
      ),
      _proxyProvider<ProjectDiscussionProvider>(
        create: ProjectDiscussionProvider.new,
        update: (p, api, storage) => p..update(api, storage),
      ),
      _proxyProvider<TicketProvider>(
        create: TicketProvider.new,
        update: (p, api, storage) => p..update(api, storage),
      ),
      _proxyProvider<ApprovalProvider>(
        create: ApprovalProvider.new,
        update: (p, api, storage) => p..update(api, storage),
      ),
      _proxyProvider<PermissionProvider>(
        create: PermissionProvider.new,
        update: (p, api, storage) => p..update(api, storage),
      ),
      _proxyProvider<SettlementProvider>(
        create: SettlementProvider.new,
        update: (p, api, storage) => p..update(api, storage),
      ),
      _proxyProvider<FinanceRequestRegistry>(
        create: FinanceRequestRegistry.new,
        update: (p, api, storage) => p..update(api, storage),
      ),
      _proxyProvider<NotificationProvider>(
        create: NotificationProvider.new,
        update: (p, api, storage) => p..update(api, storage),
      ),
    ];
  }

  static ChangeNotifierProxyProvider2<ApiService, StorageService, T>
      _proxyProvider<T extends ChangeNotifier>({
    required T Function() create,
    required T Function(T, ApiService, StorageService) update,
  }) {
    return ChangeNotifierProxyProvider2<ApiService, StorageService, T>(
      create: (_) => create(),
      update: (_, api, storage, prev) {
        final provider = prev ?? create();
        return update(provider, api, storage);
      },
    );
  }
}
