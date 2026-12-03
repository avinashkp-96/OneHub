import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onehub_customer/main.dart';
import 'package:onehub_shared/onehub_shared.dart';

void main() {
  testWidgets('renders the login screen on launch', (tester) async {
    await tester.pumpWidget(const OneHubCustomerApp());
    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
    expect(find.text('MOBILE NUMBER OR EMAIL'), findsOneWidget);
  });

  testWidgets('follows the theme chosen in Settings', (tester) async {
    addTearDown(() => appThemeMode.value = ThemeMode.dark);
    await tester.pumpWidget(const OneHubCustomerApp());
    ThemeMode mode() =>
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode!;
    expect(mode(), ThemeMode.dark);

    appThemeMode.value = ThemeMode.light;
    await tester.pumpAndSettle(); // the theme change animates
    expect(mode(), ThemeMode.light);
    expect(Theme.of(tester.element(find.text('Welcome Back'))).brightness,
        Brightness.light);
  });
}
