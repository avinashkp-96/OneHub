import 'package:flutter/material.dart';
import 'package:onehub_shared/onehub_shared.dart';
import 'core/api.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/signup_screen.dart';
import 'features/home/home_shell.dart';
import 'features/requirements/incoming_requests_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Read the saved theme first, so the app never opens in the wrong one.
  await appThemeMode.load();
  runApp(const OneHubProviderApp());
}

final _navigator = GlobalKey<NavigatorState>();
final _messenger = GlobalKey<ScaffoldMessengerState>();

class OneHubProviderApp extends StatelessWidget {
  final ApiClient? client;
  const OneHubProviderApp({super.key, this.client});

  @override
  Widget build(BuildContext context) {
    sendToLoginOnSessionExpiry(client ?? api, _navigator, _messenger);
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: appThemeMode,
      builder: (_, mode, __) => MaterialApp(
        navigatorKey: _navigator,
        scaffoldMessengerKey: _messenger,
        title: 'OneHub Provider',
        debugShowCheckedModeBanner: false,
        theme: OneHubTheme.light(),
        darkTheme: OneHubTheme.dark(),
        themeMode: mode,
        initialRoute: '/login',
        routes: _routes,
        onGenerateInitialRoutes: initialRoutes,
        onUnknownRoute: (_) => _route('/login'),
      ),
    );
  }

  Map<String, WidgetBuilder> get _routes => {
        '/login': (_) => const LoginScreen(),
        '/signup': (_) => SignupScreen(client: client),
        '/dashboard': (_) => const HomeShell(),
        '/incoming-requests': (_) => const IncomingRequestsScreen(),
      };

  Route<void> _route(String name) => MaterialPageRoute(
      settings: RouteSettings(name: name), builder: _routes[name]!);

  /// The pages a web address opens on. Signup gets login underneath, so its
  /// back arrow has somewhere to go; an unknown address opens login.
  @visibleForTesting
  List<Route<void>> initialRoutes(String name) {
    if (!_routes.containsKey(name)) return [_route('/login')];
    if (name == '/signup') return [_route('/login'), _route('/signup')];
    return [_route(name)];
  }
}
