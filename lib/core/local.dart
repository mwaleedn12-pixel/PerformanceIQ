import 'package:flutter/foundation.dart' show compute;
import 'dart:convert';
import 'inflate_native.dart' if (dart.library.js_interop) 'inflate_web.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

Future<Map<String, dynamic>>? _data;
Future<Map<String, dynamic>> league() => _data ??= loadIndex();
Future<Map<String, dynamic>> loadIndex() async {
  try {
    final bytes = await rootBundle.load('assets/league.gz');
    return await compute(decodeIndex, Uint8List.sublistView(bytes));
  } catch (_) {
    _data = null;
    rethrow;
  }
}

Map<String, dynamic> decodeIndex(Uint8List bytes) =>
    jsonDecode(utf8.decode(inflateArchive(bytes))) as Map<String, dynamic>;

Future<Map<String, dynamic>> card(Map game) async {
  final [part, start, size] = game['card'] as List;
  final bytes = await rootBundle.load('assets/cards/$part.bin');
  return decodeIndex(Uint8List.sublistView(bytes, start, start + size));
}

String flag(String team) =>
    const {
      'India': '🇮🇳',
      'Pakistan': '🇵🇰',
      'Australia': '🇦🇺',
      'Sri Lanka': '🇱🇰',
      'South Africa': '🇿🇦',
      'Zimbabwe': '🇿🇼',
      'Bangladesh': '🇧🇩',
      'New Zealand': '🇳🇿',
      'Afghanistan': '🇦🇫',
      'England': '🏴󠁧󠁢󠁥󠁮󠁧󠁿',
      'West Indies': '🏏',
      'Ireland': '🇮🇪',
      'Netherlands': '🇳🇱',
      'Canada': '🇨🇦',
      'United States of America': '🇺🇸',
      'Nepal': '🇳🇵',
      'United Arab Emirates': '🇦🇪',
      'Namibia': '🇳🇦',
    }[team] ??
    '🏏';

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
        if (ids != null && !ids.every((r['ids'] as List).contains)) {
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
  final items = <Map>[];
  for (final r in page) {
    if (!matches) {
      items.add(r);
      continue;
    }
    final meta = Map.of(r)
      ..remove('card')
      ..remove('ids')
      ..remove('scores');
    if (detail) meta['full_data'] = await card(r);
    items.add(meta);
  }
  final body = items.map(jsonEncode).join(',');
  return http.Response(
    '[$body]',
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

Future<List<Map<String, dynamic>>> offlineRanks(
  String metric,
  int minimum,
  int offset, [
  String? format,
]) async {
  final source = format == null
      ? await league()
      : decodeIndex(
          Uint8List.sublistView(
            await rootBundle.load('assets/cards/rank-$format.gz'),
          ),
        );
  final list = (source['ranks'] as List)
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
