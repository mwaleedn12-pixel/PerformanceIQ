import 'features/showcase.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'core/archive.dart' as http;

import 'core/supabase_config.dart';
import 'models/player_record.dart';

const _matchupLime = Color(0xFF00D4FF);

const _matchupMuted = Color(0xFF94A3B8);

class BatterBowlerMatchupScreen extends StatefulWidget {
  const BatterBowlerMatchupScreen({
    super.key,
    required this.players,
    required this.initialBatter,
    required this.initialBowler,
  });

  final List<PlayerRecord> players;
  final PlayerRecord initialBatter;
  final PlayerRecord initialBowler;

  @override
  State<BatterBowlerMatchupScreen> createState() =>
      _BatterBowlerMatchupScreenState();
}

class _BatterBowlerMatchupScreenState extends State<BatterBowlerMatchupScreen> {
  late PlayerRecord _batter;
  late PlayerRecord _bowler;
  late Future<List<Map<String, dynamic>>> _rowsFuture;
  String _format = 'All formats';
  String _period = 'All time';

  @override
  void initState() {
    super.initState();
    _batter = widget.initialBatter;
    _bowler = widget.initialBowler;
    _rowsFuture = _loadRows();
  }

  Future<List<Map<String, dynamic>>> _loadRows() async {
    final teams = {..._teamsOf(_batter), ..._teamsOf(_bowler)}.toList();
    if (teams.isEmpty) {
      throw StateError('Team history is unavailable for one or both players.');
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
                  [_batter, _bowler].every((p) => p.playerId != null))
                'iq_players': [
                  _batter,
                  _bowler,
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
        throw StateError('Matchup request returned ${response.statusCode}.');
      }
      final page = (jsonDecode(response.body) as List<dynamic>)
          .cast<Map<String, dynamic>>();
      rows.addAll(page);
      if (page.length < 500) break;
      offset += 500;
    }
    return rows;
  }

  List<String> _teamsOf(PlayerRecord player) => player.teams.isNotEmpty
      ? player.teams
      : player.team.split(', ').where((team) => team.isNotEmpty).toList();

  String _quoteArrayValue(String value) =>
      '"${value.replaceAll(r'\', r'\\').replaceAll('"', r'\"')}"';

  Future<void> _choosePlayer({required bool isBatter}) async {
    final player = await showModalBottomSheet<PlayerRecord>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (context) => _MatchupPlayerPicker(
        players: widget.players,
        excluded: isBatter ? _bowler.name : _batter.name,
        title: isBatter ? 'Choose batter' : 'Choose bowler',
      ),
    );
    if (player == null || !mounted) return;
    setState(() {
      if (isBatter) {
        _batter = player;
      } else {
        _bowler = player;
      }
      _rowsFuture = _loadRows();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      title: const Text('Batter vs bowler', style: TextStyle(fontSize: 15)),
    ),
    body: SafeArea(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _rowsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: _matchupLime),
            );
          }
          if (snapshot.hasError) return _errorState(snapshot.error.toString());
          final rows = snapshot.data ?? const <Map<String, dynamic>>[];
          final formats = {'All formats', ...rows.map(_formatForRow)}.toList()
            ..removeWhere((value) => value.isEmpty)
            ..sort();
          if (!formats.contains('All formats')) {
            formats.insert(0, 'All formats');
          }
          final format = formats.contains(_format) ? _format : 'All formats';
          final stats = _aggregate(rows, format, _period);
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
            children: [
              const Text(
                'Batter vs bowler',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 5),
              const Text(
                'Explore what happened in the deliveries they faced each other.',
                style: TextStyle(color: _matchupMuted, fontSize: 12),
              ),
              const SizedBox(height: 17),
              Row(
                children: [
                  Expanded(child: _playerSelector(_batter, 'BATTER', true)),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 7),
                    child: Text(
                      'VS',
                      style: TextStyle(
                        color: _matchupMuted,
                        fontWeight: FontWeight.w800,
                        fontSize: 9,
                      ),
                    ),
                  ),
                  Expanded(child: _playerSelector(_bowler, 'BOWLER', false)),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _filter(
                    'Format',
                    format,
                    formats,
                    (value) => setState(() => _format = value),
                  ),
                  _filter('Period', _period, const [
                    'All time',
                    '2020–present',
                    '2015–2019',
                    '2010–2014',
                    'Before 2010',
                  ], (value) => setState(() => _period = value)),
                ],
              ),
              const SizedBox(height: 14),
              _contextCard(stats, format),
              const SizedBox(height: 13),
              if (stats.deliveries == 0)
                _emptyState()
              else ...[
                Row(
                  children: [
                    Expanded(child: _summaryMetric('RUNS', '${stats.runs}')),
                    const SizedBox(width: 8),
                    Expanded(child: _summaryMetric('BALLS', '${stats.balls}')),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _summaryMetric(
                        'DISMISSALS',
                        '${stats.dismissals}',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _metricPanel(stats),
                const SizedBox(height: 12),
                _scoringPattern(stats),
                if (stats.dismissalKinds.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _dismissalPanel(stats),
                ],
                const SizedBox(height: 17),
                _inningsHistory(stats),
                const SizedBox(height: 12),
                const Text(
                  'Source: Cricsheet ball-by-ball data · ODC-By 1.0. Batter runs exclude extras; balls faced exclude wides. Credited wickets exclude run-outs, retired hurt/out, and obstructing the field.',
                  style: TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 10,
                    height: 1.5,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    ),
  );

  Widget _playerSelector(
    PlayerRecord player,
    String role,
    bool isBatter,
  ) => InkWell(
    borderRadius: BorderRadius.circular(14),
    onTap: () => _choosePlayer(isBatter: isBatter),
    child: Container(
      height: 96,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isBatter ? const Color(0xFF285177) : const Color(0xFF315259),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            role,
            style: TextStyle(
              color: isBatter ? _matchupLime : const Color(0xFF65C9D5),
              fontSize: 8,
              fontWeight: FontWeight.w800,
              letterSpacing: .8,
            ),
          ),
          const Spacer(),
          Text(
            player.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
          ),
          const SizedBox(height: 3),
          const Text(
            'Tap to change',
            style: TextStyle(color: _matchupMuted, fontSize: 9),
          ),
        ],
      ),
    ),
  );

  Widget _filter(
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

  Widget _contextCard(_MatchupStats stats, String format) => Container(
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primaryContainer,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFF263956)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.info_outline_rounded, size: 14, color: _matchupLime),
            SizedBox(width: 6),
            Text(
              'MATCHUP SAMPLE',
              style: TextStyle(
                color: _matchupLime,
                fontSize: 9,
                fontWeight: FontWeight.w800,
                letterSpacing: .8,
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        Text(
          '$format · $_period · ${stats.matches.length} matches · ${stats.innings.length} innings',
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 3),
        const Text(
          'Only exact batter-versus-bowler deliveries are counted. A larger sample gives more context; this record alone does not establish overall player quality.',
          style: TextStyle(color: _matchupMuted, fontSize: 9, height: 1.4),
        ),
      ],
    ),
  );

  Widget _summaryMetric(String label, String value) => Container(
    padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 10),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFF263956)),
    ),
    child: Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: _matchupLime,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 8,
            fontWeight: FontWeight.w700,
            color: _matchupMuted,
            letterSpacing: .6,
          ),
        ),
      ],
    ),
  );

  Widget _metricPanel(_MatchupStats stats) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFF263956)),
    ),
    child: Column(
      children: [
        _metricLine('Strike rate', stats.strikeRate, Icons.speed_rounded),
        _metricLine(
          'Dot balls',
          '${stats.dots} · ${stats.dotRate}',
          Icons.circle_outlined,
        ),
        _metricLine(
          'Fours / sixes',
          '${stats.fours} / ${stats.sixes}',
          Icons.bolt_rounded,
        ),
        _metricLine(
          'Boundary rate',
          stats.boundaryRate,
          Icons.trending_up_rounded,
        ),
        _metricLine(
          'Bowler-credited wickets',
          '${stats.creditedWickets}',
          Icons.sports_handball_outlined,
        ),
      ],
    ),
  );

  Widget _metricLine(String label, String value, IconData icon) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Icon(icon, size: 15, color: _matchupLime),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 10, color: _matchupMuted),
          ),
        ),
        Text(
          value,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
        ),
      ],
    ),
  );

  Widget _scoringPattern(_MatchupStats stats) {
    final items = [0, 1, 2, 3, 4, 5, 6];
    final maximum = items
        .map((runs) => stats.runDistribution[runs] ?? 0)
        .fold<int>(0, (a, b) => a > b ? a : b);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF263956)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'RUNS OFF THE BAT',
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              color: _matchupMuted,
              letterSpacing: .8,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: items.map((runs) {
              final count = stats.runDistribution[runs] ?? 0;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Column(
                    children: [
                      Text(
                        '$count',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: LinearProgressIndicator(
                          value: maximum == 0 ? 0 : count / maximum,
                          minHeight: 35,
                          color: runs == 4 || runs == 6
                              ? _matchupLime
                              : const Color(0xFF285177),
                          backgroundColor: Theme.of(
                            context,
                          ).colorScheme.surface,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '$runs run${runs == 1 ? '' : 's'}',
                        style: const TextStyle(
                          fontSize: 8,
                          color: _matchupMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _dismissalPanel(_MatchupStats stats) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFF263956)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'DISMISSALS BY TYPE',
          style: TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w800,
            color: _matchupMuted,
            letterSpacing: .8,
          ),
        ),
        const SizedBox(height: 9),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: stats.dismissalKinds.entries
              .map(
                (entry) => Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${entry.key}: ${entry.value}',
                    style: const TextStyle(
                      fontSize: 9,
                      color: Color(0xFFDAE6FF),
                    ),
                  ),
                ),
              )
              .toList(),
        ),
      ],
    ),
  );

  Widget _inningsHistory(_MatchupStats stats) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'MATCH LOG · ${stats.matchRows.length}',
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: .8,
        ),
      ),
      const SizedBox(height: 9),
      ...stats.matchRows.values
          .take(20)
          .map(
            (match) => Container(
              margin: const EdgeInsets.only(bottom: 7),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: const Color(0xFF263956)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.sports_cricket_rounded,
                    size: 15,
                    color: _matchupLime,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          match.teams.join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${match.date} · ${match.format}',
                          style: const TextStyle(
                            fontSize: 9,
                            color: _matchupMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${match.runs} off ${match.balls}',
                    style: const TextStyle(
                      fontSize: 10,
                      color: _matchupLime,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
      if (stats.matchRows.length > 20)
        const Text(
          'Showing the most recent 20 match records.',
          style: TextStyle(fontSize: 9, color: Color(0xFF94A3B8)),
        ),
    ],
  );

  Widget _emptyState() => Container(
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFF263956)),
    ),
    child: const Column(
      children: [
        Icon(Icons.search_off_rounded, color: Color(0xFF94A3B8), size: 28),
        SizedBox(height: 9),
        Text(
          'No direct matchup balls found',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
        ),
        SizedBox(height: 5),
        Text(
          'Try a different format or period. A matchup is shown only when the selected batter faced the selected bowler in an imported innings.',
          textAlign: TextAlign.center,
          style: TextStyle(color: _matchupMuted, fontSize: 10, height: 1.45),
        ),
      ],
    ),
  );

  _MatchupStats _aggregate(
    List<Map<String, dynamic>> rows,
    String format,
    String period,
  ) {
    final stats = _MatchupStats();
    for (final row in rows) {
      if (format != 'All formats' && _formatForRow(row) != format) continue;
      final fullData = row['full_data'];
      if (fullData is! Map) continue;
      final data = Map<String, dynamic>.from(fullData);
      final info = data['info'];
      if (info is! Map) continue;
      final infoMap = Map<String, dynamic>.from(info);
      if (!_inPeriod(_yearOf(row, infoMap), period)) continue;
      final innings = data['innings'];
      if (innings is! List) continue;
      final matchId = row['match_id']?.toString();
      if (matchId == null) continue;
      for (var index = 0; index < innings.length; index++) {
        final inning = innings[index];
        if (inning is! Map || inning['overs'] is! List) continue;
        final inningId = '$matchId:$index';
        for (final overValue in inning['overs'] as List) {
          if (overValue is! Map || overValue['deliveries'] is! List) continue;
          for (final deliveryValue in overValue['deliveries'] as List) {
            if (deliveryValue is! Map) continue;
            final delivery = Map<String, dynamic>.from(deliveryValue);
            if (delivery['batter']?.toString() != _batter.name ||
                delivery['bowler']?.toString() != _bowler.name) {
              continue;
            }
            final runs = delivery['runs'] is Map
                ? delivery['runs'] as Map
                : const {};
            final extras = delivery['extras'] is Map
                ? delivery['extras'] as Map
                : const {};
            final batterRuns = (runs['batter'] as num?)?.toInt() ?? 0;
            final totalRuns = (runs['total'] as num?)?.toInt() ?? 0;
            stats.deliveries++;
            stats.runs += batterRuns;
            stats.runDistribution[batterRuns] =
                (stats.runDistribution[batterRuns] ?? 0) + 1;
            if (!extras.containsKey('wides')) stats.balls++;
            if (batterRuns == 4) stats.fours++;
            if (batterRuns == 6) stats.sixes++;
            if (!extras.containsKey('wides') &&
                !extras.containsKey('noballs') &&
                totalRuns == 0) {
              stats.dots++;
            }
            stats.matches.add(matchId);
            stats.innings.add(inningId);
            final wickets = delivery['wickets'];
            if (wickets is List) {
              for (final wicketValue in wickets) {
                if (wicketValue is! Map ||
                    wicketValue['player_out']?.toString() != _batter.name) {
                  continue;
                }
                stats.dismissals++;
                final kind =
                    wicketValue['kind']?.toString().replaceAll('_', ' ') ??
                    'unknown';
                stats.dismissalKinds[kind] =
                    (stats.dismissalKinds[kind] ?? 0) + 1;
                if (!const {
                  'run out',
                  'retired hurt',
                  'retired out',
                  'obstructing the field',
                }.contains(kind.toLowerCase())) {
                  stats.creditedWickets++;
                }
              }
            }
            final record = stats.matchRows.putIfAbsent(
              matchId,
              () => _MatchupMatch(
                date: row['match_date']?.toString() ?? 'Date unknown',
                format: _formatForRow(row),
                teams: (row['teams'] as List<dynamic>? ?? const [])
                    .map((team) => team.toString())
                    .toList(),
              ),
            );
            record.runs += batterRuns;
            if (!extras.containsKey('wides')) record.balls++;
          }
        }
      }
    }
    return stats;
  }

  String _formatForRow(Map<String, dynamic> row) {
    final fullData = row['full_data'];
    final info = fullData is Map ? fullData['info'] : null;
    if (info is Map && info['match_type'] != null) {
      return info['match_type'].toString();
    }
    return row['match_type']?.toString() ?? 'Unknown';
  }

  int? _yearOf(Map<String, dynamic> row, Map<String, dynamic> info) {
    final date =
        row['match_date']?.toString() ??
        (info['dates'] is List && (info['dates'] as List).isNotEmpty
            ? (info['dates'] as List).first.toString()
            : null);
    return date == null || date.length < 4
        ? null
        : int.tryParse(date.substring(0, 4));
  }

  bool _inPeriod(int? year, String period) {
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

  Widget _errorState(String error) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.sports_cricket_rounded,
            color: _matchupLime,
            size: 32,
          ),
          const SizedBox(height: 12),
          const Text(
            'Matchup data unavailable',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            error,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _matchupMuted, fontSize: 11),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => setState(() => _rowsFuture = _loadRows()),
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ],
      ),
    ),
  );
}

class _MatchupStats {
  final Set<String> matches = {};
  final Set<String> innings = {};
  final Map<int, int> runDistribution = {};
  final Map<String, int> dismissalKinds = {};
  final Map<String, _MatchupMatch> matchRows = {};
  int runs = 0;
  int deliveries = 0;
  int balls = 0;
  int dots = 0;
  int fours = 0;
  int sixes = 0;
  int dismissals = 0;
  int creditedWickets = 0;

  String get strikeRate =>
      balls == 0 ? '—' : (runs * 100 / balls).toStringAsFixed(1);
  String get dotRate =>
      balls == 0 ? '—' : '${(dots * 100 / balls).toStringAsFixed(1)}%';
  String get boundaryRate => balls == 0
      ? '—'
      : '${((fours + sixes) * 100 / balls).toStringAsFixed(1)}%';
}

class _MatchupMatch {
  _MatchupMatch({
    required this.date,
    required this.format,
    required this.teams,
  });
  final String date;
  final String format;
  final List<String> teams;
  int runs = 0;
  int balls = 0;
}

class _MatchupPlayerPicker extends StatefulWidget {
  const _MatchupPlayerPicker({
    required this.players,
    required this.excluded,
    required this.title,
  });
  final List<PlayerRecord> players;
  final String excluded;
  final String title;

  @override
  State<_MatchupPlayerPicker> createState() => _MatchupPlayerPickerState();
}

class _MatchupPlayerPickerState extends State<_MatchupPlayerPicker> {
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
                  Expanded(
                    child: Text(
                      widget.title,
                      style: const TextStyle(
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
