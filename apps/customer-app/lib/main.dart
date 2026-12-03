import 'package:flutter/material.dart';
import 'package:onehub_shared/onehub_shared.dart';
import 'core/api.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/signup_screen.dart';
import 'features/home/home_shell.dart';
import 'features/requirements/bid_list_screen.dart';
import 'features/requirements/post_requirement_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Read the saved theme first, so the app never opens in the wrong one.
  await appThemeMode.load();
  runApp(const OneHubCustomerApp());
}

final _navigator = GlobalKey<NavigatorState>();
final _messenger = GlobalKey<ScaffoldMessengerState>();

class OneHubCustomerApp extends StatelessWidget {
  const OneHubCustomerApp({super.key});

  @override
  Widget build(BuildContext context) {
    sendToLoginOnSessionExpiry(api, _navigator, _messenger);
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: appThemeMode,
      builder: (_, mode, __) => MaterialApp(
        navigatorKey: _navigator,
        scaffoldMessengerKey: _messenger,
        title: 'OneHub',
        debugShowCheckedModeBanner: false,
        theme: OneHubTheme.light(),
        darkTheme: OneHubTheme.dark(),
        themeMode: mode,
        initialRoute: '/login',
        routes: {
          '/login': (_) => const LoginScreen(),
          '/signup': (_) => const SignupScreen(),
          '/dashboard': (_) => const HomeShell(),
        },
        onGenerateRoute: (settings) {
          // Category browsing (CategoryGridScreen -> SubServiceListScreen) is
          // the normal path into PostRequirementScreen now; these named routes
          // remain as a direct entry point, e.g. from a push notification deep
          // link: Navigator.pushNamed(context, '/post-requirement', arguments: subServiceId).
          if (settings.name == '/post-requirement') {
            final subServiceId = settings.arguments as String;
            return MaterialPageRoute(
                builder: (_) =>
                    PostRequirementScreen(subServiceId: subServiceId));
          }
          if (settings.name == '/bids') {
            final requirementId = settings.arguments as String;
            return MaterialPageRoute(
                builder: (_) => BidListScreen(requirementId: requirementId));
          }
          return null;
        },
      ),
    );
  }
}
