import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/account.dart';
import '../core/design.dart';
import '../core/local.dart';
import '../models/player_record.dart';
import 'scouting.dart';
import 'showcase.dart';

const metrics = {
  'runs': 'Runs',
  'wickets': 'Wickets',
  'average': 'Batting average',
  'strike_rate': 'Strike rate',
  'economy': 'Economy',
  'sixes': 'Sixes',
  'fours': 'Fours',
  'catches': 'Catches',
  'consistency': 'Consistency',
  'recent': 'Recent runs / innings',
};

const teamMetrics = {
  'win_rate': 'Win percentage',
  'wins': 'Wins',
  'matches': 'Decisive matches',
};

class RankingFilterOptions {
  const RankingFilterOptions({
    required this.formats,
    required this.seasons,
    required this.events,
  });

  final List<String> formats;
  final List<String> seasons;
  final List<String> events;
}

Future<RankingFilterOptions> rankingFilterOptions() async {
  final rows = <Map<String, dynamic>>[];
  if (db == null) {
    rows.addAll(
      ((await league())['matches'] as List).cast<Map<String, dynamic>>(),
    );
  } else {
    var offset = 0;
    while (true) {
      final page = await db!
          .from('cricket_matches')
          .select('match_type,season,event_name')
          .order('match_date', ascending: false)
          .range(offset, offset + 999)
          .timeout(const Duration(seconds: 25));
      rows.addAll(List<Map<String, dynamic>>.from(page));
      if (page.length < 1000) break;
      offset += 1000;
    }
  }

  List<String> values(String key) =>
      rows
          .map((row) => row[key]?.toString())
          .whereType<String>()
          .where((value) => value.isNotEmpty)
          .toSet()
          .toList()
        ..sort((a, b) => b.compareTo(a));

  return RankingFilterOptions(
    formats: values('match_type'),
    seasons: values('season'),
    events: values('event_name')..sort(),
  );
}

Future<List<Map<String, dynamic>>> ranking(
  String metric, {
  String? format,
  String? event,
  String? season,
  DateTimeRange? dateRange,
  int minimum = 1,
  int offset = 0,
}) async {
  if (db == null) {
    return offlineRanks(
      metric,
      minimum,
      offset,
      format: format,
      event: event,
      season: season,
      fromDate: dateRange == null ? null : _isoDate(dateRange.start),
      throughDate: dateRange == null ? null : _isoDate(dateRange.end),
    );
  }
  var q = db!
      .rpc(
        'rankings',
        params: {
          'fmt': format,
          'event_filter': event,
          'yr': season,
          'from_date': dateRange == null ? null : _isoDate(dateRange.start),
          'thru_date': dateRange == null ? null : _isoDate(dateRange.end),
        },
      )
      .gte('matches', minimum)
      .not(metric, 'is', null);
  if (metric == 'strike_rate' || metric == 'average') q = q.gte('balls', 30);
  if (metric == 'economy') q = q.gte('legal', 30);
  final rows = await q
      .order(metric, ascending: metric == 'economy')
      .order('name')
      .range(offset, offset + 24)
      .timeout(const Duration(seconds: 25));
  return List<Map<String, dynamic>>.from(rows);
}

Future<List<Map<String, dynamic>>> teamRanking(
  String metric, {
  String? format,
  String? event,
  String? season,
  DateTimeRange? dateRange,
  int minimum = 1,
  int offset = 0,
}) async {
  final fromDate = dateRange == null ? null : _isoDate(dateRange.start);
  final throughDate = dateRange == null ? null : _isoDate(dateRange.end);
  if (db == null) {
    return offlineTeamRanks(
      metric,
      minimum,
      offset,
      format: format,
      event: event,
      season: season,
      fromDate: fromDate,
      throughDate: throughDate,
    );
  }
  final rows = await db!
      .rpc(
        'team_rankings',
        params: {
          'fmt': format,
          'event_filter': event,
          'yr': season,
          'from_date': fromDate,
          'thru_date': throughDate,
          'minimum': minimum,
        },
      )
      .order(metric, ascending: false)
      .order('team')
      .range(offset, offset + 24)
      .timeout(const Duration(seconds: 25));
  return List<Map<String, dynamic>>.from(rows);
}

String _isoDate(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

class Rankings extends StatefulWidget {
  const Rankings(this.players, this.open, {super.key});
  final List<PlayerRecord> players;
  final ValueChanged<PlayerRecord> open;
  @override
  State<Rankings> createState() => _RankingsState();
}

class _RankingsState extends State<Rankings> {
  String entity = 'Players', metric = 'runs';
  String format = 'All', season = 'All', event = 'All';
  int offset = 0, min = 1;
  DateTimeRange? dateRange;
  late Future<RankingFilterOptions> filters;
  late Future<List<Map<String, dynamic>>> rows;
  @override
  void initState() {
    super.initState();
    filters = rankingFilterOptions();
    reload();
  }

  void reload() {
    final selectedFormat = format == 'All' ? null : format;
    final selectedEvent = event == 'All' ? null : event;
    final selectedSeason = season == 'All' ? null : season;
    rows = entity == 'Players'
        ? ranking(
            metric,
            format: selectedFormat,
            event: selectedEvent,
            season: selectedSeason,
            dateRange: dateRange,
            minimum: min,
            offset: offset,
          )
        : teamRanking(
            metric,
            format: selectedFormat,
            event: selectedEvent,
            season: selectedSeason,
            dateRange: dateRange,
            minimum: min,
            offset: offset,
          );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('PerformanceIQ rankings')),
    body: FutureBuilder<RankingFilterOptions>(
      future: filters,
      builder: (context, filterSnapshot) {
        if (filterSnapshot.hasError) {
          return Center(
            child: TextButton.icon(
              onPressed: () => setState(() => filters = rankingFilterOptions()),
              icon: const Icon(Icons.refresh),
              label: const Text('Could not load ranking filters • Retry'),
            ),
          );
        }
        if (!filterSnapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final options = filterSnapshot.data!;
        final selectedMetrics = entity == 'Players' ? metrics : teamMetrics;
        final start = dateRange?.start;
        final end = dateRange?.end;
        final dateLabel = dateRange == null
            ? 'Date range: all time'
            : 'Date range: ${_isoDate(start!)} – ${_isoDate(end!)}';

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Cricsheet statistics • unofficial • filters apply to every ranking.',
            ),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'Players', label: Text('Players')),
                ButtonSegment(value: 'Teams', label: Text('Teams')),
              ],
              selected: {entity},
              onSelectionChanged: (selection) => setState(() {
                entity = selection.first;
                metric = entity == 'Players' ? 'runs' : 'win_rate';
                offset = 0;
                reload();
              }),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey('$entity:$metric'),
              initialValue: metric,
              decoration: const InputDecoration(labelText: 'Rank by'),
              items: [
                for (final entry in selectedMetrics.entries)
                  DropdownMenuItem(value: entry.key, child: Text(entry.value)),
              ],
              onChanged: (value) => setState(() {
                if (value == null) return;
                metric = value;
                offset = 0;
                reload();
              }),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _filterDropdown('Format', format, ['All', ...options.formats], (
                  value,
                ) {
                  setState(() {
                    format = value;
                    offset = 0;
                    reload();
                  });
                }),
                _filterDropdown('Season', season, ['All', ...options.seasons], (
                  value,
                ) {
                  setState(() {
                    season = value;
                    offset = 0;
                    reload();
                  });
                }),
                _filterDropdown(
                  'Tournament',
                  event,
                  ['All', ...options.events],
                  (value) {
                    setState(() {
                      event = value;
                      offset = 0;
                      reload();
                    });
                  },
                ),
                DropdownButton<int>(
                  value: min,
                  hint: const Text('Minimum sample'),
                  items: [
                    for (final count in [1, 5, 10, 20, 50])
                      DropdownMenuItem(
                        value: count,
                        child: Text('$count+ matches'),
                      ),
                  ],
                  onChanged: (value) => setState(() {
                    if (value == null) return;
                    min = value;
                    offset = 0;
                    reload();
                  }),
                ),
                OutlinedButton.icon(
                  onPressed: _chooseDateRange,
                  icon: const Icon(Icons.date_range),
                  label: Text(dateLabel),
                ),
                if (dateRange != null)
                  IconButton(
                    tooltip: 'Clear date range',
                    onPressed: () => setState(() {
                      dateRange = null;
                      offset = 0;
                      reload();
                    }),
                    icon: const Icon(Icons.close),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              entity == 'Players' && ['strike_rate', 'average'].contains(metric)
                  ? 'Rate and average rankings require at least 30 balls faced.'
                  : entity == 'Players' && metric == 'economy'
                  ? 'Economy rankings require at least 30 legal balls bowled.'
                  : 'Minimum sample: $min ${entity == 'Teams' ? 'decisive ' : ''}matches. Ties are ordered by name.',
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 12),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: rows,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return TextButton.icon(
                    onPressed: () => setState(reload),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Ranking data unavailable • Retry'),
                  );
                }
                if (!snapshot.hasData) return const LinearProgressIndicator();
                final list = snapshot.data!;
                return Column(
                  children: [
                    if (list.isEmpty)
                      const Text('No qualifying records for these filters.'),
                    if (offset == 0 && list.length >= 3)
                      _podium(list.take(3).toList()),
                    for (final entry
                        in (offset == 0 && list.length >= 3
                                ? list.skip(3)
                                : list)
                            .indexed)
                      _rankingRow(
                        entry.$2,
                        offset + entry.$1 + (offset == 0 ? 4 : 1),
                      ),
                    Wrap(
                      children: [
                        if (offset > 0)
                          TextButton(
                            onPressed: () => setState(() {
                              offset -= 25;
                              reload();
                            }),
                            child: const Text('Previous'),
                          ),
                        if (list.length == 25)
                          TextButton(
                            onPressed: () => setState(() {
                              offset += 25;
                              reload();
                            }),
                            child: const Text('Next'),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ],
        );
      },
    ),
  );

  Widget _filterDropdown(
    String label,
    String value,
    List<String> values,
    ValueChanged<String> onChanged,
  ) => DropdownButton<String>(
    value: values.contains(value) ? value : 'All',
    hint: Text(label),
    items: [
      for (final option in values)
        DropdownMenuItem(
          value: option,
          child: Text(option == 'All' ? '$label: All' : option),
        ),
    ],
    onChanged: (next) {
      if (next != null) onChanged(next);
    },
  );

  Widget _podium(List<Map<String, dynamic>> top) => Card(
    color: AppColors.card,
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          for (final entry in top.indexed)
            Expanded(
              child: Column(
                children: [
                  Text(
                    '#${entry.$1 + 1}',
                    style: const TextStyle(
                      color: AppColors.lime,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    entity == 'Players'
                        ? entry.$2['name'].toString()
                        : entry.$2['team'].toString(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _value(entry.$2[metric]),
                    style: const TextStyle(
                      color: AppColors.cyan,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${entry.$2['matches']} matches',
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
  );

  Widget _rankingRow(Map<String, dynamic> row, int rank) {
    final player = entity == 'Players'
        ? widget.players
              .where((item) => item.playerId == row['player_id'])
              .firstOrNull
        : null;
    final name = entity == 'Players'
        ? row['name'].toString()
        : row['team'].toString();
    return Card(
      color: rank <= 3 ? AppColors.card : null,
      child: ListTile(
        leading: player != null
            ? PlayerAvatar(player)
            : CircleAvatar(
                child: Text(
                  name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                ),
              ),
        title: Text(
          '#$rank  $name',
          style: rank <= 3 ? const TextStyle(color: AppColors.lime) : null,
        ),
        subtitle: Text(
          entity == 'Players'
              ? '${row['matches']} matches'
              : '${row['matches']} decisive matches',
          style: const TextStyle(color: AppColors.muted),
        ),
        trailing: Text(
          _value(row[metric]),
          style: const TextStyle(color: AppColors.cyan),
        ),
        onTap: player == null ? null : () => widget.open(player),
      ),
    );
  }

  String _value(dynamic value) {
    if (value is! num) return '—';
    if (metric == 'strike_rate' || metric == 'win_rate') {
      return '${value.toStringAsFixed(2)}%';
    }
    const decimalMetrics = {'average', 'economy', 'consistency', 'recent'};
    return value.toStringAsFixed(decimalMetrics.contains(metric) ? 2 : 0);
  }

  Future<void> _chooseDateRange() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1990),
      lastDate: DateTime.now(),
      initialDateRange: dateRange,
    );
    if (range != null && mounted) {
      setState(() {
        dateRange = range;
        offset = 0;
        reload();
      });
    }
  }
}

String report(Map data) {
  final info = data['info'] ?? {};
  final out = StringBuffer(
    'Cricsheet • local statistical report\n${DateTime.now().toUtc()}\n',
  );
  out.writeln(
    [
      info['event']?['name'],
      info['venue'],
      (info['dates'] as List?)?.firstOrNull,
      info['teams']?.join(' vs '),
    ].whereType<String>().join(' • '),
  );
  out.writeln(
    'Result: ${info["outcome"]?["winner"] ?? info["outcome"]?["result"] ?? "unavailable"}',
  );
  for (final inn in data['innings'] ?? []) {
    final bat = <String, int>{}, bowl = <String, int>{};
    final faced = <String, int>{},
        conceded = <String, int>{},
        legal = <String, int>{};
    int total = 0, best = -1, overNo = 0;
    int wickets = 0, boundaries = 0;
    final phases = [0, 0, 0];
    for (final over in inn['overs'] ?? []) {
      int score = 0;
      for (final b in over['deliveries'] ?? []) {
        final runs = b['runs'];
        if (runs == null) continue;
        score += runs['total'] as int;
        bat.update(
          b['batter'],
          (v) => v + runs['batter'] as int,
          ifAbsent: () => runs['batter'],
        );
        final extras = b['extras'] as Map? ?? const {};
        if (!extras.containsKey('wides')) {
          faced.update(b['batter'], (v) => v + 1, ifAbsent: () => 1);
        }
        if (runs['batter'] == 4 || runs['batter'] == 6) boundaries++;
        final bowler = b['bowler'] as String;
        conceded.update(
          bowler,
          (v) => v + (runs['total'] as int),
          ifAbsent: () => runs['total'] as int,
        );
        if (!extras.containsKey('wides') && !extras.containsKey('noballs')) {
          legal.update(bowler, (v) => v + 1, ifAbsent: () => 1);
        }
        for (final w in b['wickets'] ?? []) {
          if (![
            'retired hurt',
            'absent hurt',
            'retired not out',
          ].contains(w['kind'])) {
            wickets++;
          }
          if ([
            'bowled',
            'lbw',
            'caught',
            'caught and bowled',
            'stumped',
            'hit wicket',
          ].contains(w['kind'])) {
            bowl.update(b['bowler'], (v) => v + 1, ifAbsent: () => 1);
          }
        }
      }
      final n = over['over'] as int;
      total += score;
      phases[n < 6
              ? 0
              : n < 15
              ? 1
              : 2] +=
          score;
      if (score > best) {
        best = score;
        overNo = n + 1;
      }
    }
    if (best < 0) continue;
    out.writeln(
      '\n${inn["team"]} • $total runs / $wickets wickets • $boundaries boundaries\nMost productive over: $overNo ($best runs)',
    );
    if (info['match_type'] == 'T20') {
      out.writeln('Overs 1–6 / 7–15 / 16+: ${phases.join(" / ")} runs');
    }
    for (final group in [bat, bowl]) {
      if (group.isNotEmpty) {
        final top = group.entries.reduce((a, b) => a.value >= b.value ? a : b);
        out.writeln(
          group == bat
              ? '${top.key} • ${top.value} runs from ${faced[top.key] ?? 0} balls • strike rate ${faced[top.key] == 0 ? "n/a" : (100 * top.value / faced[top.key]!).toStringAsFixed(1)}'
              : '${top.key} • ${top.value} wickets • ${legal[top.key] == null || legal[top.key] == 0 ? "economy n/a" : "economy ${(6 * (conceded[top.key] ?? 0) / legal[top.key]!).toStringAsFixed(2)}"}',
        );
      }
    }
  }
  return out.toString();
}

Future<void> showReport(
  BuildContext context,
  String content, {
  String? key,
}) async {
  final owner = account;
  String? aiSummary;
  var aiLoading = false;
  final title = TextEditingController(
    text: key ?? 'Analysis ${DateTime.now().millisecondsSinceEpoch}',
  );
  await showDialog<void>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, refresh) => AlertDialog(
        title: TextField(
          controller: title,
          decoration: const InputDecoration(labelText: 'Report title'),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (aiSummary != null) ...[
                const Text('AI summary'),
                Text(aiSummary!),
                const Divider(),
              ],
              SelectableText(content),
            ],
          ),
        ),
        actions: [
          if (owner.id != null && const bool.fromEnvironment('AI_ENABLED'))
            TextButton(
              onPressed: aiLoading
                  ? null
                  : () async {
                      refresh(() => aiLoading = true);
                      try {
                        final result = await db!.functions.invoke(
                          'analyst',
                          body: {'report': content},
                        );
                        if (result.data['answer'] is! String) {
                          throw StateError('No summary');
                        }
                        refresh(
                          () => aiSummary = result.data['answer'] as String,
                        );
                      } catch (_) {
                        if (c.mounted) {
                          ScaffoldMessenger.of(c).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'AI report summary is unavailable.',
                              ),
                            ),
                          );
                        }
                      } finally {
                        if (c.mounted) refresh(() => aiLoading = false);
                      }
                    },
              child: Text(aiLoading ? 'Summarizing…' : 'AI summary'),
            ),
          TextButton(
            onPressed: () => Clipboard.setData(ClipboardData(text: content)),
            child: const Text('Copy'),
          ),
          for (final method in ['Share', 'PDF'])
            TextButton(
              onPressed: () async {
                try {
                  await const MethodChannel(
                    'iq/reports',
                  ).invokeMethod(method, content);
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Sharing requires Android. You can copy this report.',
                        ),
                      ),
                    );
                  }
                }
              },
              child: Text(method),
            ),
          for (final a in [if (key != null) 'Delete', 'Save'])
            TextButton(
              onPressed: () async {
                if (title.text.trim().isEmpty || owner != account) return;
                if (a == 'Delete') {
                  final ok = await showDialog<bool>(
                    context: c,
                    builder: (dialog) => AlertDialog(
                      title: const Text('Delete saved report?'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialog, false),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(dialog, true),
                          child: const Text('Delete report'),
                        ),
                      ],
                    ),
                  );
                  if (ok != true || owner != account) return;
                }
                try {
                  final saved = await owner.saveReport(
                    oldTitle: key,
                    title: title.text.trim(),
                    content: content,
                    delete: a == 'Delete',
                  );
                  if (!saved) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'That title is already used. Choose a unique title.',
                          ),
                        ),
                      );
                    }
                    return;
                  }
                  if (c.mounted) Navigator.pop(c);
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Could not save report.')),
                    );
                  }
                }
              },
              child: Text(a),
            ),
        ],
      ),
    ),
  );
}

List<Widget> savedReports(BuildContext context) => [
  StatefulBuilder(
    builder: (_, refresh) => Column(
      children: [
        for (final e in Map<String, dynamic>.from(
          account.data['reports'] ?? {},
        ).entries)
          ListTile(
            leading: const Icon(Icons.bookmark),
            title: Text(e.key),
            onTap: () async {
              await showReport(context, e.value, key: e.key);
              if (context.mounted) refresh(() {});
            },
          ),
      ],
    ),
  ),
];

class Analyst extends StatefulWidget {
  const Analyst({super.key});
  @override
  State<Analyst> createState() => _AnalystState();
}

class _AnalystState extends State<Analyst> {
  final input = TextEditingController();
  bool busy = false;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> ask(String question) async {
    if (busy || question.trim().isEmpty) return;
    final owner = account;
    input.clear();
    setState(() => busy = true);
    final metric = metrics.keys
        .where((k) => question.toLowerCase().contains(k.replaceAll('_', ' ')))
        .firstOrNull;
    var answer =
        'Local • Ask for the highest runs, wickets, strike rate or consistency, or lowest economy.';
    try {
      final team = await teamAnswer(question);
      final personal = team == null ? await playerAnswer(question) : null;
      if (team != null) {
        answer = team;
      } else if (personal != null) {
        answer = personal;
      } else if (metric != null) {
        final list = await ranking(metric);
        answer = list.isEmpty
            ? 'No qualifying data.'
            : 'Local • Cricsheet • ${metrics[metric]} • all formats\n${list.take(5).map((r) => "${r['name']} — ${(r[metric] as num).toStringAsFixed(2)} (${r['matches']} matches)").join("\n")}';
        if (list.isNotEmpty &&
            owner.id != null &&
            const bool.fromEnvironment('AI_ENABLED')) {
          try {
            final res = await db!.functions.invoke(
              'analyst',
              body: {'metric': metric},
            );
            if (res.data['answer'] is String) {
              answer = 'AI summary • ${res.data["answer"]}\n$answer';
            }
          } catch (_) {
            /* Keep deterministic evidence. */
          }
        }
      }
    } catch (_) {
      answer =
          'Archive unavailable. Configure Supabase and load the ranking tables.';
    }
    if (owner != account || !mounted) return;
    setState(() {
      busy = false;
      owner.data['chat'] = [
        {'q': question, 'a': answer},
        ...?owner.data['chat'],
      ].take(30).toList();
    });
    try {
      await owner.save();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Chat not synced.')));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('AI Analyst', style: Theme.of(context).textTheme.headlineMedium),
      const Text('Archive rankings • local queries available without AI'),
      TextField(
        controller: input,
        onSubmitted: ask,
        decoration: InputDecoration(
          hintText: 'Ask about rankings',
          suffixIcon: IconButton(
            onPressed: () => ask(input.text),
            icon: const Icon(Icons.send),
          ),
        ),
      ),
      Wrap(
        spacing: 6,
        children: [
          for (final q in [
            'Babar Azam form',
            'Most runs',
            'Highest strike rate',
            'Most wickets',
            'Best economy',
          ])
            ActionChip(label: Text(q), onPressed: () => ask(q)),
        ],
      ),
      if (busy) const LinearProgressIndicator(),
      TextButton(
        onPressed: () async {
          setState(() => account.data.remove('chat'));
          try {
            await account.save();
          } catch (_) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Clear failed to sync.')),
              );
            }
          }
        },
        child: const Text('Clear conversation'),
      ),
      for (final m in account.data['chat'] ?? [])
        Card(
          child: ListTile(
            title: Text(m['q']),
            subtitle: SelectableText(m['a']),
            trailing: IconButton(
              icon: const Icon(Icons.bookmark_add),
              onPressed: () => showReport(context, m['a']),
            ),
          ),
        ),
    ],
  );
}
