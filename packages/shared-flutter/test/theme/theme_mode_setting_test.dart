import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onehub_shared/onehub_shared.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  late Map<String, String> stored;
  late bool fail;

  setUp(() {
    stored = {};
    fail = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (fail) throw PlatformException(code: 'broken');
      final args = call.arguments as Map;
      final key = args['key'] as String;
      switch (call.method) {
        case 'read':
          return stored[key];
        case 'write':
          stored[key] = args['value'] as String;
      }
      return null;
    });
  });

  test('starts on dark', () {
    expect(ThemeModeSetting().value, ThemeMode.dark);
  });

  test('saves a choice and reads it back', () async {
    await ThemeModeSetting().choose(ThemeMode.light);
    expect(stored['theme_mode'], 'light');

    final next = ThemeModeSetting();
    await next.load();
    expect(next.value, ThemeMode.light);
  });

  test('a missing or unknown value keeps dark', () async {
    final setting = ThemeModeSetting();
    await setting.load();
    expect(setting.value, ThemeMode.dark);
    expect(ThemeModeSetting.parse('purple'), ThemeMode.dark);
    expect(ThemeModeSetting.parse('system'), ThemeMode.system);
  });

  test('a storage failure keeps the choice for this run', () async {
    fail = true;
    final setting = ThemeModeSetting(storage: const FlutterSecureStorage());
    await setting.load();
    expect(setting.value, ThemeMode.dark);
    await setting.choose(ThemeMode.system);
    expect(setting.value, ThemeMode.system);
  });

  testWidgets('glows show in both themes', (tester) async {
    Future<void> pump(ThemeData theme) => tester.pumpWidget(MaterialApp(
        theme: theme,
        home: const Scaffold(
            body: PageGlow(child: GlowCard(child: Text('card'))))));

    for (final theme in [OneHubTheme.dark(), OneHubTheme.light()]) {
      await pump(theme);
      final gradients = tester
          .widgetList<DecoratedBox>(find.byType(DecoratedBox))
          .where((b) =>
              b.decoration is BoxDecoration &&
              (b.decoration as BoxDecoration).gradient is RadialGradient);
      expect(gradients.length, 3,
          reason: 'two page glows and one card glow in ${theme.brightness}');
    }
  });
}
