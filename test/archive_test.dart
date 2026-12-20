import 'package:performance_iq/features/career.dart';
import 'package:performance_iq/models/player_record.dart';

import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:performance_iq/core/local.dart';
import 'package:performance_iq/features/scouting.dart';
import 'package:performance_iq/features/lab.dart';
import 'package:performance_iq/team_profile_screen.dart';
import 'package:performance_iq/player_profile_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('archive counts, stable identities and batting aggregates', () async {
    final data = await league();
    expect(data['players'].length, greaterThan(4000));
    expect(data['matches'].length, greaterThan(12000));
    final players = (data['players'] as List)
        .cast<Map<String, dynamic>>()
        .map(PlayerRecord.fromSupabase)
        .toList();
    expect(players.map((p) => p.key).toSet(), hasLength(players.length));
    for (final q in [
      'Virat Kohli',
      'Babar Azam',
      'MS Dhoni',
      'Rohit Sharma',
      'Sachin Tendulkar',
      'Jasprit Bumrah',
      'Shaheen Shah Afridi',
      'Mohammad Rizwan',
      'Shahid Afridi',
      'AB de Villiers',
      'Steve Smith',
      'David Warner',
      'Kane Williamson',
      'Joe Root',
      'Ben Stokes',
      'Rashid Khan',
      'Glenn Maxwell',
      'Travis Head',
      'Jos Buttler',
      'Mitchell Starc',
      'Shakib Al Hasan',
    ]) {
      expect(players.any((p) => p.matches(q)), isTrue, reason: q);
    }
    final v = players.singleWhere((p) => p.key == 'ba607b88');
    for (final q in [
      'Virat Kohli',
      'V Kohli',
      'V. Kohli',
      'Kohli',
      'India',
      'Royal Challengers',
    ]) {
      expect(v.matches(q), isTrue, reason: q);
    }
    final vk = await historyFor(v);
    expect(
      vk.map((r) => r.format),
      containsAll(['T20I', 'Test', 'ODI', 'T20']),
    );
    expect(vk.any((r) => r.event == 'Indian Premier League'), true);
    final ba = await historyFor(
      players.singleWhere((p) => p.key == '8a75e999'),
    );
    expect(ba.any((r) => r.event == 'Pakistan Super League'), true);
    expect(ba.any((r) => r.format == 'ODI'), true);
    expect((await loadTeamAnalytics('India')).wins, greaterThan(0));
    expect((await loadTeamAnalytics('Pakistan')).wins, greaterThan(0));

    final row = (data['ranks'] as List).singleWhere(
      (r) => r['player_id'] == '8a75e999',
    );
    final page = await offline(
      Uri.parse(
        'https://example.org/cricket_matches?select=full_data&limit=3&iq_players=8a75e999',
      ),
    );
    final stats = PlayerFormatStats();
    final games = jsonDecode(page.body) as List;
    expect(games.length, 3);
    for (final g in games) {
      final name = (g['full_data']['info']['registry']['people'] as Map).entries
          .firstWhere((e) => e.value == '8a75e999')
          .key;
      stats.addMatch(
        g['full_data'],
        name,
        matchDate: g['match_date'],
        opposition: '',
      );
    }
    expect(stats.runs, Totals(ba.take(3).toList()).sum(3));
    expect(stats.ballsFaced, Totals(ba.take(3).toList()).sum(4));
    expect(stats.dismissals, Totals(ba.take(3).toList()).sum(5));
    expect(
      await playerAnswer('Babar Azam form'),
      contains('${row["runs"]} runs'),
    );
  });
  test('rankings respect sample sizes, order and pagination', () async {
    final a = await ranking('economy'),
        b = await ranking('economy', offset: 25);
    expect(a.every((r) => r['legal'] >= 30), true);
    expect(a.last['economy'] <= b.first['economy'], true);
    expect(
      a
          .map((r) => r['player_id'])
          .toSet()
          .intersection(b.map((r) => r['player_id']).toSet()),
      isEmpty,
    );
  });
  test('team aggregates and direct meetings', () async {
    final games = (await league())['matches'] as List;
    const name = 'Karachi Kings';
    final row = table(games).singleWhere((t) => t['team'] == name);
    final team = await loadTeamAnalytics(name);
    expect(team.wins, row['wins']);
    final head = games
        .where(
          (g) =>
              g['teams'].contains(name) &&
              g['teams'].contains('Lahore Qalandars'),
        )
        .toList();
    final pair = table(head);
    expect(pair, hasLength(2));
    expect(pair[0]['wins'] + pair[1]['wins'], pair[0]['games']);
  });
}
