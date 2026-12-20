import 'package:performance_iq/core/local.dart';

import 'package:flutter/services.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:performance_iq/main.dart';
import 'package:performance_iq/player_profile_screen.dart';
import 'package:performance_iq/team_profile_screen.dart';
import 'package:performance_iq/features/showcase.dart';
import 'package:performance_iq/features/lab.dart';
import 'package:performance_iq/core/account.dart';
import 'package:performance_iq/models/player_record.dart';

Map<String, dynamic> ball(
  int n, {
  Map<String, dynamic> extras = const {},
  String? out,
}) => {
  'batter': 'A',
  'bowler': 'B',
  'runs': {
    'batter': n,
    'total': n + extras.values.fold<int>(0, (s, v) => s + (v as int)),
  },
  'extras': extras,
  if (out != null)
    'wickets': [
      {'kind': out, 'player_out': 'A'},
    ],
};
Map<String, dynamic> game(List balls) => {
  'info': {
    'teams': ['One', 'Two'],
    'match_type': 'T20',
  },
  'innings': [
    {
      'team': 'One',
      'overs': [
        {'over': 0, 'deliveries': balls},
      ],
    },
  ],
};
PlayerFormatStats stats(String name, List balls) =>
    PlayerFormatStats()
      ..addMatch(game(balls), name, matchDate: null, opposition: 'Two');
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await league();
    final f = File('assets/Inter.ttf');
    if (f.existsSync()) {
      await (FontLoader('Inter')
            ..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync()))))
          .load();
    }
  });

  test('batting average, strike rate, extras and retirement', () {
    final a = stats('A', [
      ball(4),
      ball(0, extras: {'wides': 1}),
      ball(2, extras: {'noballs': 1}),
      ball(0, out: 'run out'),
    ]);
    expect(a.battingAverage, '6.00');
    expect(a.battingStrikeRate, '200.00');
    expect(a.fours, 1);
    expect(stats('A', [ball(0, out: 'retired hurt')]).dismissals, 0);
  });
  test('bowling excludes byes, illegal deliveries and run outs', () {
    final b = stats('B', [
      ball(0, extras: {'byes': 4}),
      ball(0, extras: {'wides': 1}),
      ball(1, extras: {'noballs': 1}),
      ball(0, out: 'run out'),
      ball(0, out: 'caught and bowled'),
    ]);
    expect(b.wickets, 1);
    expect(b.catches, 1);
    expect(b.overs, '0.3');
    expect(b.economy, '6.00');
    expect(b.bowlingAverage, '3.00');
    expect(b.bowlingStrikeRate, '3.00');
  });
  test('decisive results and missing data', () {
    expect(
      (TeamAnalytics()
            ..wins = 3
            ..losses = 1
            ..ties = 3
            ..noResults = 2)
          .winRate,
      '75.0%',
    );
    expect(PlayerFormatStats().battingAverage, '—');
    expect(PlayerRecord.fromSupabase({}).name, 'Unknown player');
  });
  test('report includes actual innings and credited wickets', () {
    final text = report(game([ball(6), ball(0, out: 'bowled')]));
    expect(text, contains('A • 6 runs'));
    expect(text, contains('B • 1 wickets'));
  });
  test('guest favorites survive reload', () async {
    SharedPreferences.setMockInitialValues({});
    final a = Account(null)
      ..data = {
        'players': ['A'],
      };
    await a.save();
    final b = Account(null);
    await b.load();
    expect(b.data['players'], ['A']);
  });
  testWidgets('narrow phone onboarding, validation, guest and tabs', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(const PerformanceIqApp());
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
    for (final label in [
      'Next',
      'Next',
      'Next',
      'Get started',
      'Sign in',
      'Continue as guest',
      'Players',
      'Matches',
      'Compare',
      'Saved',
    ]) {
      final f = find.text(label).last;
      await t.ensureVisible(f);
      debugPrint('Testing $label');
      await t.tap(f);
      await t.runAsync(
        () async => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await t.pumpAndSettle();
      if (label == 'Sign in') {
        expect(find.text('Enter a valid email address'), findsOneWidget);
      }
      expect(t.takeException(), isNull, reason: label);
      if (label == 'Players') {
        final field = find.byType(TextField).first;
        await t.enterText(field, 'V. Kohli');
        await t.pump(const Duration(milliseconds: 350));
        expect(find.text('Virat Kohli'), findsOneWidget);
        await t.ensureVisible(find.text('Virat Kohli'));
        await t.tap(find.text('Virat Kohli'));
        await t.pump();
        await t.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        await t.pumpAndSettle();
        expect(find.text('Also listed as V Kohli'), findsOneWidget);
        await t.tap(find.byTooltip('Favorite'));
        await t.pumpAndSettle();
        await t.tap(find.text('Batting'));
        await t.pumpAndSettle();
        expect(find.text('HS'), findsWidgets);
        await t.pageBack();
        await t.pumpAndSettle();
        await t.enterText(field, 'babar azam');
        await t.pump(const Duration(milliseconds: 350));
        expect(find.text('Babar Azam'), findsOneWidget);
      }
      if (label == 'Saved') {
        final reloaded = Account(null);
        await reloaded.load();
        expect(reloaded.data['players'], contains('ba607b88'));
        expect(find.text('Virat Kohli'), findsOneWidget);
      }
    }
  });
  testWidgets('photo fallback', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlayerAvatar(PlayerRecord.fromSupabase({'name': 'R Sharma'})),
        ),
      ),
    );
    expect(find.text('RS'), findsOneWidget);
  });
}
