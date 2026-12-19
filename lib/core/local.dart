import 'dart:convert';
import 'dart:io';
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
  int offset,
) async {
  final list = ((await league())['ranks'] as List)
      .cast<Map<String, dynamic>>()
      .where(
        (r) =>
            r[metric] != null &&
            r['matches'] >= minimum &&
            (!['strike_rate', 'average'].contains(metric) ||
                r['balls'] >= 30) &&
            (metric != 'economy' || r['legal'] >= 30),
      )
      .toList();
  list.sort((a, b) {
    final order = (a[metric] as num).compareTo(b[metric]);
    return order == 0
        ? (a['player_id'] as String).compareTo(b['player_id'])
        : metric == 'economy'
        ? order
        : -order;
  });
  return list.skip(offset).take(25).toList();
}
