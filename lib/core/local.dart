import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

Future<Map<String, dynamic>>? _data;
Future<Map<String, dynamic>> league() => _data ??= rootBundle
    .load('assets/league.gz')
    .then(
      (bytes) =>
          jsonDecode(utf8.decode(gzip.decode(Uint8List.sublistView(bytes))))
              as Map<String, dynamic>,
    );
Future<http.Response> offline(Uri uri) async {
  final store = await league();
  final params = uri.queryParameters;
  final detail = params['select']!.contains('full_data');
  final matches = uri.path.endsWith('cricket_matches');
  final rows = (store[matches ? 'matches' : 'players'] as List)
      .cast<Map<String, dynamic>>();
  final filter = params['teams'];
  final ids = params['iq_players']?.split(',');
  final mid = params['match_id'];
  final page = rows
      .where((r) {
        if (ids != null &&
            !(r['lines'] as List).any((l) => ids.contains(l['player_id']))) {
          return false;
        }
        if (mid != null && mid != 'eq.${r["match_id"]}') return false;
        if (filter != null &&
            !(r['teams'] as List).any((t) => filter.contains(jsonEncode(t)))) {
          return false;
        }
        return true;
      })
      .skip(int.parse(params['offset'] ?? '0'))
      .take(int.parse(params['limit']!));
  final body = page
      .map((r) {
        if (!matches) return jsonEncode(r);
        final meta = Map.of(r)
          ..remove('blob')
          ..remove('lines');
        final s = jsonEncode(meta);
        return detail
            ? '${s.substring(0, s.length - 1)},"full_data":${utf8.decode(gzip.decode(base64Decode(r["blob"])))}}'
            : s;
      })
      .join(',');
  return http.Response(
    '[$body]',
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

Future<List<Map<String, dynamic>>> offlineRanks(
  String metric,
  int minimum,
  int offset, {
  String? format,
  String? event,
  String? season,
  String? fromDate,
  String? throughDate,
}) async {
  final archive = await league();
  final playerNames = {
    for (final player
        in (archive['players'] as List).cast<Map<String, dynamic>>())
      player['player_id'].toString(): player['name']?.toString() ?? '',
  };
  final games = ((archive['matches'] as List))
      .cast<Map<String, dynamic>>()
      .where((game) {
        final date = game['match_date']?.toString() ?? '';
        return (format == null || game['match_type'] == format) &&
            (event == null || game['event_name'] == event) &&
            (season == null || game['season']?.toString() == season) &&
            (fromDate == null || date.compareTo(fromDate) >= 0) &&
            (throughDate == null || date.compareTo(throughDate) <= 0);
      });
  final totals = <String, Map<String, dynamic>>{};
  for (final game in games) {
    final date = game['match_date']?.toString() ?? '';
    final matchId = game['match_id'];
    for (final line in (game['lines'] as List).cast<Map<String, dynamic>>()) {
      final id = line['player_id']?.toString();
      if (id == null) continue;
      final row = totals.putIfAbsent(
        id,
        () => {
          'player_id': id,
          'name': playerNames[id] ?? '',
          'matches': 0,
          'runs': 0,
          'wickets': 0,
          'outs': 0,
          'balls': 0,
          'legal': 0,
          'conceded': 0,
          'fours': 0,
          'sixes': 0,
          'catches': 0,
          '_scores': <Map<String, dynamic>>[],
        },
      );
      row['matches'] = (row['matches'] as int) + 1;
      for (final key in [
        'runs',
        'wickets',
        'outs',
        'balls',
        'legal',
        'conceded',
        'fours',
        'sixes',
        'catches',
      ]) {
        row[key] = (row[key] as int) + ((line[key] as num?)?.toInt() ?? 0);
      }
      if ((line['balls'] as num? ?? 0) > 0) {
        (row['_scores'] as List<Map<String, dynamic>>).add({
          'date': date,
          'match_id': matchId,
          'runs': line['runs'] as num? ?? 0,
        });
      }
    }
  }
  final list = <Map<String, dynamic>>[];
  for (final row in totals.values) {
    if ((row['matches'] as int) < minimum ||
        ((metric == 'strike_rate' || metric == 'average') &&
            (row['balls'] as int) < 30) ||
        (metric == 'economy' && (row['legal'] as int) < 30)) {
      continue;
    }
    final runs = row['runs'] as int;
    final balls = row['balls'] as int;
    final outs = row['outs'] as int;
    final legal = row['legal'] as int;
    row['average'] = outs == 0 ? null : runs / outs;
    row['strike_rate'] = balls == 0 ? null : 100 * runs / balls;
    row['economy'] = legal == 0 ? null : 6 * (row['conceded'] as int) / legal;
    final scores = (row.remove('_scores') as List<Map<String, dynamic>>)
      ..sort((a, b) {
        final dateOrder = (b['date'] as String).compareTo(a['date'] as String);
        return dateOrder == 0
            ? (b['match_id'] as num).compareTo(a['match_id'] as num)
            : dateOrder;
      });
    final recent = scores.take(5).map((score) => score['runs'] as num).toList();
    row['recent'] = recent.isEmpty
        ? null
        : recent.reduce((a, b) => a + b) / recent.length;
    final values = scores
        .map((score) => (score['runs'] as num).toDouble())
        .toList();
    if (values.length < 5 || values.reduce((a, b) => a + b) <= 0) {
      row['consistency'] = null;
    } else {
      final mean = values.reduce((a, b) => a + b) / values.length;
      final variance =
          values.fold<double>(
            0,
            (sum, value) => sum + (value - mean) * (value - mean),
          ) /
          values.length;
      row['consistency'] = 100 / (1 + math.sqrt(variance) / mean);
    }
    if (row[metric] != null) list.add(row);
  }
  list.sort((a, b) {
    final order = (a[metric] as num).compareTo(b[metric]);
    return order == 0
        ? (a['name'] as String).compareTo(b['name'] as String)
        : metric == 'economy'
        ? order
        : -order;
  });
  return list.skip(offset).take(25).toList();
}

Future<List<Map<String, dynamic>>> offlineTeamRanks(
  String metric,
  int minimum,
  int offset, {
  String? format,
  String? event,
  String? season,
  String? fromDate,
  String? throughDate,
}) async {
  final games = ((await league())['matches'] as List)
      .cast<Map<String, dynamic>>()
      .where((game) {
        final date = game['match_date']?.toString() ?? '';
        return (format == null || game['match_type'] == format) &&
            (event == null || game['event_name'] == event) &&
            (season == null || game['season']?.toString() == season) &&
            (fromDate == null || date.compareTo(fromDate) >= 0) &&
            (throughDate == null || date.compareTo(throughDate) <= 0);
      });
  final totals = <String, Map<String, dynamic>>{};
  for (final game in games) {
    final teams = (game['teams'] as List?)?.cast<String>() ?? const <String>[];
    final winner = game['winner']?.toString();
    if (winner == null || !teams.contains(winner)) continue;
    for (final team in teams) {
      final row = totals.putIfAbsent(
        team,
        () => {'team': team, 'matches': 0, 'wins': 0},
      );
      row['matches'] = (row['matches'] as int) + 1;
      if (team == winner) row['wins'] = (row['wins'] as int) + 1;
    }
  }
  final list = totals.values
      .where((row) => (row['matches'] as int) >= minimum)
      .map((row) {
        row['win_rate'] = 100 * (row['wins'] as int) / (row['matches'] as int);
        return row;
      })
      .toList();
  list.sort((a, b) {
    final order = (a[metric] as num).compareTo(b[metric] as num);
    return order == 0
        ? (a['team'] as String).compareTo(b['team'] as String)
        : -order;
  });
  return list.skip(offset).take(25).toList();
}
