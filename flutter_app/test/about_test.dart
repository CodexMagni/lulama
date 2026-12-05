import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lulama/app/app_info.dart';
import 'package:lulama/data/repositories/library_repository.dart';
import 'package:lulama/data/repositories/settings_repository.dart';
import 'package:lulama/data/sources/media_scanner.dart';
import 'package:lulama/features/settings/about_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoMailApp extends MediaScanner {
  final sent = <String>[];
  @override
  Future<bool> sendEmail(String to, String subject) async {
    sent.add('$to|$subject');
    return false;
  }
}

void main() {
  test('About shows the same version as pubspec.yaml', () {
    final line = File('pubspec.yaml').readAsLinesSync().firstWhere((l) => l.startsWith('version:'));
    expect(line.trim(), 'version: ${AppInfo.version}+${AppInfo.build}');
  });

  testWidgets('About: version, privacy, feedback fallback and licences', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final scanner = _NoMailApp();
    final container = ProviderContainer(overrides: [
      prefsProvider.overrideWithValue(prefs),
      scannerProvider.overrideWithValue(scanner),
    ]);
    addTearDown(container.dispose);
    final router = GoRouter(initialLocation: '/about', routes: [
      GoRoute(path: '/about', builder: (_, _) => const AboutScreen()),
      GoRoute(path: '/permissions', builder: (_, _) => const Scaffold(body: Text('Permissions page'))),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Version ${AppInfo.version} (${AppInfo.build})'), findsOneWidget);
    expect(find.textContaining('never connects to the internet'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Open-source licences'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open-source licences'));
    await tester.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
    Navigator.of(tester.element(find.byType(LicensePage))).pop();
    await tester.pumpAndSettle();

    // No email app: the address is copied and the user is told.
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.ensureVisible(find.text('Send feedback'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send feedback'));
    await tester.pumpAndSettle();
    expect(scanner.sent.single, startsWith('${AppInfo.supportEmail}|LULAMA ${AppInfo.version}'));
    expect(copied, AppInfo.supportEmail);
    expect(find.textContaining('Address copied'), findsOneWidget);
  });
}
