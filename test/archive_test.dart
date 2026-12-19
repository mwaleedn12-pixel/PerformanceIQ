import 'dart:typed_data' show Endian;
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:performance_iq/core/local.dart';
import 'package:performance_iq/features/scouting.dart';
import 'package:performance_iq/features/lab.dart';
import 'package:performance_iq/team_profile_screen.dart';
import 'package:performance_iq/player_profile_screen.dart';
import 'package:flutter/services.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('archive counts, stable identities and batting aggregates', () async {
    final data = await league();
    expect(data['players'], hasLength(460));
    expect(data['matches'], hasLength(357));
    final row = (data['ranks'] as List).singleWhere(
      (r) => r['player_id'] == '8a75e999',
    );
    final page = await offline(
      Uri.parse(
        'https://example.org/cricket_matches?select=full_data&limit=500&iq_players=8a75e999',
      ),
    );
    final stats = PlayerFormatStats();
    final games = jsonDecode(page.body) as List;
    expect(games.length, row['matches']);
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
    expect(stats.runs, row['runs']);
    expect(stats.ballsFaced, row['balls']);
    expect(stats.dismissals, row['outs']);
    expect(
      await playerAnswer('Babar Azam form'),
      contains('${stats.runs} runs'),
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
  test('GLB magic and length for each kit', () async {
    for (final color in ['green', 'gold', 'blue']) {
      final bytes = await rootBundle.load('assets/models/generic/$color.glb');
      expect(bytes.getUint32(0, Endian.little), 0x46546c67);
      expect(bytes.getUint32(8, Endian.little), bytes.lengthInBytes);
    }
  });
}
