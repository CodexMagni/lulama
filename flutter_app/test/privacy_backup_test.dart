import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/core/theme/aura.dart';
import 'package:lulama/data/repositories/backup_file.dart';
import 'package:lulama/data/repositories/settings_repository.dart';
import 'package:lulama/features/settings/settings_section_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _backup({Object? db, Object? settings, Object? tag = 1}) => jsonEncode({
      'lulama_backup': tag,
      'created': '2026-12-01T10:00:00.000',
      'settings': settings ?? const AppSettings().copyWith(palette: 'ocean').toJson(),
      'db': db ??
          {
            'playlists': [
              {'id': 1, 'name': 'Run'},
            ],
            'lyrics': [],
            'play_history': [
              {'track_id': 1},
              {'track_id': 2},
            ],
          },
    });

void main() {
  group('backup files are checked in full before anything is replaced', () {
    test('a good backup is read with its settings and a summary', () {
      final b = parseBackup(_backup());
      expect(b.settings.palette, 'ocean');
      expect(b.playlists, 1);
      expect(b.listens, 2);
      expect(b.summary, '1 playlist · 0 songs with lyrics · 2 listens · settings');
      expect(b.created, DateTime(2026, 12, 1, 10));
    });

    test('not JSON, not a LULAMA file, incomplete or damaged: refused', () {
      for (final (raw, words) in [
        ('hello', "can't be read"),
        (jsonEncode({'x': 1}), "isn't a LULAMA backup"),
        (_backup(tag: 2), "isn't a LULAMA backup"),
        (jsonEncode({'lulama_backup': 1, 'db': {}}), 'incomplete'),
        (_backup(db: {'playlists': 'oops'}), 'damaged'),
        (_backup(db: {'playlists': [1, 2]}), 'damaged'),
      ]) {
        expect(() => parseBackup(raw), throwsA(isA<FormatException>().having((e) => e.message, 'message', contains(words))), reason: raw);
      }
    });
  });

  testWidgets('restoring asks first and shows what the file holds', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final b = parseBackup(_backup());
    bool? answer;
    await tester.pumpWidget(ProviderScope(
      overrides: [prefsProvider.overrideWithValue(prefs)],
      child: MaterialApp(
        home: AuraScope(
          colors: AuraColors.monochrome(),
          child: Builder(builder: (context) => Scaffold(body: Center(child: TextButton(onPressed: () async => answer = await confirmRestore(context, b), child: const Text('go'))))),
        ),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text('Restore this backup?'), findsOneWidget);
    expect(find.text(b.summary), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('restore-cancel')));
    await tester.pumpAndSettle();
    expect(answer, isFalse);
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('restore-ok')));
    await tester.pumpAndSettle();
    expect(answer, isTrue);
  });

  test('privacy: no internet permission and no Android cloud backup', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, isNot(contains('android.permission.INTERNET')));
    expect(manifest, contains('android:allowBackup="false"'));
    final pubspec = File('pubspec.yaml').readAsStringSync();
    // Whole package names at the start of a dependency line.
    final network = RegExp(r'^\s+(http|dio|firebase_\w+|\w*analytics\w*|sentry\w*|google_mobile_ads|amplitude\w*|mixpanel\w*):', multiLine: true);
    expect(network.allMatches(pubspec).map((m) => m.group(1)), isEmpty);
  });
}
