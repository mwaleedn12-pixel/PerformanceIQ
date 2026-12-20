import 'core/design.dart' show light;
import 'dart:convert';

import 'package:flutter/material.dart';
import 'core/archive.dart' as http;

import 'core/supabase_config.dart';
import 'models/player_record.dart';

const _pressureLime = Color(0xFF008D82);
Color get _pressurePanel =>
    light.value ? Colors.white : const Color(0xFF131C30);
const _pressureMuted = Color(0xFF71849A);

const _pressureContextNames = ['Close chase', 'Late overs', 'Knockout'];

class PressurePerformanceScreen extends StatefulWidget {
  const PressurePerformanceScreen({super.key, required this.player});

  final PlayerRecord player;

  @override
  State<PressurePerformanceScreen> createState() =>
      _PressurePerformanceScreenState();
}

class _PressurePerformanceScreenState extends State<PressurePerformanceScreen> {
  late Future<List<Map<String, dynamic>>> _rowsFuture;
  final Set<String> _contexts = {'Close chase', 'Late overs'};
  String _format = 'All formats';
  String _period = 'All time';
  int _closeChaseRuns = 30;
  int _closeChaseBalls = 30;
  int _maxWicketsInHand = 6;
  late int _lateStartOver;

  @override
  void initState() {
    super.initState();
    final type = widget.player.formats
        .map((format) => format.toUpperCase())
        .toSet();
    if (type.contains('ODI')) {
      _lateStartOver = 46;
    } else if (type.contains('T10')) {
      _lateStartOver = 6;
    } else if (type.contains('TEST')) {
      _lateStartOver = 76;
    } else {
      _lateStartOver = 16;
    }
    _rowsFuture = _loadRows();
  }

  Future<List<Map<String, dynamic>>> _loadRows() async {
    final teams = widget.player.teams.isNotEmpty
        ? widget.player.teams
        : widget.player.team
              .split(', ')
              .where((team) => team.isNotEmpty)
              .toList();
    if (teams.isEmpty) {
      throw StateError('Team history is unavailable for this player.');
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
              if (!SupabaseConfig.remoteArchive &&
                  [widget.player].every((p) => p.playerId != null))
                'iq_players': [widget.player].map((p) => p.playerId).join(','),
              'limit': SupabaseConfig.remoteArchive ? '500' : '12',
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
          'Pressure-performance request returned ${response.statusCode}.',
        );
      }
      final page = (jsonDecode(response.body) as List<dynamic>)
          .cast<Map<String, dynamic>>();
      rows.addAll(page);
      if (!SupabaseConfig.remoteArchive) break;
      if (page.length < 500) break;
      offset += 500;
    }
    return rows;
  }

  String _quoteArrayValue(String value) =>
      '"${value.replaceAll(r'\', r'\\').replaceAll('"', r'\"')}"';

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      backgroundColor: const Color(0xFF080D1A),
      title: const Text('Pressure performance', style: TextStyle(fontSize: 15)),
      actions: [
        IconButton(
          tooltip: 'Configure pressure rules',
          onPressed: _editRules,
          icon: const Icon(Icons.tune_rounded),
        ),
      ],
    ),
    body: SafeArea(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _rowsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: _pressureLime),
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
          final stats = _aggregate(rows, format, _period);
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
            children: [
              Text(
                SupabaseConfig.remoteArchive
                    ? widget.player.name
                    : '${widget.player.name} · latest 12 matches',
                style: const TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'See contributions in selected high-pressure match situations.',
                style: TextStyle(color: _pressureMuted, fontSize: 12),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ..._pressureContextNames.map(
                    (name) => FilterChip(
                      label: Text(name),
                      selected: _contexts.contains(name),
                      onSelected: (selected) => setState(() {
                        if (selected) {
                          _contexts.add(name);
                        } else {
                          _contexts.remove(name);
                        }
                      }),
                      showCheckmark: false,
                      selectedColor: const Color(0xFF103550),
                      backgroundColor: _pressurePanel,
                      labelStyle: TextStyle(
                        color: _contexts.contains(name)
                            ? _pressureLime
                            : _pressureMuted,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                      side: const BorderSide(color: Color(0xFF9FAFBF)),
                    ),
                  ),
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
              const SizedBox(height: 13),
              _ruleSummary(),
              const SizedBox(height: 13),
              Row(
                children: [
                  Expanded(
                    child: _summaryMetric(
                      'PRESSURE MATCHES',
                      '${stats.pressureMatches.length}',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _summaryMetric(
                      'PRESSURE INNINGS',
                      '${stats.pressureInnings.length}',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _summaryMetric(
                      'PLAYER BALLS',
                      '${stats.pressure.battingBalls + stats.pressure.bowlingBalls}',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 15),
              _criticalContributionCard(stats),
              const SizedBox(height: 12),
              _performanceCard(
                'BATTING UNDER PRESSURE',
                stats.pressure,
                stats.baseline,
                batting: true,
              ),
              const SizedBox(height: 11),
              _performanceCard(
                'BOWLING UNDER PRESSURE',
                stats.pressure,
                stats.baseline,
                batting: false,
              ),
              const SizedBox(height: 17),
              _pressureMatchLog(stats),
              const SizedBox(height: 12),
              const Text(
                'Pressure labels are rule-based analytical groupings, not an objective measure of player temperament or skill. Results depend on the selected definitions, imported match coverage, and recorded ball-by-ball data.',
                style: TextStyle(
                  color: Color(0xFF71849A),
                  fontSize: 10,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 7),
              const Text(
                'Source: Cricsheet ball-by-ball records · ODC-By 1.0.',
                style: TextStyle(color: Color(0xFF71849A), fontSize: 10),
              ),
            ],
          );
        },
      ),
    ),
  );

  Widget _filter(
    String label,
    String value,
    List<String> options,
    ValueChanged<String> onChanged,
  ) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9),
    decoration: BoxDecoration(
      color: _pressurePanel,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: const Color(0xFF9FAFBF)),
    ),
    child: DropdownButton<String>(
      value: value,
      underline: const SizedBox.shrink(),
      dropdownColor: Theme.of(context).colorScheme.surfaceContainer,
      style: const TextStyle(color: Color(0xFFDAE6FF), fontSize: 10),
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

  Widget _ruleSummary() => Container(
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: const Color(0xFF103550),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFF9FAFBF)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.rule_rounded, size: 15, color: _pressureLime),
            SizedBox(width: 7),
            Text(
              'PRESSURE RULES',
              style: TextStyle(
                color: _pressureLime,
                fontSize: 9,
                fontWeight: FontWeight.w800,
                letterSpacing: .8,
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        Text(
          'Close chase: ${_contexts.contains('Close chase') ? 'on' : 'off'} · runs required ≤ $_closeChaseRuns in the last $_closeChaseBalls legal balls, with ≤ $_maxWicketsInHand wickets in hand.\nLate overs: ${_contexts.contains('Late overs') ? 'on' : 'off'} · over $_lateStartOver onward.\nKnockout: ${_contexts.contains('Knockout') ? 'on' : 'off'} · event stage contains final, semi-final, eliminator, quarter-final or knockout.',
          style: const TextStyle(
            color: _pressureMuted,
            fontSize: 9,
            height: 1.55,
          ),
        ),
        const SizedBox(height: 5),
        const Text(
          'A delivery is included if it matches any selected rule. The rule is configurable from the tune button.',
          style: TextStyle(color: Color(0xFF71849A), fontSize: 9, height: 1.4),
        ),
      ],
    ),
  );

  Widget _summaryMetric(String label, String value) => Container(
    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 7),
    decoration: BoxDecoration(
      color: _pressurePanel,
      borderRadius: BorderRadius.circular(11),
      border: Border.all(color: const Color(0xFF9FAFBF)),
    ),
    child: Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: _pressureLime,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: _pressureMuted,
            fontSize: 7,
            fontWeight: FontWeight.w700,
            letterSpacing: .5,
          ),
        ),
      ],
    ),
  );

  Widget _criticalContributionCard(_PressureAggregate stats) {
    final battingShare = stats.pressure.battingTeamRuns == 0
        ? null
        : stats.pressure.runs / stats.pressure.battingTeamRuns;
    final bowlingShare = stats.pressure.opponentPressureWickets == 0
        ? null
        : stats.pressure.wickets / stats.pressure.opponentPressureWickets;
    final components = [
      if (battingShare != null) battingShare,
      if (bowlingShare != null) bowlingShare,
    ];
    final score = components.isEmpty
        ? null
        : components.reduce((a, b) => a + b) / components.length;
    final smallSample =
        stats.pressureMatches.length < 5 || stats.pressureInnings.length < 5;
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFF9FAFBF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.workspace_premium_outlined,
                size: 16,
                color: _pressureLime,
              ),
              SizedBox(width: 7),
              Expanded(
                child: Text(
                  'CRITICAL CONTRIBUTION ESTIMATE',
                  style: TextStyle(
                    color: _pressureLime,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .7,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                score == null ? '—' : (score * 100).toStringAsFixed(0),
                style: const TextStyle(
                  fontSize: 32,
                  height: 1,
                  fontWeight: FontWeight.w900,
                  color: _pressureLime,
                ),
              ),
              const SizedBox(width: 7),
              const Padding(
                padding: EdgeInsets.only(bottom: 3),
                child: Text(
                  '/ 100 · exploratory index',
                  style: TextStyle(fontSize: 10, color: _pressureMuted),
                ),
              ),
              const Spacer(),
              if (score != null)
                Text(
                  '${stats.pressureMatches.length} matches',
                  style: const TextStyle(fontSize: 9, color: _pressureMuted),
                ),
            ],
          ),
          if (score != null) ...[
            const SizedBox(height: 9),
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: LinearProgressIndicator(
                value: score.clamp(0.0, 1.0),
                minHeight: 5,
                color: _pressureLime,
                backgroundColor: const Color(0xFF9FAFBF),
              ),
            ),
          ] else ...[
            const SizedBox(height: 8),
            const Text(
              'Not enough pressure runs or credited wickets to calculate this estimate.',
              style: TextStyle(color: _pressureMuted, fontSize: 10),
            ),
          ],
          const SizedBox(height: 11),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Batting share · ${battingShare == null ? '—' : '${(battingShare * 100).toStringAsFixed(1)}%'}',
                  style: const TextStyle(fontSize: 9, color: _pressureMuted),
                ),
              ),
              Expanded(
                child: Text(
                  'Bowling share · ${bowlingShare == null ? '—' : '${(bowlingShare * 100).toStringAsFixed(1)}%'}',
                  textAlign: TextAlign.end,
                  style: const TextStyle(fontSize: 9, color: _pressureMuted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            smallSample
                ? 'Small sample: ${stats.pressureMatches.length} matches / ${stats.pressureInnings.length} innings. Treat this estimate as descriptive only.'
                : 'Sample: ${stats.pressureMatches.length} matches / ${stats.pressureInnings.length} innings.',
            style: TextStyle(
              fontSize: 9,
              color: smallSample
                  ? const Color(0xFFF1BD73)
                  : const Color(0xFF71849A),
            ),
          ),
          const SizedBox(height: 7),
          const Text(
            'Method: average of available role shares—pressure runs scored ÷ team runs in pressure innings, and credited pressure wickets ÷ opponent wickets in pressure innings. Only selected pressure rules count. This is not a universal clutch measure.',
            style: TextStyle(
              fontSize: 9,
              color: Color(0xFF71849A),
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _performanceCard(
    String title,
    _Contribution pressure,
    _Contribution baseline, {
    required bool batting,
  }) {
    final pressureVolume = batting
        ? pressure.battingBalls
        : pressure.bowlingBalls;
    final baselineVolume = batting
        ? baseline.battingBalls
        : baseline.bowlingBalls;
    final primaryLabel = batting ? 'Runs' : 'Wickets';
    final primaryValue = batting ? '${pressure.runs}' : '${pressure.wickets}';
    final secondaryLabel = batting ? 'Strike rate' : 'Economy';
    final secondaryValue = batting ? pressure.strikeRate : pressure.economy;
    final primaryBase = batting ? '${baseline.runs}' : '${baseline.wickets}';
    final secondaryBase = batting ? baseline.strikeRate : baseline.economy;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _pressurePanel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF9FAFBF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              color: _pressureMuted,
              letterSpacing: .8,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _metricCell(primaryLabel, primaryValue)),
              Expanded(child: _metricCell(secondaryLabel, secondaryValue)),
              Expanded(
                child: _metricCell(
                  batting ? 'Dismissals' : 'Overs bowled',
                  batting ? '${pressure.dismissals}' : pressure.bowlingOvers,
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Pressure sample · $pressureVolume balls',
                  style: const TextStyle(fontSize: 9, color: _pressureLime),
                ),
              ),
              Expanded(
                child: Text(
                  'Non-pressure · $baselineVolume balls',
                  textAlign: TextAlign.end,
                  style: const TextStyle(fontSize: 9, color: Color(0xFF71849A)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  '$primaryLabel $primaryValue  ·  $secondaryLabel $secondaryValue',
                  style: const TextStyle(fontSize: 9, color: Color(0xFFDAE6FF)),
                ),
              ),
              Expanded(
                child: Text(
                  '$primaryBase  ·  $secondaryBase',
                  textAlign: TextAlign.end,
                  style: const TextStyle(fontSize: 9, color: _pressureMuted),
                ),
              ),
            ],
          ),
          if (batting) ...[
            const SizedBox(height: 8),
            Text(
              'Boundaries: ${pressure.fours} fours / ${pressure.sixes} sixes · Average: ${pressure.battingAverage}',
              style: const TextStyle(fontSize: 9, color: _pressureMuted),
            ),
          ] else ...[
            const SizedBox(height: 8),
            Text(
              'Runs conceded: ${pressure.runsConceded} · Bowling average: ${pressure.bowlingAverage}',
              style: const TextStyle(fontSize: 9, color: _pressureMuted),
            ),
          ],
        ],
      ),
    );
  }

  Widget _metricCell(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        value,
        style: const TextStyle(
          fontSize: 15,
          color: _pressureLime,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(height: 3),
      Text(label, style: const TextStyle(fontSize: 8, color: _pressureMuted)),
    ],
  );

  Widget _pressureMatchLog(_PressureAggregate stats) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'PRESSURE MATCH LOG · ${stats.matchLog.length}',
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: .8,
        ),
      ),
      const SizedBox(height: 9),
      if (stats.matchLog.isEmpty)
        const Text(
          'No player contributions matched the selected pressure rules and filters.',
          style: TextStyle(color: _pressureMuted, fontSize: 10),
        )
      else
        ...stats.matchLog.values
            .take(12)
            .map(
              (match) => Container(
                margin: const EdgeInsets.only(bottom: 7),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: _pressurePanel,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: const Color(0xFF9FAFBF)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.bolt_rounded,
                      size: 15,
                      color: _pressureLime,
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
                            '${match.date} · ${match.format} · ${match.contexts.join(', ')} · up to ${match.maxWicketsLost} wickets down',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 8,
                              color: _pressureMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${match.runs} runs',
                          style: const TextStyle(
                            fontSize: 9,
                            color: _pressureLime,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${match.wickets} wkts',
                          style: const TextStyle(
                            fontSize: 8,
                            color: _pressureMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
    ],
  );

  Future<void> _editRules() async {
    final runsController = TextEditingController(text: '$_closeChaseRuns');
    final ballsController = TextEditingController(text: '$_closeChaseBalls');
    final wicketsController = TextEditingController(text: '$_maxWicketsInHand');
    final overController = TextEditingController(text: '$_lateStartOver');
    String? error;
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, updateDialog) => AlertDialog(
          backgroundColor: _pressurePanel,
          title: const Text('Pressure rules', style: TextStyle(fontSize: 17)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'A selected rule marks all relevant deliveries in that situation as pressure performance.',
                style: TextStyle(
                  fontSize: 10,
                  color: _pressureMuted,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 11),
              TextField(
                controller: runsController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Close chase: max runs required',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: ballsController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Close chase: max balls remaining',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: wicketsController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Close chase: max wickets in hand',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: overController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Late overs: start at over',
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(
                  error!,
                  style: const TextStyle(
                    color: Color(0xFFF1BD73),
                    fontSize: 10,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final runs = int.tryParse(runsController.text.trim());
                final balls = int.tryParse(ballsController.text.trim());
                final wickets = int.tryParse(wicketsController.text.trim());
                final over = int.tryParse(overController.text.trim());
                if (runs == null ||
                    balls == null ||
                    wickets == null ||
                    over == null ||
                    runs < 1 ||
                    balls < 1 ||
                    wickets < 1 ||
                    wickets > 10 ||
                    over < 1) {
                  updateDialog(
                    () => error =
                        'Enter positive boundaries; wickets in hand must be 1 to 10.',
                  );
                  return;
                }
                Navigator.pop(context, true);
              },
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && mounted) {
      setState(() {
        _closeChaseRuns = int.parse(runsController.text.trim());
        _closeChaseBalls = int.parse(ballsController.text.trim());
        _maxWicketsInHand = int.parse(wicketsController.text.trim());
        _lateStartOver = int.parse(overController.text.trim());
      });
    }
    runsController.dispose();
    ballsController.dispose();
    wicketsController.dispose();
    overController.dispose();
  }

  _PressureAggregate _aggregate(
    List<Map<String, dynamic>> rows,
    String format,
    String period,
  ) {
    final result = _PressureAggregate();
    for (final row in rows) {
      if (format != 'All formats' && _formatForRow(row) != format) continue;
      final dataValue = row['full_data'];
      if (dataValue is! Map) continue;
      final data = Map<String, dynamic>.from(dataValue);
      final infoValue = data['info'];
      if (infoValue is! Map) continue;
      final info = Map<String, dynamic>.from(infoValue);
      if (!_inPeriod(_yearOf(row, info), period)) continue;
      final matchName = widget.player.matchName(info);
      if (!_lineupContains(info['players'], matchName)) continue;
      final matchId = row['match_id']?.toString();
      final innings = data['innings'];
      if (matchId == null || innings is! List) continue;
      final formatName = _formatForRow(row);
      final cap = _oversCap(formatName);
      final knockout = _isKnockout(info);
      for (
        var inningsIndex = 0;
        inningsIndex < innings.length;
        inningsIndex++
      ) {
        final inningsValue = innings[inningsIndex];
        if (inningsValue is! Map || inningsValue['overs'] is! List) continue;
        final inningsData = Map<String, dynamic>.from(inningsValue);
        final overs = inningsData['overs'] as List;
        final chasing = inningsIndex > 0 && cap < 300;
        final target = _targetForInnings(
          innings,
          inningsIndex,
          inningsData,
          chasing,
        );
        final targetValue = inningsData['target'];
        final targetOvers = targetValue is Map ? _int(targetValue['overs']) : 0;
        final inningsCap = targetOvers > 0 ? targetOvers : cap;
        var score = 0;
        var wicketsLost = 0;
        var legalBalls = 0;
        var playerBatted = false;
        var playerBowled = false;
        var pressureTeamRuns = 0;
        var pressureTeamWickets = 0;
        var playerBattedUnderPressure = false;
        var playerBowledUnderPressure = false;
        for (var overIndex = 0; overIndex < overs.length; overIndex++) {
          final overValue = overs[overIndex];
          if (overValue is! Map || overValue['deliveries'] is! List) continue;
          final over = Map<String, dynamic>.from(overValue);
          final overNumber = ((over['over'] as num?)?.toInt() ?? overIndex) + 1;
          for (final deliveryValue in over['deliveries'] as List) {
            if (deliveryValue is! Map) continue;
            final delivery = Map<String, dynamic>.from(deliveryValue);
            final batter = delivery['batter']?.toString();
            final bowler = delivery['bowler']?.toString();
            final runs = delivery['runs'] is Map
                ? delivery['runs'] as Map
                : const {};
            final extras = delivery['extras'] is Map
                ? delivery['extras'] as Map
                : const {};
            final totalRuns = _int(runs['total']);
            final batterRuns = _int(runs['batter']);
            final ballsRemaining = inningsCap * 6 - legalBalls;
            final closeChase =
                _contexts.contains('Close chase') &&
                chasing &&
                target != null &&
                target > score &&
                (target - score) <= _closeChaseRuns &&
                ballsRemaining > 0 &&
                ballsRemaining <= _closeChaseBalls &&
                (10 - wicketsLost) <= _maxWicketsInHand;
            final lateOvers =
                _contexts.contains('Late overs') &&
                overNumber >= _lateStartOver;
            final knockoutMatch = _contexts.contains('Knockout') && knockout;
            final reasons = <String>[
              if (closeChase) 'Close chase',
              if (lateOvers) 'Late overs',
              if (knockoutMatch) 'Knockout',
            ];
            final pressure = reasons.isNotEmpty;
            if (pressure) {
              pressureTeamRuns += totalRuns;
              pressureTeamWickets += _teamWicketCount(delivery['wickets']);
            }
            final isBatter = batter == matchName;
            final isBowler = bowler == matchName;
            if (isBatter) {
              playerBatted = true;
              if (pressure) playerBattedUnderPressure = true;
              result.all._addBatting(
                batterRuns,
                !extras.containsKey('wides'),
                delivery,
              );
              if (pressure) {
                result.pressure._addBatting(
                  batterRuns,
                  !extras.containsKey('wides'),
                  delivery,
                );
              } else {
                result.baseline._addBatting(
                  batterRuns,
                  !extras.containsKey('wides'),
                  delivery,
                );
              }
            }
            if (isBowler) {
              playerBowled = true;
              if (pressure) playerBowledUnderPressure = true;
              final conceded =
                  totalRuns -
                  _int(extras['byes']) -
                  _int(extras['legbyes']) -
                  _int(extras['penalty']);
              final legal =
                  !extras.containsKey('wides') &&
                  !extras.containsKey('noballs');
              final creditedWickets = _creditedWickets(delivery['wickets']);
              result.all._addBowling(conceded, legal, creditedWickets);
              if (pressure) {
                result.pressure._addBowling(conceded, legal, creditedWickets);
              } else {
                result.baseline._addBowling(conceded, legal, creditedWickets);
              }
            }
            if (pressure && (isBatter || isBowler)) {
              result.pressureMatches.add(matchId);
              result.pressureInnings.add('$matchId:$inningsIndex');
              final item = result.matchLog.putIfAbsent(
                matchId,
                () => _PressureMatch(
                  date: row['match_date']?.toString() ?? 'Date unknown',
                  format: formatName,
                  teams: (info['teams'] as List<dynamic>? ?? const [])
                      .map((team) => team.toString())
                      .toList(),
                ),
              );
              item.contexts.addAll(reasons);
              if (isBatter) item.runs += batterRuns;
              if (wicketsLost > item.maxWicketsLost) {
                item.maxWicketsLost = wicketsLost;
              }
              if (isBowler) {
                item.wickets += _creditedWickets(delivery['wickets']);
              }
            }
            score += totalRuns;
            if (!extras.containsKey('wides') &&
                !extras.containsKey('noballs')) {
              legalBalls++;
            }
            final wicketList = delivery['wickets'];
            if (wicketList is List) {
              wicketsLost += wicketList
                  .where(
                    (wicket) =>
                        wicket is Map &&
                        wicket['kind']?.toString() != 'retired hurt',
                  )
                  .length;
            }
          }
        }
        if (playerBatted) {
          result.all.battingInnings.add('$matchId:$inningsIndex');
        }
        if (playerBowled) {
          result.all.bowlingInnings.add('$matchId:$inningsIndex');
        }
        if (playerBattedUnderPressure) {
          result.pressure.battingTeamRuns += pressureTeamRuns;
        }
        if (playerBowledUnderPressure) {
          result.pressure.opponentPressureWickets += pressureTeamWickets;
        }
      }
    }
    return result;
  }

  int? _targetForInnings(
    List innings,
    int index,
    Map<String, dynamic> current,
    bool chasing,
  ) {
    final explicit = current['target'];
    if (explicit is Map && explicit['runs'] is num) {
      return (explicit['runs'] as num).toInt();
    }
    if (!chasing || index == 0) return null;
    final previous = innings[index - 1];
    if (previous is! Map || previous['overs'] is! List) return null;
    var runs = 0;
    for (final over in previous['overs'] as List) {
      if (over is! Map || over['deliveries'] is! List) continue;
      for (final delivery in over['deliveries'] as List) {
        if (delivery is Map && delivery['runs'] is Map) {
          runs += _int((delivery['runs'] as Map)['total']);
        }
      }
    }
    return runs + 1;
  }

  int _oversCap(String format) {
    final type = format.toUpperCase();
    if (type.contains('T10')) return 10;
    if (type.contains('T20')) return 20;
    if (type.contains('ODI')) return 50;
    if (type.contains('TEST')) return 300;
    return 20;
  }

  bool _isKnockout(Map<String, dynamic> info) {
    final event = info['event'];
    final stage = event is Map
        ? event['stage']?.toString().toLowerCase() ?? ''
        : '';
    return const [
      'final',
      'semi',
      'eliminator',
      'quarter',
      'knockout',
    ].any(stage.contains);
  }

  int _creditedWickets(dynamic wickets) {
    if (wickets is! List) return 0;
    return wickets.where((value) {
      if (value is! Map) return false;
      final kind = value['kind']?.toString().toLowerCase() ?? '';
      return !const {
        'run out',
        'retired hurt',
        'retired out',
        'obstructing the field',
      }.contains(kind);
    }).length;
  }

  int _teamWicketCount(dynamic wickets) {
    if (wickets is! List) return 0;
    return wickets
        .where(
          (value) =>
              value is Map &&
              value['kind']?.toString().toLowerCase() != 'retired hurt',
        )
        .length;
  }

  bool _lineupContains(dynamic lineup, String name) =>
      lineup is Map &&
      lineup.values.any((names) => names is List && names.contains(name));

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

  int _int(dynamic value) => value is num ? value.toInt() : 0;

  Widget _errorState(String error) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.bolt_rounded, color: _pressureLime, size: 32),
          const SizedBox(height: 12),
          const Text(
            'Pressure data unavailable',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            error,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _pressureMuted, fontSize: 11),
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

class _PressureAggregate {
  final _Contribution all = _Contribution();
  final _Contribution pressure = _Contribution();
  final _Contribution baseline = _Contribution();
  final Set<String> pressureMatches = {};
  final Set<String> pressureInnings = {};
  final Map<String, _PressureMatch> matchLog = {};
}

class _Contribution {
  int runs = 0;
  int battingBalls = 0;
  int dismissals = 0;
  int fours = 0;
  int sixes = 0;
  int runsConceded = 0;
  int bowlingBalls = 0;
  int wickets = 0;
  int battingTeamRuns = 0;
  int opponentPressureWickets = 0;
  final Set<String> battingInnings = {};
  final Set<String> bowlingInnings = {};

  void _addBatting(
    int runsOffBat,
    bool facedBall,
    Map<dynamic, dynamic> delivery,
  ) {
    runs += runsOffBat;
    if (facedBall) battingBalls++;
    if (runsOffBat == 4) fours++;
    if (runsOffBat == 6) sixes++;
    final wickets = delivery['wickets'];
    if (wickets is List &&
        wickets.any(
          (value) =>
              value is Map &&
              value['player_out'] == delivery['batter'] &&
              value['kind']?.toString().toLowerCase() != 'retired hurt',
        )) {
      dismissals++;
    }
  }

  void _addBowling(int runs, bool legal, int credited) {
    runsConceded += runs;
    if (legal) bowlingBalls++;
    wickets += credited;
  }

  String get strikeRate =>
      battingBalls == 0 ? '—' : (runs * 100 / battingBalls).toStringAsFixed(1);
  String get economy => bowlingBalls == 0
      ? '—'
      : (runsConceded * 6 / bowlingBalls).toStringAsFixed(2);
  String get bowlingAverage =>
      wickets == 0 ? '—' : (runsConceded / wickets).toStringAsFixed(2);
  String get battingAverage =>
      dismissals == 0 ? '—' : (runs / dismissals).toStringAsFixed(1);
  String get bowlingOvers => '${bowlingBalls ~/ 6}.${bowlingBalls % 6}';
}

class _PressureMatch {
  _PressureMatch({
    required this.date,
    required this.format,
    required this.teams,
  });
  final String date;
  final String format;
  final List<String> teams;
  final Set<String> contexts = {};
  int runs = 0;
  int wickets = 0;
  int maxWicketsLost = 0;
}
