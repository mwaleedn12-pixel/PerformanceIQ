import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:performance_iq/core/local.dart';
import 'package:performance_iq/core/design.dart';
import 'package:performance_iq/features/showcase.dart';
import 'package:performance_iq/models/player_record.dart';
import 'package:performance_iq/models/match_record.dart';
import 'package:performance_iq/match_detail_screen.dart';
import 'package:performance_iq/team_profile_screen.dart';
import 'package:performance_iq/player_comparison_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Map data;
  late List<PlayerRecord> players;
  setUpAll(() async {
    data = await league();
    await PlayerImageService.load();
    players = (data['players'] as List)
        .cast<Map<String, dynamic>>()
        .map(PlayerRecord.fromSupabase)
        .toList();
  });
  testWidgets('India, Pakistan, international scorecard and ODI comparison', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => t.binding.setSurfaceSize(null));
    light.value = true;
    Future<void> show(Widget w) async {
      await t.pumpWidget(
        MaterialApp(key: UniqueKey(), theme: AppTheme.build(true), home: w),
      );
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)),
      );
      await t.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 10),
      );
      expect(t.takeException(), isNull);
    }

    for (final c in ['India', 'Pakistan']) {
      await show(
        TeamProfileScreen(
          teamName: c,
          squad: players.where((p) => p.teams.contains(c)).toList(),
        ),
      );
      expect(find.textContaining(c), findsWidgets);
      expect(find.text('MATCH RECORD'), findsOneWidget);
    }
    final m = MatchRecord.fromSupabase(
      (data['matches'] as List).firstWhere(
        (g) =>
            g['international'] &&
            g['winner'] != null &&
            g['match_type'] == 'ODI',
      ),
    );
    await show(MatchDetailScreen(match: m));
    expect(find.text('BATTING'), findsWidgets);
    final a = players.singleWhere((p) => p.key == 'ba607b88'),
        b = players.singleWhere((p) => p.key == '8a75e999');
    await show(
      PlayerComparisonScreen(players: players, firstPlayer: a, secondPlayer: b),
    );
    expect(find.text(a.name), findsOneWidget);
    expect(find.text(b.name), findsOneWidget);
    await t.tap(find.text('All formats').first);
    await t.pumpAndSettle();
    await t.tap(find.text('ODI').last);
    await t.pumpAndSettle();
    expect(find.text('Available matches'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
