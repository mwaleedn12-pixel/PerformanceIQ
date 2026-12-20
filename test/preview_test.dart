import 'package:performance_iq/core/local.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:performance_iq/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Preview guest journey', (t) async {
    await t.runAsync(league);
    SharedPreferences.setMockInitialValues({});
    final key = GlobalKey();
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/Inter.ttf'))).load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    Future<void> capture(String name) async {
      expect(t.takeException(), isNull, reason: name);
      if (!const bool.fromEnvironment('PREVIEW')) return;
      await t.runAsync(() async {
        final b =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 2);
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory('build/screenshots').createSync(recursive: true);
        File(
          'build/screenshots/$name.png',
        ).writeAsBytesSync(data!.buffer.asUint8List());
        img.dispose();
      });
    }

    Future<void> tap(String label) async {
      if (find.text(label).evaluate().isEmpty) {
        await t.scrollUntilVisible(
          find.text(label),
          300,
          scrollable: find.byType(Scrollable).first,
          maxScrolls: 12,
        );
      }
      final target = find.text(label).last;
      await t.ensureVisible(target);
      await t.pumpAndSettle();
      debugPrint('Opening $label');
      await t.tap(target);
      await t.pump();
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 180)),
      );
      await t.pumpAndSettle();
    }

    await t.pumpWidget(
      RepaintBoundary(key: key, child: const PerformanceIqApp()),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 1050));
    await capture('splash');
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    await capture('onboarding');
    for (final label in ['Next', 'Next', 'Next', 'Get started']) {
      await tap(label);
    }
    await capture('login');
    await tap('Create account');
    await capture('registration');
    await tap('Continue as guest');
    await t.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await t.pumpAndSettle();
    await capture('home');
    await tap('Players');
    await capture('directory');
    final search = find.byType(TextField).first;
    await t.enterText(search, 'no-body-9999');
    await t.pump(const Duration(milliseconds: 350));
    expect(find.text('No players match those filters'), findsOneWidget);
    await t.enterText(search, 'bAbAr');
    await t.pump(const Duration(milliseconds: 350));
    expect(find.text('Babar Azam'), findsOneWidget);
    await tap('Babar Azam');
    await capture('player');
    await tap('Analysis');
    await tap('Pressure performance');
    await capture('pressure');
    await t.pageBack();
    await t.pumpAndSettle();
    await tap('Predictions');
    await tap('Generate prediction');
    await capture('predictions');
    await t.pageBack();
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    await tap('Home');
    final match = find.byIcon(Icons.sports_cricket_rounded).last;
    await t.ensureVisible(match);
    await t.pumpAndSettle();
    await t.tap(match);
    await t.pump();
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await t.pumpAndSettle();
    await capture('match');
    await tap('Generate report');
    await capture('report');
    await tap('Save');
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    await tap('Compare');
    await capture('compare');
    await tap('Scouting lab');
    await capture('scouting');
    await t.pageBack();
    await t.pumpAndSettle();
    await tap('Player comparison');
    await capture('players');
    await tap('Explore batter vs bowler matchup');
    await capture('matchup');
    await t.pageBack();
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    await tap('Team comparison');
    await capture('teams');
    await t.pageBack();
    await t.pumpAndSettle();
    await tap('Rankings');
    await capture('rankings');
    await t.pageBack();
    await t.pumpAndSettle();
    await tap('Home');
    await tap('Ask the analyst');
    await tap('Babar Azam form');
    await capture('analyst');
    await t.pageBack();
    await t.pumpAndSettle();
    await tap('Saved');
    await capture('profile');
    await t.ensureVisible(find.text('Light theme'));
    await t.pumpAndSettle();
    await capture('settings');
    await tap('Light theme');
    await capture('light');
    expect(find.text('Light theme'), findsOneWidget);
  }, skip: !const bool.fromEnvironment('PREVIEW'));
}
