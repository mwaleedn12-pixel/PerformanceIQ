import 'features/charts.dart';
import 'features/lab.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'core/archive.dart' as http;
import 'core/local.dart' as local;

import 'core/supabase_config.dart';
import 'models/match_record.dart';

class MatchDetailScreen extends StatefulWidget {
  const MatchDetailScreen({super.key, required this.match});

  final MatchRecord match;

  @override
  State<MatchDetailScreen> createState() => _MatchDetailScreenState();
}

class _MatchDetailScreenState extends State<MatchDetailScreen> {
  Map<String, dynamic>? _data;
  String? _error;
  bool _usingOffline = false;
  bool _loading = true;
  late int _powerplayEnd;
  late int _middleEnd;

  Widget _panel(Widget child) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFF263956)),
    ),
    child: child,
  );

  @override
  void initState() {
    super.initState();
    final type = widget.match.matchType?.toUpperCase() ?? 'T20';
    if (type.contains('ODI')) {
      _powerplayEnd = 10;
      _middleEnd = 40;
    } else if (type.contains('T10')) {
      _powerplayEnd = 2;
      _middleEnd = 7;
    } else if (type.contains('TEST')) {
      _powerplayEnd = 30;
      _middleEnd = 80;
    } else {
      _powerplayEnd = 6;
      _middleEnd = 15;
    }
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _usingOffline = false;
    });
    try {
      final uri = Uri.parse('${SupabaseConfig.url}/rest/v1/cricket_matches')
          .replace(
            queryParameters: {
              'select': 'full_data',
              'match_id': 'eq.${widget.match.matchId}',
              'limit': '1',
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
        throw StateError('Match data request returned ${response.statusCode}.');
      }
      final rows = jsonDecode(response.body) as List<dynamic>;
      if (rows.isEmpty) {
        throw StateError('No innings data was found for this match.');
      }
      final data = Map<String, dynamic>.from(rows.first['full_data'] as Map);
      if (!mounted) {
        return;
      }
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (error) {
      try {
        final fallback = await local.offline(
          Uri.parse('${SupabaseConfig.url}/rest/v1/cricket_matches').replace(
            queryParameters: {
              'select': 'full_data',
              'match_id': 'eq.${widget.match.matchId}',
              'limit': '1',
            },
          ),
        );
        if (fallback.statusCode != 200) {
          throw StateError('Bundled archive unavailable');
        }
        final rows = jsonDecode(fallback.body) as List<dynamic>;
        if (rows.isEmpty) {
          throw StateError('Match is not in the bundled archive');
        }
        if (!mounted) return;
        setState(() {
          _data = Map<String, dynamic>.from(rows.first['full_data'] as Map);
          _usingOffline = true;
          _error = 'Remote match unavailable; showing bundled archive data.';
          _loading = false;
        });
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _error = error.toString();
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final match = widget.match;
    final teams = match.teams;
    final innings = (_data?['innings'] as List<dynamic>?) ?? const [];
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        title: const Text('Match details'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
          children: [
            _hero(match),
            if (_usingOffline)
              const ListTile(
                leading: Icon(Icons.cloud_off),
                title: Text('Offline match data'),
              ),
            if (_data != null)
              FilledButton.icon(
                onPressed: () => showReport(context, report(_data!)),
                icon: const Icon(Icons.article),
                label: const Text('Generate report'),
              ),
            const SizedBox(height: 18),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(36),
                child: Center(
                  child: CircularProgressIndicator(color: Color(0xFF00D4FF)),
                ),
              )
            else if (_error != null && _data == null)
              _errorCard()
            else if (innings.isEmpty)
              _panel(
                const Text(
                  'No innings scorecard is available for this match.',
                  style: TextStyle(color: Color(0xFF94A3B8)),
                ),
              )
            else
              ...innings.asMap().entries.expand((entry) {
                final inningsData = Map<String, dynamic>.from(
                  entry.value as Map,
                );
                return [
                  overChart(inningsData),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _inningsCard(inningsData, entry.key, teams),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: _phaseAnalyticsCard(inningsData, entry.key, teams),
                  ),
                ];
              }),
            if (_data?['meta'] is Map &&
                (_data!['meta'] as Map)['data_version'] != null)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Scorecard sourced from Cricsheet ball-by-ball data.',
                  style: TextStyle(fontSize: 10, color: Color(0xFF94A3B8)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _hero(MatchRecord match) {
    final teams = match.teams;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF153353), Color(0xFF131C30)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF263956)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.sports_cricket_rounded,
                color: Color(0xFF00D4FF),
                size: 17,
              ),
              SizedBox(width: 8),
              Text(
                'MATCH CENTRE',
                style: TextStyle(
                  color: Color(0xFF00D4FF),
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Text(
                  teams.isNotEmpty ? teams[0] : 'Team 1',
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const Text(
                'VS',
                style: TextStyle(
                  fontSize: 10,
                  color: Color(0xFF94A3B8),
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  teams.length > 1 ? teams[1] : 'Team 2',
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            [
              match.matchType,
              match.eventName,
              match.matchDate,
            ].whereType<String>().where((s) => s.isNotEmpty).join('  ·  '),
            style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
          ),
          if (match.venue?.isNotEmpty == true) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  Icons.place_outlined,
                  size: 14,
                  color: Color(0xFF94A3B8),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    match.venue!,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF94A3B8),
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (match.winner?.isNotEmpty == true) ...[
            const SizedBox(height: 12),
            Text(
              '${match.winner} won',
              style: const TextStyle(
                color: Color(0xFF00D4FF),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _errorCard() => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFF2A2016),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Could not load scorecard',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 5),
        Text(
          _error!,
          style: const TextStyle(fontSize: 11, color: Color(0xFFCFB9A0)),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ),
      ],
    ),
  );

  Widget _inningsCard(
    Map<String, dynamic> innings,
    int index,
    List<String> matchTeams,
  ) {
    final team =
        innings['team'] as String? ??
        (index < matchTeams.length
            ? matchTeams[index]
            : 'Innings ${index + 1}');
    final overs = (innings['overs'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();
    final deliveries = <Map<String, dynamic>>[];
    for (final over in overs) {
      deliveries.addAll(
        (over['deliveries'] as List<dynamic>? ?? const [])
            .cast<Map<String, dynamic>>(),
      );
    }
    final batting = <String, _BattingLine>{};
    final bowling = <String, _BowlingLine>{};
    final partnerships = <_Partnership>[];
    String? currentBatter, currentPartner;
    var standRuns = 0, standBalls = 0;
    var total = 0;
    var wickets = 0;
    var legalBalls = 0;
    for (final ball in deliveries) {
      final runs = Map<String, dynamic>.from(ball['runs'] as Map? ?? const {});
      final extras = Map<String, dynamic>.from(
        ball['extras'] as Map? ?? const {},
      );
      final batter = ball['batter'] as String? ?? 'Unknown';
      final nonStriker = ball['non_striker'] as String? ?? 'Unknown';
      if (currentBatter == null || currentPartner == null) {
        currentBatter = batter;
        currentPartner = nonStriker;
        standRuns = 0;
        standBalls = 0;
      }
      final bowler = ball['bowler'] as String? ?? 'Unknown';
      final batterRuns = _int(runs['batter']);
      final extraRuns = extras.values.fold<int>(
        0,
        (sum, value) => sum + _int(value),
      );
      final conceded =
          batterRuns +
          extraRuns -
          _int(extras['byes']) -
          _int(extras['legbyes']) -
          _int(extras['penalty']);
      total += _int(runs['total']);
      standRuns += _int(runs['total']);
      final bat = batting.putIfAbsent(batter, _BattingLine.new);
      bat.runs += batterRuns;
      if (!extras.containsKey('wides')) {
        bat.balls++;
      }
      if (batterRuns == 4) {
        bat.fours++;
      }
      if (batterRuns == 6) {
        bat.sixes++;
      }
      if (!extras.containsKey('wides') && !extras.containsKey('noballs')) {
        legalBalls++;
      }
      if (!extras.containsKey('wides') && !extras.containsKey('noballs')) {
        standBalls++;
      }
      final bowl = bowling.putIfAbsent(bowler, _BowlingLine.new);
      bowl.runs += conceded;
      if (!extras.containsKey('wides') && !extras.containsKey('noballs')) {
        bowl.balls++;
      }
      for (final wicketValue
          in (ball['wickets'] as List<dynamic>? ?? const [])) {
        final wicket = Map<String, dynamic>.from(wicketValue as Map);
        wickets++;
        final out = wicket['player_out'] as String?;
        if (out != null) {
          batting.putIfAbsent(out, _BattingLine.new).dismissal = _dismissal(
            wicket,
          );
        }
        final kind = wicket['kind'] as String? ?? '';
        if (!{
          'run out',
          'retired hurt',
          'retired out',
          'obstructing the field',
        }.contains(kind)) {
          bowl.wickets++;
        }
      }
      if ((ball['wickets'] as List<dynamic>? ?? const []).isNotEmpty) {
        partnerships.add(
          _Partnership(currentBatter, currentPartner, standRuns, standBalls),
        );
        currentBatter = null;
        currentPartner = null;
      }
    }
    if (currentBatter != null && currentPartner != null) {
      partnerships.add(
        _Partnership(currentBatter, currentPartner, standRuns, standBalls),
      );
    }
    final runRate = legalBalls == 0
        ? '0.00'
        : (total * 6 / legalBalls).toStringAsFixed(2);
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF263956)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 14, 15, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    team,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  '$total/$wickets',
                  style: const TextStyle(
                    color: Color(0xFF00D4FF),
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '(${legalBalls ~/ 6}.${legalBalls % 6})',
                  style: const TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15),
            child: Text(
              'RUN RATE  $runRate',
              style: const TextStyle(
                color: Color(0xFF94A3B8),
                fontSize: 9,
                letterSpacing: .8,
              ),
            ),
          ),
          const SizedBox(height: 14),
          _tableHeader('BATTING', 'R     B     4s   6s'),
          ...batting.entries.map(
            (entry) => _scoreRow(
              entry.key,
              entry.value.dismissal,
              '${entry.value.runs}    ${entry.value.balls}    ${entry.value.fours}    ${entry.value.sixes}',
            ),
          ),
          if (partnerships.isNotEmpty) ...[
            const SizedBox(height: 10),
            _tableHeader('PARTNERSHIPS', 'RUNS   BALLS'),
            for (var i = 0; i < partnerships.length; i++)
              _scoreRow(
                '${i + 1}. ${partnerships[i].batter} & ${partnerships[i].partner}',
                null,
                '${partnerships[i].runs}      ${partnerships[i].balls}',
              ),
          ],
          const SizedBox(height: 12),
          _tableHeader('BOWLING', 'O       R      W'),
          ...bowling.entries.map(
            (entry) => _scoreRow(
              entry.key,
              null,
              '${entry.value.balls ~/ 6}.${entry.value.balls % 6}      ${entry.value.runs}      ${entry.value.wickets}',
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _phaseAnalyticsCard(
    Map<String, dynamic> innings,
    int inningsIndex,
    List<String> matchTeams,
  ) {
    final phasePowerplayEnd = _scaledPhaseBoundary(
      _powerplayEnd,
      isMiddle: false,
    );
    final phaseMiddleEnd = _scaledPhaseBoundary(_middleEnd, isMiddle: true);
    final team =
        innings['team'] as String? ??
        (inningsIndex < matchTeams.length
            ? matchTeams[inningsIndex]
            : 'Innings ${inningsIndex + 1}');
    final overs = (innings['overs'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();
    final phases = List<_PhaseStats>.generate(3, (_) => _PhaseStats());
    for (var index = 0; index < overs.length; index++) {
      final over = overs[index];
      final overNumber = ((over['over'] as num?)?.toInt() ?? index) + 1;
      final phaseIndex = overNumber <= phasePowerplayEnd
          ? 0
          : overNumber <= phaseMiddleEnd
          ? 1
          : 2;
      final phase = phases[phaseIndex];
      final deliveries = (over['deliveries'] as List<dynamic>? ?? const []);
      for (final deliveryValue in deliveries) {
        if (deliveryValue is! Map) continue;
        final delivery = Map<String, dynamic>.from(deliveryValue);
        final runs = delivery['runs'] is Map
            ? Map<String, dynamic>.from(delivery['runs'] as Map)
            : const <String, dynamic>{};
        final extras = delivery['extras'] is Map
            ? Map<String, dynamic>.from(delivery['extras'] as Map)
            : const <String, dynamic>{};
        final batterRuns = _int(runs['batter']);
        final totalRuns = _int(runs['total']);
        final byes = _int(extras['byes']);
        final legbyes = _int(extras['legbyes']);
        final penalty = _int(extras['penalty']);
        phase.runs += totalRuns;
        phase.runsConceded += totalRuns - byes - legbyes - penalty;
        if (!extras.containsKey('wides') && !extras.containsKey('noballs')) {
          phase.legalBalls++;
          if (totalRuns == 0) phase.dots++;
        }
        if (batterRuns == 4) phase.fours++;
        if (batterRuns == 6) phase.sixes++;
        final wickets = delivery['wickets'];
        if (wickets is List) {
          for (final wicketValue in wickets) {
            if (wicketValue is! Map ||
                wicketValue['kind']?.toString().toLowerCase() ==
                    'retired hurt') {
              continue;
            }
            phase.wickets++;
            final kind = wicketValue['kind']?.toString().toLowerCase() ?? '';
            if (!const {
              'run out',
              'retired out',
              'obstructing the field',
            }.contains(kind)) {
              phase.creditedWickets++;
            }
          }
        }
      }
    }
    final maxRate = phases
        .map((phase) => phase.runRateValue)
        .fold<double>(
          0,
          (previous, value) => previous > value ? previous : value,
        );
    final format = widget.match.matchType?.toUpperCase() ?? 'T20';
    final names = format.contains('TEST')
        ? const ['Opening', 'Middle', 'Closing']
        : const ['Powerplay', 'Middle', 'Death'];
    final labels = [
      'Overs 1–$phasePowerplayEnd',
      'Overs ${phasePowerplayEnd + 1}–$phaseMiddleEnd',
      'Overs ${phaseMiddleEnd + 1}+ ',
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFF263956)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'MATCH PHASE ANALYTICS',
                  style: TextStyle(
                    color: Color(0xFF00D4FF),
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .9,
                  ),
                ),
              ),
              Text(
                team,
                style: const TextStyle(fontSize: 9, color: Color(0xFF94A3B8)),
              ),
              IconButton(
                tooltip: 'Change phase boundaries',
                visualDensity: VisualDensity.compact,
                onPressed: _editPhaseBoundaries,
                icon: const Icon(Icons.tune_rounded, size: 17),
              ),
            ],
          ),
          const SizedBox(height: 3),
          const Text(
            'Run rate bars show scoring trend across the innings; bowling economy is shown per legal over.',
            style: TextStyle(
              fontSize: 9,
              color: Color(0xFF94A3B8),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 11),
          ...List.generate(3, (index) {
            final phase = phases[index];
            final rateValue = maxRate == 0 ? 0.0 : phase.runRateValue / maxRate;
            return Padding(
              padding: EdgeInsets.only(bottom: index == 2 ? 0 : 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${names[index]}  ·  ${labels[index].trim()}',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Text(
                        '${phase.runs}/${phase.wickets}',
                        style: const TextStyle(
                          color: Color(0xFF00D4FF),
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '(${phase.legalBalls ~/ 6}.${phase.legalBalls % 6})',
                        style: const TextStyle(
                          color: Color(0xFF94A3B8),
                          fontSize: 9,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: rateValue,
                      minHeight: 4,
                      color: index == 0
                          ? const Color(0xFF00D4FF)
                          : index == 1
                          ? const Color(0xFF84C97A)
                          : const Color(0xFF65C9D5),
                      backgroundColor: const Color(0xFF263956),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    children: [
                      _phaseMetric('RR', phase.runRate),
                      _phaseMetric('Econ', phase.economy),
                      _phaseMetric('Wkts', '${phase.creditedWickets} credited'),
                      _phaseMetric('4s/6s', '${phase.fours}/${phase.sixes}'),
                      _phaseMetric('Dots', phase.dotRate),
                    ],
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 9),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _editPhaseBoundaries,
              icon: const Icon(Icons.tune_rounded, size: 14),
              label: const Text(
                'Configure phase overs',
                style: TextStyle(fontSize: 10),
              ),
            ),
          ),
        ],
      ),
    );
  }

  int _scaledPhaseBoundary(int boundary, {required bool isMiddle}) {
    final info = _data?['info'];
    final scheduledOvers = info is Map
        ? (info['overs'] as num?)?.toInt()
        : null;
    final format = widget.match.matchType?.toUpperCase() ?? 'T20';
    final standardOvers = format.contains('ODI')
        ? 50
        : format.contains('T10')
        ? 10
        : format.contains('TEST')
        ? 90
        : 20;
    if (scheduledOvers == null || scheduledOvers <= 0) return boundary;
    final scaled = (boundary * scheduledOvers / standardOvers).round();
    if (scheduledOvers == 1) return 1;
    return isMiddle
        ? scaled.clamp(2, scheduledOvers)
        : scaled.clamp(1, scheduledOvers - 1);
  }

  Widget _phaseMetric(String label, String value) => RichText(
    text: TextSpan(
      style: const TextStyle(fontSize: 8, color: Color(0xFF94A3B8)),
      children: [
        TextSpan(
          text: '$label ',
          style: const TextStyle(
            color: Color(0xFF94A3B8),
            fontWeight: FontWeight.w700,
          ),
        ),
        TextSpan(text: value),
      ],
    ),
  );

  Future<void> _editPhaseBoundaries() async {
    final powerplayController = TextEditingController(text: '$_powerplayEnd');
    final middleController = TextEditingController(text: '$_middleEnd');
    String? validationError;
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, updateDialog) => AlertDialog(
          backgroundColor: Theme.of(context).colorScheme.surface,
          title: const Text(
            'Configure innings phases',
            style: TextStyle(fontSize: 17),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Set the final over included in Powerplay and Middle. Death phase begins on the next over.',
                style: TextStyle(
                  color: Color(0xFF94A3B8),
                  fontSize: 11,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: powerplayController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Powerplay ends after over',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: middleController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Middle phase ends after over',
                ),
              ),
              if (validationError != null) ...[
                const SizedBox(height: 8),
                Text(
                  validationError!,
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
                final powerplay = int.tryParse(powerplayController.text.trim());
                final middle = int.tryParse(middleController.text.trim());
                if (powerplay == null ||
                    middle == null ||
                    powerplay < 1 ||
                    middle <= powerplay) {
                  updateDialog(
                    () => validationError =
                        'Enter positive overs, with Middle ending after Powerplay.',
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
      final powerplay = int.parse(powerplayController.text.trim());
      final middle = int.parse(middleController.text.trim());
      setState(() {
        _powerplayEnd = powerplay;
        _middleEnd = middle;
      });
    }
    powerplayController.dispose();
    middleController.dispose();
  }

  Widget _tableHeader(String title, String columns) => Padding(
    padding: const EdgeInsets.fromLTRB(15, 7, 15, 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              color: Color(0xFF94A3B8),
              letterSpacing: .8,
            ),
          ),
        ),
        Text(
          columns,
          style: const TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w700,
            color: Color(0xFF94A3B8),
          ),
        ),
      ],
    ),
  );

  Widget _scoreRow(String name, String? note, String figures) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (note != null)
                Text(
                  note,
                  style: const TextStyle(fontSize: 9, color: Color(0xFF94A3B8)),
                ),
            ],
          ),
        ),
        Text(
          figures,
          style: const TextStyle(fontSize: 10, color: Color(0xFF94A3B8)),
        ),
      ],
    ),
  );

  String _dismissal(Map<String, dynamic> wicket) {
    final kind = (wicket['kind'] as String? ?? 'out').replaceAll('_', ' ');
    final fielders = (wicket['fielders'] as List<dynamic>? ?? const [])
        .map((f) => (f as Map)['name'])
        .whereType<String>()
        .join(', ');
    return fielders.isEmpty ? kind : '$kind, $fielders';
  }

  int _int(dynamic value) => value is num ? value.toInt() : 0;
}

class _BattingLine {
  int runs = 0;
  int balls = 0;
  int fours = 0;
  int sixes = 0;
  String? dismissal;
}

class _Partnership {
  const _Partnership(this.batter, this.partner, this.runs, this.balls);
  final String batter, partner;
  final int runs, balls;
}

class _BowlingLine {
  int balls = 0;
  int runs = 0;
  int wickets = 0;
}

class _PhaseStats {
  int runs = 0;
  int runsConceded = 0;
  int legalBalls = 0;
  int wickets = 0;
  int creditedWickets = 0;
  int dots = 0;
  int fours = 0;
  int sixes = 0;

  double get runRateValue => legalBalls == 0 ? 0 : runs * 6 / legalBalls;
  String get runRate => legalBalls == 0 ? '—' : runRateValue.toStringAsFixed(2);
  String get economy => legalBalls == 0
      ? '—'
      : (runsConceded * 6 / legalBalls).toStringAsFixed(2);
  String get dotRate => legalBalls == 0
      ? '—'
      : '${(dots * 100 / legalBalls).toStringAsFixed(0)}%';
}
