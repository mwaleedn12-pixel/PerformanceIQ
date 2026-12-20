import '../core/supabase_config.dart';
import 'scouting.dart';
import '../core/local.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/account.dart';
import '../core/design.dart';
import '../models/player_record.dart';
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
Future<List<Map<String, dynamic>>> ranking(
  String metric, {
  String? format,
  int minimum = 1,
  int offset = 0,
}) async {
  if (!SupabaseConfig.remoteArchive) {
    return offlineRanks(metric, minimum, offset, format);
  }
  var q = db!
      .rpc('rankings', params: {'fmt': format})
      .gte('matches', minimum)
      .not(metric, 'is', null);
  if (metric == 'strike_rate' || metric == 'average') q = q.gte('balls', 30);
  if (metric == 'economy') q = q.gte('legal', 30);
  final rows = await q
      .order(metric, ascending: metric == 'economy')
      .order('player_id')
      .range(offset, offset + 24)
      .timeout(const Duration(seconds: 25));
  return List<Map<String, dynamic>>.from(rows);
}

class Rankings extends StatefulWidget {
  const Rankings(this.players, this.open, {super.key});
  final List<PlayerRecord> players;
  final ValueChanged<PlayerRecord> open;
  @override
  State<Rankings> createState() => _RankingsState();
}

class _RankingsState extends State<Rankings> {
  String metric = 'runs', format = 'All';
  int offset = 0, min = 1;
  late Future<List<Map<String, dynamic>>> rows;
  @override
  void initState() {
    super.initState();
    reload();
  }

  void reload() {
    rows = ranking(
      metric,
      format: format == 'All' ? null : format,
      minimum: min,
      offset: offset,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('PerformanceIQ rankings')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Cricsheet archive • unofficial • minimum 30 balls for rate and average tables',
        ),
        DropdownButton<String>(
          value: metric,
          isExpanded: true,
          items: [
            for (final e in metrics.entries)
              DropdownMenuItem(value: e.key, child: Text(e.value)),
          ],
          onChanged: (s) => setState(() {
            metric = s!;
            offset = 0;
            reload();
          }),
        ),
        Wrap(
          spacing: 18,
          children: [
            DropdownButton<String>(
              value: format,
              items: [
                for (final f in {
                  'All',
                  ...widget.players.expand((p) => p.formats),
                })
                  DropdownMenuItem(value: f, child: Text(f)),
              ],
              onChanged: (v) => setState(() {
                format = v!;
                offset = 0;
                reload();
              }),
            ),
            DropdownButton<int>(
              value: min,
              items: [
                for (final n in [1, 5, 10, 20])
                  DropdownMenuItem(value: n, child: Text('$n+ matches')),
              ],
              onChanged: (v) => setState(() {
                min = v!;
                offset = 0;
                reload();
              }),
            ),
          ],
        ),
        FutureBuilder(
          future: rows,
          builder: (_, snapshot) {
            if (snapshot.hasError) {
              return TextButton(
                onPressed: () => setState(reload),
                child: const Text(
                  'Check Supabase and ranking migration • Retry',
                ),
              );
            }
            if (snapshot.connectionState != ConnectionState.done) {
              return const LinearProgressIndicator();
            }
            final list = snapshot.data!;
            return Column(
              children: [
                if (list.isEmpty) const Text('No qualifying records.'),
                for (final e in list.indexed)
                  Builder(
                    builder: (_) {
                      final (i, r) = e;
                      final p = widget.players
                          .where((p) => p.playerId == r['player_id'])
                          .firstOrNull;
                      return Card(
                        color: i + offset < 3 ? AppColors.card : null,
                        child: ListTile(
                          leading: p == null ? null : PlayerAvatar(p),
                          title: Text(
                            '#${offset + i + 1}  ${r["name"]}',
                            style: i + offset < 3
                                ? const TextStyle(color: AppColors.lime)
                                : null,
                          ),
                          subtitle: Text(
                            '${r["matches"]} matches',
                            style: const TextStyle(color: AppColors.muted),
                          ),
                          trailing: Text(
                            (r[metric] as num).toStringAsFixed(2),
                            style: const TextStyle(color: AppColors.cyan),
                          ),
                          onTap: p == null ? null : () => widget.open(p),
                        ),
                      );
                    },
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
    ),
  );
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
    int total = 0, best = -1, overNo = 0;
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
        for (final w in b['wickets'] ?? []) {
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
      '\n${inn["team"]} • $total delivery runs\nMost productive over: $overNo ($best runs)',
    );
    if (info['match_type'] == 'T20') {
      out.writeln('Overs 1–6 / 7–15 / 16+: ${phases.join(" / ")} runs');
    }
    for (final group in [bat, bowl]) {
      if (group.isNotEmpty) {
        final top = group.entries.reduce((a, b) => a.value >= b.value ? a : b);
        out.writeln(
          '${top.key} • ${top.value} ${group == bat ? "runs" : "wickets"}',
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
  final title = TextEditingController(
    text: key ?? 'Analysis ${DateTime.now().millisecondsSinceEpoch}',
  );
  await showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      title: TextField(
        controller: title,
        decoration: const InputDecoration(labelText: 'Report title'),
      ),
      content: SingleChildScrollView(child: SelectableText(content)),
      actions: [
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
              final reports = Map<String, dynamic>.from(
                owner.data['reports'] ?? {},
              );
              if (a == 'Save' &&
                  key != title.text.trim() &&
                  reports.containsKey(title.text.trim())) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Choose a unique title.')),
                );
                return;
              }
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
              reports.remove(key);
              if (a == 'Save') reports[title.text.trim()] = content;
              final old = owner.data['reports'];
              owner.data['reports'] = reports;
              try {
                await owner.save();
                if (c.mounted) Navigator.pop(c);
              } catch (_) {
                owner.data['reports'] = old;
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
      final personal = await playerAnswer(question);
      if (personal != null) {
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
