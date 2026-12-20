import 'dart:math';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import '../core/account.dart';
import '../core/local.dart';
import '../models/player_record.dart';
import 'showcase.dart';

typedef RowData = Map<String, dynamic>;
double tiedPercentile(List<RowData> rows, String metric, num value) {
  final valid = rows.where((row) => row[metric] is num).toList();
  if (valid.isEmpty) return 0;
  final below = valid.where((row) => row[metric] < value).length;
  final tied = valid.where((row) => row[metric] == value).length;
  return 100 * (below + tied / 2) / valid.length;
}

double distance(RowData a, RowData b, {bool bowling = false}) {
  final deltas = <double>[];
  void add(String key, double scale) {
    final left = a[key], right = b[key];
    if (left is num && right is num) deltas.add((left - right) / scale);
  }

  add('strike_rate', 50);
  add('average', 20);
  add('consistency', 30);
  if (bowling && a['legal'] >= 100 && b['legal'] >= 100) {
    add('economy', 2);
    final aWickets = 6 * a['wickets'] / a['legal'];
    final bWickets = 6 * b['wickets'] / b['legal'];
    deltas.add((aWickets - bWickets) / 1.5);
  }
  return sqrt(
    deltas.map((d) => d * d).reduce((sum, d) => sum + d) / deltas.length,
  );
}

List<RowData> table(List games) {
  final rows = <String, List<int>>{};
  for (final g in games) {
    final winner = g['winner'];
    if (winner == null || !g['teams'].contains(winner)) continue;
    for (final t in g['teams']) {
      final r = rows.putIfAbsent(t, () => [0, 0]);
      r[1]++;
      if (t == winner) r[0]++;
    }
  }
  return rows.entries
      .map<RowData>(
        (e) => {
          'team': e.key,
          'wins': e.value[0],
          'games': e.value[1],
          'rate': e.value[0] * 100 / e.value[1],
        },
      )
      .toList()
    ..sort((a, b) => b['rate'].compareTo(a['rate']));
}

List<RowData> phaseWeaknesses(List games, String target) {
  final totals = <String, RowData>{};
  for (final game in games.where(
    (g) => (g['teams'] as List).contains(target),
  )) {
    final raw =
        jsonDecode(
              utf8.decode(gzip.decode(base64Decode(game['blob'] as String))),
            )
            as Map<String, dynamic>;
    for (final innings in raw['innings'] as List? ?? const []) {
      if (innings['super_over'] == true || innings['team'] == target) continue;
      for (final over in innings['overs'] as List? ?? const []) {
        final number = over['over'] as int;
        final phase = number < 6
            ? 'Powerplay'
            : number < 15
            ? 'Middle'
            : 'Death';
        final key = '${innings["team"]}|$phase';
        final row = totals.putIfAbsent(
          key,
          () => {
            'team': innings['team'],
            'phase': phase,
            'runs': 0,
            'balls': 0,
            'matches': <int>{},
          },
        );
        (row['matches'] as Set<int>).add(game['match_id'] as int);
        for (final ball in over['deliveries'] as List) {
          final extras = ball['extras'] as Map? ?? const {};
          row['runs'] = (row['runs'] as int) + (ball['runs']['total'] as int);
          if (!extras.containsKey('wides') && !extras.containsKey('noballs')) {
            row['balls'] = (row['balls'] as int) + 1;
          }
        }
      }
    }
  }
  return totals.values
      .where((r) => r['balls'] >= 18 && (r['matches'] as Set).length >= 3)
      .map(
        (r) => {
          ...r,
          'innings': (r['matches'] as Set).length,
          'rate': (r['runs'] as int) * 6 / (r['balls'] as int),
        },
      )
      .toList()
    ..sort((a, b) => b['rate'].compareTo(a['rate']));
}

Future<String?> playerAnswer(String query) async {
  final store = await league();
  final q = query.toLowerCase();
  final names = (store['ranks'] as List)
      .cast<RowData>()
      .where((r) => q.contains((r['name'] as String).toLowerCase()))
      .take(2)
      .toList();
  if (names.isEmpty) return null;
  final lines = <String>['Local • bundled PSL 2016–2026 • Cricsheet'];
  for (final p in names) {
    final scores = <int>[];
    for (final g in store['matches']) {
      final l = (g['lines'] as List)
          .where((l) => l['player_id'] == p['player_id'] && l['balls'] > 0)
          .firstOrNull;
      if (l != null) scores.add(l['runs']);
      if (scores.length == 5) break;
    }
    lines.add(
      '${p["name"]} • ${p["matches"]} matches, ${p["runs"]} runs, ${p["wickets"]} wickets. Last batting scores, latest first: ${scores.isEmpty ? "unavailable" : scores.join(", ")}. Consistency: ${p["consistency"]?.toStringAsFixed(1) ?? "insufficient data"}.',
    );
  }
  return lines.join('\n');
}

Future<String?> teamAnswer(String query) async {
  final store = await league();
  final q = query.toLowerCase();
  final games = store['matches'] as List;
  final names = games
      .expand((game) => game['teams'] as List)
      .toSet()
      .cast<String>()
      .where((name) => q.contains(name.toLowerCase()))
      .toList();
  if (names.isEmpty) return null;
  final records = table(games);
  final lines = <String>['Local • bundled PSL 2016–2026 • Cricsheet'];
  for (final name in names.take(2)) {
    final row = records.where((record) => record['team'] == name).firstOrNull;
    if (row == null) {
      lines.add('$name • no decisive match records in the bundled archive.');
    } else {
      lines.add(
        '$name • ${row["wins"]} wins from ${row["games"]} decisive matches (${row["rate"].toStringAsFixed(1)}% win rate).',
      );
    }
  }
  return lines.join('\n');
}

class Scouting extends StatefulWidget {
  const Scouting({super.key});
  @override
  State<Scouting> createState() => _ScoutingState();
}

class _ScoutingState extends State<Scouting> {
  String? id, team;
  String query = '';
  bool includeBowling = true;
  String benchmarkCohort = 'All players';
  final selected = <String>{};
  final roles = <String, String>{};
  late final data = league();

  @override
  void initState() {
    super.initState();
    for (final entry in (account.data['scouting_xi'] as List? ?? const [])) {
      if (entry is Map && entry['player_id'] is String) {
        selected.add(entry['player_id'] as String);
        if (entry['role'] is String) {
          roles[entry['player_id'] as String] = entry['role'] as String;
        }
      }
    }
  }

  Future<void> _saveXI() async {
    account.data['scouting_xi'] = [
      for (final playerId in selected)
        {'player_id': playerId, 'role': roles[playerId] ?? 'Batter'},
    ];
    try {
      await account.save();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save the selected XI.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('PSL scouting lab')),
    body: FutureBuilder(
      future: data,
      builder: (_, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Offline archive unavailable.'));
        }
        if (!snapshot.hasData) return const LinearProgressIndicator();
        final store = snapshot.data!;
        final all = (store['ranks'] as List).cast<RowData>();
        final pool = all
            .where(
              (p) =>
                  p['balls'] >= 100 &&
                  p['average'] != null &&
                  p['consistency'] != null,
            )
            .toList();
        final cohort = all.where((player) {
          final batting = (player['balls'] as num) >= 100;
          final bowling = (player['legal'] as num) >= 100;
          return switch (benchmarkCohort) {
            'Batters' => batting,
            'Bowlers' => bowling,
            'All-rounders' => batting && bowling,
            _ => true,
          };
        }).toList();
        final focus = pool.firstWhere(
          (p) => p['player_id'] == (id ?? '8a75e999'),
          orElse: () => pool.first,
        );
        final near = pool.where((p) => p != focus).toList()
          ..sort(
            (a, b) => distance(
              a,
              focus,
              bowling: includeBowling,
            ).compareTo(distance(b, focus, bowling: includeBowling)),
          );
        final games = store['matches'] as List;
        final teams = table(games);
        final target = team ?? teams.first['team'] as String;
        final against = table(
          games.where((g) => g['teams'].contains(target)).toList(),
        ).where((r) => r['team'] != target && r['games'] >= 5);
        final weaknesses = phaseWeaknesses(games, target);
        final xi = all.where((p) => selected.contains(p['player_id']));
        final profiles = {
          for (final row in store['players'])
            row['player_id']: PlayerRecord.fromSupabase(row),
        };
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Bundled Cricsheet PSL • 2016–2026 • independent of remote filters',
            ),
            ExpansionTile(
              initiallyExpanded: true,
              title: const Text('Team win percentages'),
              children: [
                for (final t in teams)
                  ListTile(
                    title: Text(t['team']),
                    subtitle: Text(
                      '${t["wins"]} wins / ${t["games"]} decisive matches',
                    ),
                    trailing: Text('${t["rate"].toStringAsFixed(1)}%'),
                  ),
              ],
            ),
            const Text('Opponent analysis'),
            DropdownButton<String>(
              isExpanded: true,
              value: target,
              items: [
                for (final t in teams)
                  DropdownMenuItem(value: t['team'], child: Text(t['team'])),
              ],
              onChanged: (v) => setState(() => team = v),
            ),
            const Text(
              'Opponents with the highest win rates against this team • minimum 5 decisive meetings',
            ),
            for (final t in against.take(3))
              ListTile(
                title: Text(t['team']),
                subtitle: Text('${t["wins"]} wins from ${t["games"]} meetings'),
              ),
            const SizedBox(height: 8),
            const Text(
              'Phase scoring conceded • opponents batting against this team',
            ),
            const Text(
              'Highest opponent run rates, minimum 3 matches and 18 legal balls.',
            ),
            for (final weakness in weaknesses.take(5))
              ListTile(
                title: Text('${weakness["team"]} • ${weakness["phase"]}'),
                subtitle: Text(
                  '${weakness["runs"]} runs in ${weakness["balls"]} legal balls • ${weakness["innings"]} matches',
                ),
                trailing: Text('${weakness["rate"].toStringAsFixed(1)} RR'),
              ),
            const Divider(),
            const Text('Batting peers • 100+ balls and defined metrics'),
            DropdownButton<String>(
              isExpanded: true,
              value: focus['player_id'],
              items: [
                for (final p in pool)
                  DropdownMenuItem(
                    value: p['player_id'],
                    child: Text(p['name']),
                  ),
              ],
              onChanged: (v) => setState(() => id = v),
            ),
            DropdownButton<String>(
              value: benchmarkCohort,
              isExpanded: true,
              items: const ['All players', 'Batters', 'Bowlers', 'All-rounders']
                  .map(
                    (value) => DropdownMenuItem(
                      value: value,
                      child: Text('Benchmark cohort: $value'),
                    ),
                  )
                  .toList(),
              onChanged: (value) =>
                  setState(() => benchmarkCohort = value ?? 'All players'),
            ),
            for (final k in ['average', 'strike_rate', 'consistency'])
              if (focus[k] is num && cohort.any((row) => row[k] is num))
                ListTile(
                  title: Text(k.replaceAll('_', ' ')),
                  subtitle: LinearProgressIndicator(
                    value: tiedPercentile(cohort, k, focus[k] as num) / 100,
                  ),
                  trailing: Text(
                    '${tiedPercentile(cohort, k, focus[k] as num).round()}%',
                  ),
                )
              else
                ListTile(
                  title: Text(k.replaceAll('_', ' ')),
                  subtitle: const Text(
                    'Insufficient player data for this cohort.',
                  ),
                ),
            const Text(
              'Percent of qualifying players at or below this value. Closest profiles by scaled Euclidean distance:',
            ),
            SwitchListTile(
              title: const Text(
                'Include bowling profile when both have 100+ legal balls',
              ),
              value: includeBowling,
              onChanged: (value) => setState(() => includeBowling = value),
            ),
            for (final r in near.take(3))
              ListTile(
                leading: PlayerAvatar(profiles[r['player_id']]!),
                title: Text(r['name']),
                trailing: Text(
                  distance(
                    r,
                    focus,
                    bowling: includeBowling,
                  ).toStringAsFixed(2),
                ),
              ),
            const Divider(),
            Text(
              'Build an XI • ${xi.length}/11',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(
              'Historical coverage: ${xi.where((p) => p["balls"] >= 100).length} faced 100+ balls, ${xi.where((p) => p["legal"] >= 100).length} bowled 100+ balls. These groups may overlap.',
            ),
            Text(
              'Role coverage: ${roles.values.where((r) => r == "Wicketkeeper").length} wicketkeeper, ${roles.values.where((r) => r == "Bowler").length} bowler, ${roles.values.where((r) => r == "All-rounder").length} all-rounder assigned.',
            ),
            if (selected.length == 11 && !roles.values.contains('Wicketkeeper'))
              const ListTile(
                leading: Icon(Icons.warning_amber),
                title: Text(
                  'Assign at least one wicketkeeper role to complete the XI.',
                ),
              ),
            Wrap(
              children: [
                for (final r in xi)
                  SizedBox(
                    width: 330,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ListTile(
                              dense: true,
                              title: Text(r['name']),
                              subtitle: Text(
                                'Batting eligible: ${r["balls"] >= 100 ? "yes" : "limited sample"} • Bowling eligible: ${r["legal"] >= 100 ? "yes" : "limited sample"}',
                              ),
                              trailing: IconButton(
                                tooltip: 'Remove from XI',
                                onPressed: () {
                                  setState(() {
                                    selected.remove(r['player_id']);
                                    roles.remove(r['player_id']);
                                  });
                                  _saveXI();
                                },
                                icon: const Icon(Icons.close),
                              ),
                            ),
                            DropdownButtonFormField<String>(
                              initialValue: roles[r['player_id']],
                              decoration: const InputDecoration(
                                labelText: 'Squad role',
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'Wicketkeeper',
                                  child: Text('Wicketkeeper'),
                                ),
                                DropdownMenuItem(
                                  value: 'Batter',
                                  child: Text('Batter'),
                                ),
                                DropdownMenuItem(
                                  value: 'All-rounder',
                                  child: Text('All-rounder'),
                                ),
                                DropdownMenuItem(
                                  value: 'Bowler',
                                  child: Text('Bowler'),
                                ),
                              ],
                              onChanged: (role) {
                                setState(() {
                                  if (role == null) {
                                    roles.remove(r['player_id']);
                                  } else {
                                    roles[r['player_id']] = role;
                                  }
                                });
                                _saveXI();
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            TextField(
              decoration: const InputDecoration(hintText: 'Find PSL players'),
              onChanged: (v) => setState(() => query = v.toLowerCase()),
            ),
            for (final r
                in all
                    .where(
                      (r) => r['name'].toString().toLowerCase().contains(query),
                    )
                    .take(15))
              CheckboxListTile(
                title: Text(r['name']),
                value: selected.contains(r['player_id']),
                onChanged: (v) {
                  setState(() {
                    if (v == false) {
                      selected.remove(r['player_id']);
                      roles.remove(r['player_id']);
                    } else if (selected.length < 11) {
                      selected.add(r['player_id']);
                      roles.putIfAbsent(
                        r['player_id'] as String,
                        () => 'Batter',
                      );
                    }
                  });
                  _saveXI();
                },
              ),
          ],
        );
      },
    ),
  );
}
