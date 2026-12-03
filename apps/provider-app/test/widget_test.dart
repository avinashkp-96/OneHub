import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onehub_provider/features/auth/signup_screen.dart';
import 'package:onehub_provider/main.dart';
import 'package:onehub_shared/onehub_shared.dart';

void main() {
  testWidgets('renders the login screen on launch', (tester) async {
    await tester.pumpWidget(const OneHubProviderApp());
    expect(find.text('OneHub for Providers'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
    expect(find.text('MOBILE NUMBER OR EMAIL'), findsOneWidget);
  });

  testWidgets('follows the theme chosen in Settings', (tester) async {
    addTearDown(() => appThemeMode.value = ThemeMode.dark);
    await tester.pumpWidget(const OneHubProviderApp());
    ThemeMode mode() =>
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode!;
    expect(mode(), ThemeMode.dark);

    appThemeMode.value = ThemeMode.light;
    await tester.pump();
    expect(mode(), ThemeMode.light);
  });

  testWidgets('opens signup by its route name', (tester) async {
    final client = ApiClient(baseUrl: 'https://example.test');
    await tester.pumpWidget(OneHubProviderApp(client: client));
    tester.state<NavigatorState>(find.byType(Navigator)).pushNamed('/signup');
    // Signup's category list shows a looping spinner, so pump frames rather
    // than settle.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(SignupScreen), findsOneWidget);
    expect(find.text('Login'), findsNothing);
  });

  test('a web address opens its page, signup with login underneath', () {
    const app = OneHubProviderApp();
    List<String?> names(String path) =>
        app.initialRoutes(path).map((r) => r.settings.name).toList();

    expect(names('/signup'), ['/login', '/signup']);
    expect(names('/login'), ['/login']);
    expect(names('/dashboard'), ['/dashboard']);
    expect(names('/'), ['/login']);
    expect(names('/no-such-page'), ['/login']);
  });

  testWidgets('back from signup opened by address returns to login',
      (tester) async {
    tester.binding.platformDispatcher.defaultRouteNameTestValue = '/signup';
    addTearDown(
        tester.binding.platformDispatcher.clearDefaultRouteNameTestValue);
    await tester.pumpWidget(
        OneHubProviderApp(client: ApiClient(baseUrl: 'https://example.test')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(SignupScreen), findsOneWidget);

    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(SignupScreen), findsNothing);
    expect(find.text('MOBILE NUMBER OR EMAIL'), findsOneWidget);
  });

  testWidgets('an unknown route name opens login', (tester) async {
    await tester.pumpWidget(const OneHubProviderApp());
    tester.state<NavigatorState>(find.byType(Navigator)).pushNamed('/nope');
    await tester.pumpAndSettle();
    expect(find.text('MOBILE NUMBER OR EMAIL'), findsOneWidget);
  });

  testWidgets('wires the API client to send an expired session to login',
      (tester) async {
    final client = ApiClient(baseUrl: 'https://example.test');
    await tester.pumpWidget(OneHubProviderApp(client: client));
    tester.state<NavigatorState>(find.byType(Navigator)).push(
        MaterialPageRoute(builder: (_) => const Text('SIGNED-IN PAGE')));
    await tester.pumpAndSettle();

    client.onSessionExpired!();
    await tester.pumpAndSettle();

    expect(find.text('SIGNED-IN PAGE'), findsNothing);
    expect(find.text('Login'), findsOneWidget);
    expect(find.text(sessionExpiredMessage), findsOneWidget);
  });
}
