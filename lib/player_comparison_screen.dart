import 'features/lab.dart';
import 'features/showcase.dart';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'core/archive.dart' as http;

import 'batter_bowler_matchup_screen.dart';
import 'core/supabase_config.dart';
import 'models/player_record.dart';
import 'player_profile_screen.dart' show PlayerFormatStats;

const _compareLime = Color(0xFF00D4FF);
const _compareBlue = Color(0xFF65C9D5);

const _compareMuted = Color(0xFF94A3B8);

class PlayerComparisonScreen extends StatefulWidget {
  const PlayerComparisonScreen({
    super.key,
    required this.players,
    required this.firstPlayer,
    required this.secondPlayer,
  });

  final List<PlayerRecord> players;
  final PlayerRecord firstPlayer;
  final PlayerRecord secondPlayer;

  @override
  State<PlayerComparisonScreen> createState() => _PlayerComparisonScreenState();
}

class _PlayerComparisonScreenState extends State<PlayerComparisonScreen> {
  late PlayerRecord _first;
  late PlayerRecord _second;
  late Future<List<Map<String, dynamic>>> _matchesFuture;
  String _format = 'All formats';
  String _period = 'All time';

  @override
  void initState() {
    super.initState();
    _first = widget.firstPlayer;
    _second = widget.secondPlayer;
    _matchesFuture = _loadMatches();
  }

  Future<List<Map<String, dynamic>>> _loadMatches() async {
    final teams = {..._playerTeams(_first), ..._playerTeams(_second)}.toList();
    if (teams.isEmpty) {
      throw StateError(
        'Team history is not available for one or both players.',
      );
    }
    final rows = <Map<String, dynamic>>[];
    var offset = 0;
    while (true) {
      final filter = 'ov.{${teams.map(_quoteArrayValue).join(',')}}';
      final uri = Uri.parse('${SupabaseConfig.url}/rest/v1/cricket_matches')
          .replace(
            queryParameters: {
              'select': 'match_id,match_date,match_type,teams,full_data',
              'teams': filter,
              'order': 'match_date.desc,match_id.desc',
              if (!SupabaseConfig.isConfigured &&
                  [_first, _second].every((p) => p.playerId != null))
                'iq_players': [
                  _first,
                  _second,
                ].map((p) => p.playerId).join(','),
              'limit': '500',
              'offset': '$offset',
            },
          );
      final response = await http.get(
        uri,
        headers: {
          'apikey': SupabaseConfig.publishableKey,
          'Accept': 'application/json',
        },
      );
      if (response.statusCode != 200) {
        throw StateError(
          'Player comparison request returned ${response.statusCode}.',
        );
      }
      final page = (jsonDecode(response.body) as List<dynamic>)
          .cast<Map<String, dynamic>>();
      rows.addAll(page);
      if (page.length < 500) break;
      offset += 500;
    }
    return rows;
  }

  List<String> _playerTeams(PlayerRecord player) => player.teams.isNotEmpty
      ? player.teams
      : player.team.split(', ').where((team) => team.isNotEmpty).toList();

  String _quoteArrayValue(String value) =>
      '"${value.replaceAll(r'\', r'\\').replaceAll('"', r'\"')}"';

  Future<void> _choosePlayer({required bool first}) async {
    final selected = await showModalBottomSheet<PlayerRecord>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (context) => _PlayerPickerSheet(
        players: widget.players,
        excluded: first ? _second.name : _first.name,
      ),
    );
    if (selected == null || !mounted) return;
    setState(() {
      if (first) {
        _first = selected;
      } else {
        _second = selected;
      }
      _matchesFuture = _loadMatches();
    });
  }

  void _openMatchupExplorer() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BatterBowlerMatchupScreen(
          players: widget.players,
          initialBatter: _first,
          initialBowler: _second,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      title: const Text('Player comparison', style: TextStyle(fontSize: 15)),
    ),
    body: SafeArea(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _matchesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: _compareLime),
            );
          }
          if (snapshot.hasError) return _errorState(snapshot.error.toString());
          final rows = snapshot.data ?? const <Map<String, dynamic>>[];
          final formats = {'All formats', ...rows.map(_formatForRow)}.toList()
            ..removeWhere((format) => format.isEmpty)
            ..sort();
          if (!formats.contains('All formats')) {
            formats.insert(0, 'All formats');
          }
          final format = formats.contains(_format) ? _format : 'All formats';
          final a = _collectStats(_first, rows, format, _period);
          final b = _collectStats(_second, rows, format, _period);
          final pressureA = _latePressure(_first, rows, format, _period);
          final pressureB = _latePressure(_second, rows, format, _period);
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
            children: [
              TextButton.icon(
                onPressed: () => showReport(
                  context,
                  'Cricsheet • ${_first.name} vs ${_second.name} • $format / $_period\nRuns: ${a.runs} / ${b.runs} • Wickets: ${a.wickets} / ${b.wickets}',
                ),
                icon: const Icon(Icons.bookmark_add),
                label: const Text('Save comparison'),
              ),
              const Text(
                'Head-to-head player view',
                style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 5),
              const Text(
                'Compare aligned career metrics from the same match archive.',
                style: TextStyle(color: _compareMuted, fontSize: 12),
              ),
              const SizedBox(height: 17),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: _openMatchupExplorer,
                  icon: const Icon(Icons.sports_cricket_rounded, size: 16),
                  label: const Text('Explore batter vs bowler matchup'),
                ),
              ),
              const SizedBox(height: 9),
              Row(
                children: [
                  Expanded(child: _playerCard(_first, first: true)),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      'VS',
                      style: TextStyle(
                        color: _compareMuted,
                        fontWeight: FontWeight.w800,
                        fontSize: 10,
                      ),
                    ),
                  ),
                  Expanded(child: _playerCard(_second, first: false)),
                ],
              ),
              const SizedBox(height: 13),
              Wrap(
                spacing: 9,
                runSpacing: 8,
                children: [
                  _filterDropdown(
                    'Format',
                    format,
                    formats,
                    (value) => setState(() => _format = value),
                  ),
                  _filterDropdown('Period', _period, const [
                    'All time',
                    '2020–present',
                    '2015–2019',
                    '2010–2014',
                    'Before 2010',
                  ], (value) => setState(() => _period = value)),
                ],
              ),
              const SizedBox(height: 17),
              _PlayerCompareRadar(first: a, second: b),
              const SizedBox(height: 13),
              _pressureComparison(pressureA, pressureB),
              const SizedBox(height: 13),
              _sampleContext(rows, a, b, format),
              const SizedBox(height: 13),
              _metricRow(
                'Matches',
                '${a.matches}',
                '${b.matches}',
                a.matches.toDouble(),
                b.matches.toDouble(),
              ),
              _metricRow(
                'Runs',
                '${a.runs}',
                '${b.runs}',
                a.runs.toDouble(),
                b.runs.toDouble(),
              ),
              _metricRow(
                'Batting average',
                a.battingAverage,
                b.battingAverage,
                a.average,
                b.average,
              ),
              _metricRow(
                'Strike rate',
                a.strikeRate,
                b.strikeRate,
                a.strikeRateValue,
                b.strikeRateValue,
              ),
              _metricRow(
                '50s / 100s',
                '${a.fifties} / ${a.hundreds}',
                '${b.fifties} / ${b.hundreds}',
                (a.fifties + a.hundreds * 2).toDouble(),
                (b.fifties + b.hundreds * 2).toDouble(),
              ),
              _metricRow(
                'Wickets',
                '${a.wickets}',
                '${b.wickets}',
                a.wickets.toDouble(),
                b.wickets.toDouble(),
              ),
              _metricRow(
                'Bowling average',
                a.bowlingAverage,
                b.bowlingAverage,
                a.bowlingAverageValue,
                b.bowlingAverageValue,
                lowerIsBetter: true,
              ),
              _metricRow(
                'Economy',
                a.economy,
                b.economy,
                a.economyValue,
                b.economyValue,
                lowerIsBetter: true,
              ),
              _metricRow(
                'Catches',
                '${a.catches}',
                '${b.catches}',
                a.catches.toDouble(),
                b.catches.toDouble(),
              ),
              _metricRow(
                'Run-outs / stumpings',
                '${a.runOuts} / ${a.stumpings}',
                '${b.runOuts} / ${b.stumpings}',
                (a.runOuts + a.stumpings).toDouble(),
                (b.runOuts + b.stumpings).toDouble(),
              ),
              const SizedBox(height: 6),
              _playerMatchupCard(_collectMatchups(rows, format, _period)),
              const SizedBox(height: 11),
              const Text(
                'Bars scale each metric to the higher value in this comparison. Bowling average and economy use lower-is-better scaling. Figures are descriptive and do not adjust for role, conditions, or opposition strength.',
                style: TextStyle(
                  color: Color(0xFF94A3B8),
                  fontSize: 10,
                  height: 1.5,
                ),
              ),
            ],
          );
        },
      ),
    ),
  );

  Widget _playerCard(PlayerRecord player, {required bool first}) => InkWell(
    borderRadius: BorderRadius.circular(15),
    onTap: () => _choosePlayer(first: first),
    child: Container(
      height: 112,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: first ? const Color(0xFF285177) : const Color(0xFF315259),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PlayerAvatar(player),
          const Spacer(),
          Text(
            player.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 3),
          Row(
            children: [
              const Icon(Icons.edit_outlined, size: 11, color: _compareMuted),
              const SizedBox(width: 4),
              Text(
                'Change player',
                style: TextStyle(
                  fontSize: 9,
                  color: first ? _compareLime : _compareBlue,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _filterDropdown(
    String label,
    String value,
    List<String> options,
    ValueChanged<String> onChanged,
  ) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: const Color(0xFF263956)),
    ),
    child: DropdownButton<String>(
      value: value,
      underline: const SizedBox.shrink(),
      dropdownColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      style: const TextStyle(color: Color(0xFFDAE6FF), fontSize: 11),
      items: options
          .map(
            (option) =>
                DropdownMenuItem(value: option, child: Text('$label: $option')),
          )
          .toList(),
      onChanged: (next) {
        if (next != null) onChanged(next);
      },
    ),
  );

  Widget _sampleContext(
    List<Map<String, dynamic>> rows,
    _Totals a,
    _Totals b,
    String format,
  ) {
    final firstStart = _first.firstYear;
    final firstEnd = _first.lastYear;
    final secondStart = _second.firstYear;
    final secondEnd = _second.lastYear;
    final coverage = [
      '${_first.name}: ${firstStart ?? 'unknown'}–${firstEnd ?? 'unknown'}',
      '${_second.name}: ${secondStart ?? 'unknown'}–${secondEnd ?? 'unknown'}',
    ].join('  ·  ');
    final sample = '$format · ${a.matches} vs ${b.matches} appearances';
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFF103550),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF263956)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.info_outline_rounded, size: 14, color: _compareLime),
              SizedBox(width: 6),
              Text(
                'COMPARISON CONTEXT',
                style: TextStyle(
                  color: _compareLime,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .8,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            sample,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            '$coverage  ·  ${rows.length} candidate archive matches',
            style: const TextStyle(
              color: _compareMuted,
              fontSize: 9,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricRow(
    String label,
    String firstValue,
    String secondValue,
    double first,
    double second, {
    bool lowerIsBetter = false,
  }) {
    final maximum = first > second ? first : second;
    final minimum = first < second ? first : second;
    final firstBar = maximum <= 0
        ? 0.0
        : (lowerIsBetter
              ? (first <= 0 ? 0.0 : (minimum / first).clamp(0.0, 1.0))
              : (first / maximum).clamp(0.0, 1.0));
    final secondBar = maximum <= 0
        ? 0.0
        : (lowerIsBetter
              ? (second <= 0 ? 0.0 : (minimum / second).clamp(0.0, 1.0))
              : (second / maximum).clamp(0.0, 1.0));
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(13, 11, 13, 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF263956)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              color: _compareMuted,
              fontSize: 8,
              fontWeight: FontWeight.w800,
              letterSpacing: .8,
            ),
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              Expanded(
                child: Text(
                  firstValue,
                  style: const TextStyle(
                    color: _compareLime,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
              ),
              const Text(
                'VS',
                style: TextStyle(
                  color: Color(0xFF94A3B8),
                  fontSize: 8,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Expanded(
                child: Text(
                  secondValue,
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    color: _compareBlue,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              Expanded(
                child: LinearProgressIndicator(
                  value: firstBar,
                  minHeight: 4,
                  color: _compareLime,
                  backgroundColor: const Color(0xFF263956),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: LinearProgressIndicator(
                  value: secondBar,
                  minHeight: 4,
                  color: _compareBlue,
                  backgroundColor: const Color(0xFF263956),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  _Totals _collectStats(
    PlayerRecord player,
    List<Map<String, dynamic>> rows,
    String format,
    String period,
  ) {
    final totals = _Totals();
    for (final row in rows) {
      final fullData = row['full_data'];
      if (fullData is! Map) continue;
      final data = Map<String, dynamic>.from(fullData);
      final info = data['info'];
      if (info is! Map) continue;
      final infoMap = Map<String, dynamic>.from(info);
      final rowFormat = _formatForRow(row);
      if (format != 'All formats' && rowFormat != format) continue;
      final year = _yearOf(row, infoMap);
      if (!_isInPeriod(year, period)) continue;
      if (!_lineupContains(infoMap['players'], player.name)) continue;
      final stats = totals.formats.putIfAbsent(
        rowFormat,
        PlayerFormatStats.new,
      );
      final matchId = row['match_id']?.toString();
      if (matchId == null || !stats.matchIds.add(matchId)) continue;
      final matchTeams = (infoMap['teams'] as List<dynamic>? ?? const [])
          .map((team) => team.toString())
          .toList();
      final lineup = infoMap['players'] is Map
          ? infoMap['players'] as Map
          : const {};
      final playerTeams = lineup.entries
          .where(
            (entry) =>
                entry.value is List &&
                (entry.value as List).contains(player.name),
          )
          .map((entry) => entry.key.toString())
          .toSet();
      stats.addMatch(
        data,
        player.name,
        matchDate: row['match_date']?.toString(),
        opposition: matchTeams
            .where((team) => !playerTeams.contains(team))
            .join(' · '),
      );
    }
    return totals;
  }

  _LatePressure _latePressure(
    PlayerRecord player,
    List<Map<String, dynamic>> rows,
    String format,
    String period,
  ) {
    final result = _LatePressure();
    for (final row in rows) {
      final dataValue = row['full_data'];
      if (dataValue is! Map) continue;
      final data = Map<String, dynamic>.from(dataValue);
      final infoValue = data['info'];
      if (infoValue is! Map) continue;
      final info = Map<String, dynamic>.from(infoValue);
      final matchFormat = _formatForRow(row);
      if ((format != 'All formats' && matchFormat != format) ||
          !_isInPeriod(_yearOf(row, info), period) ||
          !_lineupContains(info['players'], player.name)) {
        continue;
      }
      final innings = data['innings'];
      if (innings is! List) continue;
      final cap = matchFormat.toUpperCase().contains('ODI')
          ? 50
          : matchFormat.toUpperCase().contains('T10')
          ? 10
          : 20;
      final startOver = (cap - 4).clamp(1, cap);
      final matchId = row['match_id']?.toString() ?? '';
      for (var i = 0; i < innings.length; i++) {
        final inning = innings[i];
        if (inning is! Map || inning['overs'] is! List) continue;
        final key = '$matchId:$i';
        for (final over in inning['overs'] as List) {
          if (over is! Map || over['deliveries'] is! List) continue;
          final number = ((over['over'] as num?)?.toInt() ?? 0) + 1;
          if (number < startOver) continue;
          for (final ball in over['deliveries'] as List) {
            if (ball is! Map) continue;
            final runs = ball['runs'] is Map ? ball['runs'] as Map : const {};
            final extras = ball['extras'] is Map
                ? ball['extras'] as Map
                : const {};
            final deliveries = ball['wickets'] is List
                ? ball['wickets'] as List
                : const [];
            if (ball['batter'] == player.name) {
              result.runs += (runs['batter'] as num?)?.toInt() ?? 0;
              if (!extras.containsKey('wides')) result.balls++;
              result.innings.add(key);
            }
            if (ball['bowler'] == player.name) {
              for (final wicket in deliveries) {
                if (wicket is Map &&
                    const {
                      'bowled',
                      'lbw',
                      'caught',
                      'caught and bowled',
                      'stumped',
                      'hit wicket',
                    }.contains(wicket['kind'])) {
                  result.wickets++;
                  result.innings.add(key);
                }
              }
            }
          }
        }
      }
    }
    return result;
  }

  Widget _pressureComparison(_LatePressure a, _LatePressure b) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Late-innings pressure comparison',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 5),
          Text(
            'Final five overs • runs scored / balls faced / credited wickets',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_first.name}: ${a.runs} runs from ${a.balls} balls, ${a.wickets} wickets',
                ),
              ),
              Expanded(
                child: Text(
                  '${_second.name}: ${b.runs} runs from ${b.balls} balls, ${b.wickets} wickets',
                ),
              ),
            ],
          ),
          Text(
            'Samples: ${a.innings.length} / ${b.innings.length} player-innings. Late-innings proxy only; close-chase conditions are not modelled.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
  );

  String _formatForRow(Map<String, dynamic> row) {
    final fullData = row['full_data'];
    final info = fullData is Map ? fullData['info'] : null;
    if (info is Map && info['match_type'] != null) {
      return info['match_type'].toString();
    }
    return row['match_type']?.toString() ?? 'Unknown';
  }

  int? _yearOf(Map<String, dynamic> row, Map<String, dynamic> info) {
    final matchDate = row['match_date']?.toString();
    final date =
        matchDate ??
        (info['dates'] is List && (info['dates'] as List).isNotEmpty
            ? (info['dates'] as List).first.toString()
            : null);
    return date == null || date.length < 4
        ? null
        : int.tryParse(date.substring(0, 4));
  }

  bool _isInPeriod(int? year, String period) {
    if (period == 'All time') return true;
    if (year == null) return false;
    return switch (period) {
      '2020–present' => year >= 2020,
      '2015–2019' => year >= 2015 && year <= 2019,
      '2010–2014' => year >= 2010 && year <= 2014,
      'Before 2010' => year < 2010,
      _ => true,
    };
  }

  bool _lineupContains(dynamic lineup, String name) =>
      lineup is Map &&
      lineup.values.any((names) => names is List && names.contains(name));

  Widget _errorState(String error) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.compare_arrows_rounded,
            color: _compareLime,
            size: 32,
          ),
          const SizedBox(height: 12),
          const Text(
            'Comparison data unavailable',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            error,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _compareMuted, fontSize: 11),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => setState(() => _matchesFuture = _loadMatches()),
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ],
      ),
    ),
  );

  _MatchupPair _collectMatchups(
    List<Map<String, dynamic>> rows,
    String format,
    String period,
  ) {
    final pair = _MatchupPair();
    for (final row in rows) {
      final fullData = row['full_data'];
      if (fullData is! Map) continue;
      final data = Map<String, dynamic>.from(fullData);
      final info = data['info'];
      if (info is! Map) continue;
      final infoMap = Map<String, dynamic>.from(info);
      if (format != 'All formats' && _formatForRow(row) != format) continue;
      if (!_isInPeriod(_yearOf(row, infoMap), period)) continue;
      final lineup = infoMap['players'];
      if (!_lineupContains(lineup, _first.name) ||
          !_lineupContains(lineup, _second.name)) {
        continue;
      }
      final matchId = row['match_id']?.toString();
      final innings = data['innings'];
      if (matchId == null || innings is! List) continue;
      for (final inningValue in innings) {
        if (inningValue is! Map || inningValue['overs'] is! List) continue;
        for (final overValue in inningValue['overs'] as List) {
          if (overValue is! Map || overValue['deliveries'] is! List) continue;
          for (final ballValue in overValue['deliveries'] as List) {
            if (ballValue is! Map) continue;
            final ball = Map<String, dynamic>.from(ballValue);
            final batter = ball['batter']?.toString();
            final bowler = ball['bowler']?.toString();
            if (batter == _first.name && bowler == _second.name) {
              _addMatchupBall(pair.firstVsSecond, ball, matchId);
            } else if (batter == _second.name && bowler == _first.name) {
              _addMatchupBall(pair.secondVsFirst, ball, matchId);
            }
          }
        }
      }
    }
    return pair;
  }

  void _addMatchupBall(
    _MatchupStats stats,
    Map<String, dynamic> ball,
    String matchId,
  ) {
    final runs = ball['runs'] is Map ? ball['runs'] as Map : const {};
    final extras = ball['extras'] is Map ? ball['extras'] as Map : const {};
    final total = (runs['total'] as num?)?.toInt() ?? 0;
    stats.runs += (runs['batter'] as num?)?.toInt() ?? 0;
    if (!extras.containsKey('wides')) stats.balls++;
    if (!extras.containsKey('wides') &&
        !extras.containsKey('noballs') &&
        total == 0) {
      stats.dots++;
    }
    stats.matches.add(matchId);
    final wickets = ball['wickets'];
    if (wickets is List) {
      for (final wicketValue in wickets) {
        if (wicketValue is! Map ||
            wicketValue['player_out']?.toString() !=
                ball['batter']?.toString()) {
          continue;
        }
        final kind = wicketValue['kind']?.toString().toLowerCase();
        if (!const {
          'run out',
          'retired hurt',
          'retired out',
          'obstructing the field',
        }.contains(kind)) {
          stats.dismissals++;
        }
      }
    }
  }

  Widget _playerMatchupCard(_MatchupPair pair) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: const Color(0xFF285177)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.sports_cricket_rounded, size: 15, color: _compareLime),
            SizedBox(width: 7),
            Text(
              'PLAYER HEAD-TO-HEAD',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: .8,
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        _matchupDirection(
          '${_first.name} batting vs ${_second.name}',
          pair.firstVsSecond,
        ),
        const SizedBox(height: 7),
        _matchupDirection(
          '${_second.name} batting vs ${_first.name}',
          pair.secondVsFirst,
        ),
        const SizedBox(height: 8),
        const Text(
          'Ball-by-ball matchup is counted only where both players appear and one faced the other. Runs are batter runs; balls exclude wides. Bowler-credit dismissals exclude run-outs and other non-bowler dismissals.',
          style: TextStyle(color: Color(0xFF94A3B8), fontSize: 9, height: 1.45),
        ),
      ],
    ),
  );

  Widget _matchupDirection(String title, _MatchupStats stats) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 5),
        Text(
          stats.balls == 0
              ? 'No matchup deliveries in this sample.'
              : '${stats.runs} runs · ${stats.balls} balls · ${stats.dismissals} dismissals · SR ${stats.strikeRate} · dot rate ${stats.dotRate} · ${stats.matches.length} matches',
          style: const TextStyle(fontSize: 9, color: _compareMuted),
        ),
      ],
    ),
  );
}

class _PlayerCompareRadar extends StatelessWidget {
  const _PlayerCompareRadar({required this.first, required this.second});
  final _Totals first, second;

  List<double> _values(_Totals p) => [
    (p.matches == 0 ? 0 : p.runs / p.matches / 60).clamp(0.0, 1.0).toDouble(),
    (p.average / 50).clamp(0.0, 1.0).toDouble(),
    (p.strikeRateValue / 200).clamp(0.0, 1.0).toDouble(),
    (p.matches == 0 ? 0 : p.wickets / p.matches / 2).clamp(0.0, 1.0).toDouble(),
    (p.bowlingBalls == 0 ? 0 : 1 - p.economyValue / 15)
        .clamp(0.0, 1.0)
        .toDouble(),
    (p.matches == 0
            ? 0
            : (p.catches + p.runOuts + p.stumpings) / p.matches / 1.5)
        .clamp(0.0, 1.0)
        .toDouble(),
  ];

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Normalised player profile',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 220,
            child: CustomPaint(
              painter: _CompareRadarPainter(
                _values(first),
                _values(second),
                Theme.of(context).colorScheme.primary,
                Theme.of(context).colorScheme.tertiary,
                Theme.of(context).colorScheme.outlineVariant,
                Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              child: const SizedBox.expand(),
            ),
          ),
          Text(
            'Scale caps: runs/match 60, average 50, strike rate 200, wickets/match 2, economy 15 (lower is better), fielding involvements/match 1.5.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
  );
}

class _CompareRadarPainter extends CustomPainter {
  _CompareRadarPainter(
    this.first,
    this.second,
    this.firstColor,
    this.secondColor,
    this.grid,
    this.label,
  );
  final List<double> first, second;
  final Color firstColor, secondColor, grid, label;
  static const names = [
    'Runs/match',
    'Average',
    'Strike rate',
    'Wickets/match',
    'Economy',
    'Fielding',
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.height * .34;
    Offset point(int i, double value) {
      final angle = -math.pi / 2 + 2 * math.pi * i / names.length;
      return center + Offset(math.cos(angle), math.sin(angle)) * radius * value;
    }

    final gridPaint = Paint()
      ..color = grid
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final scale in [.33, .66, 1.0]) {
      final ring = Path();
      for (var i = 0; i < names.length; i++) {
        final angle = -math.pi / 2 + 2 * math.pi * i / names.length;
        final p =
            center + Offset(math.cos(angle), math.sin(angle)) * radius * scale;
        if (i == 0) {
          ring.moveTo(p.dx, p.dy);
        } else {
          ring.lineTo(p.dx, p.dy);
        }
      }
      ring.close();
      canvas.drawPath(ring, gridPaint);
    }
    for (var i = 0; i < names.length; i++) {
      final edge = point(i, 1);
      canvas.drawLine(center, edge, gridPaint);
      final angle = -math.pi / 2 + 2 * math.pi * i / names.length;
      final at =
          center + Offset(math.cos(angle), math.sin(angle)) * (radius + 20);
      final painter = TextPainter(
        text: TextSpan(
          text: names[i],
          style: TextStyle(color: label, fontSize: 8),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 68);
      painter.paint(
        canvas,
        Offset(at.dx - painter.width / 2, at.dy - painter.height / 2),
      );
    }
    void draw(List<double> values, Color color) {
      final path = Path();
      for (var i = 0; i < values.length; i++) {
        final p = point(i, values[i]);
        if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      path.close();
      canvas.drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: .14)
          ..style = PaintingStyle.fill,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }

    draw(first, firstColor);
    draw(second, secondColor);
  }

  @override
  bool shouldRepaint(covariant _CompareRadarPainter old) =>
      old.first != first ||
      old.second != second ||
      old.firstColor != firstColor ||
      old.secondColor != secondColor;
}

class _LatePressure {
  int runs = 0, balls = 0, wickets = 0;
  final Set<String> innings = {};
}

class _Totals {
  final Map<String, PlayerFormatStats> formats = {};

  Iterable<PlayerFormatStats> get values => formats.values;
  int _sum(int Function(PlayerFormatStats) read) =>
      values.fold(0, (sum, stats) => sum + read(stats));
  int get matches => _sum((stats) => stats.matches);
  int get runs => _sum((stats) => stats.runs);
  int get dismissals => _sum((stats) => stats.dismissals);
  int get ballsFaced => _sum((stats) => stats.ballsFaced);
  int get wickets => _sum((stats) => stats.wickets);
  int get runsConceded => _sum((stats) => stats.runsConceded);
  int get bowlingBalls => _sum((stats) => stats.bowlingBalls);
  int get fifties => _sum((stats) => stats.fifties);
  int get hundreds => _sum((stats) => stats.hundreds);
  int get catches => _sum((stats) => stats.catches);
  int get runOuts => _sum((stats) => stats.runOuts);
  int get stumpings => _sum((stats) => stats.stumpings);
  double get average => dismissals == 0 ? 0 : runs / dismissals;
  double get strikeRateValue => ballsFaced == 0 ? 0 : runs * 100 / ballsFaced;
  double get bowlingAverageValue => wickets == 0 ? 0 : runsConceded / wickets;
  double get economyValue =>
      bowlingBalls == 0 ? 0 : runsConceded * 6 / bowlingBalls;
  String get battingAverage =>
      dismissals == 0 ? '—' : average.toStringAsFixed(2);
  String get strikeRate =>
      ballsFaced == 0 ? '—' : strikeRateValue.toStringAsFixed(2);
  String get bowlingAverage =>
      wickets == 0 ? '—' : bowlingAverageValue.toStringAsFixed(2);
  String get economy =>
      bowlingBalls == 0 ? '—' : economyValue.toStringAsFixed(2);
}

class _MatchupPair {
  final _MatchupStats firstVsSecond = _MatchupStats();
  final _MatchupStats secondVsFirst = _MatchupStats();
}

class _MatchupStats {
  final Set<String> matches = {};
  int runs = 0;
  int balls = 0;
  int dots = 0;
  int dismissals = 0;

  String get strikeRate =>
      balls == 0 ? '—' : (runs * 100 / balls).toStringAsFixed(1);
  String get dotRate =>
      balls == 0 ? '—' : '${(dots * 100 / balls).toStringAsFixed(1)}%';
}

class _PlayerPickerSheet extends StatefulWidget {
  const _PlayerPickerSheet({required this.players, required this.excluded});
  final List<PlayerRecord> players;
  final String excluded;

  @override
  State<_PlayerPickerSheet> createState() => _PlayerPickerSheetState();
}

class _PlayerPickerSheetState extends State<_PlayerPickerSheet> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final players = widget.players
        .where(
          (player) =>
              player.name != widget.excluded &&
              (query.isEmpty ||
                  player.name.toLowerCase().contains(query) ||
                  player.team.toLowerCase().contains(query)),
        )
        .take(100)
        .toList();
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .78,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 17, 18, 10),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Choose a player',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded),
                  hintText: 'Search player or team',
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                itemCount: players.length,
                itemBuilder: (context, index) {
                  final player = players[index];
                  return ListTile(
                    leading: PlayerAvatar(player),
                    title: Text(
                      player.name,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      player.team.isEmpty
                          ? 'Team details unavailable'
                          : player.team,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 10),
                    ),
                    onTap: () => Navigator.pop(context, player),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
