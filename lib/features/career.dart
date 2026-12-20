import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/local.dart';
import '../models/player_record.dart';
import '../models/match_record.dart';
import '../match_detail_screen.dart';
import '../pressure_performance_screen.dart';
import 'charts.dart';
import 'forecast.dart';
import 'lab.dart' show showReport;
import 'showcase.dart';

typedef Game = Map<String, dynamic>;
Map<int, Game>? _index;

// Only map unambiguous international host cities. Unknown venues stay separate.
final hosts = <String, String>{
  for (final e in const {
    'India':
        'Mumbai|Bengaluru|Bangalore|Kolkata|Delhi|New Delhi|Nagpur|Ahmedabad|Chennai|Dharamsala|Pune|Kanpur|Mohali|Rajkot|Indore|Lucknow|Guwahati|Cuttack|Ranchi|Visakhapatnam',
    'Pakistan': 'Lahore|Karachi|Rawalpindi|Multan|Faisalabad|Peshawar',
    'Sri Lanka': 'Colombo|Kandy|Galle|Dambulla|Hambantota|Pallekele',
    'England':
        'London|Manchester|Birmingham|Southampton|Nottingham|Leeds|Bristol|Cardiff|Chester-le-Street',
    'South Africa':
        'Johannesburg|Cape Town|Durban|Centurion|Gqeberha|Port Elizabeth|Bloemfontein|Paarl',
    'New Zealand':
        'Auckland|Wellington|Christchurch|Dunedin|Napier|Mount Maunganui',
    'Australia': 'Sydney|Melbourne|Hobart|Perth|Adelaide|Brisbane|Canberra',
    'United Arab Emirates': 'Dubai|Abu Dhabi|Sharjah',
    'Bangladesh': 'Dhaka|Chattogram|Chittagong|Sylhet|Khulna',
    'Zimbabwe': 'Harare|Bulawayo',
    'Ireland': 'Dublin|Belfast',
    'Namibia': 'Windhoek',
    'Nepal': 'Kirtipur',
    'Oman': 'Al Amarat',
    'Kenya': 'Nairobi',
    'Rwanda': 'Kigali City',
    'Malaysia': 'Kuala Lumpur|Bangi',
    'Thailand': 'Bangkok',
    'Botswana': 'Gaborone',
  }.entries)
    for (final city in e.value.split('|')) city: e.key,
};

class Appearance {
  Appearance(this.g, this.line);
  final Game g;
  final List line;
  int operator [](int i) => line[i] as int;
  String get date => g['match_date'];
  String get format => g['match_type'];
  String get team => line[1];
  String get location {
    if (g['international'] != true) return 'Domestic';
    final host = hosts[g['city']];
    if (host == null) return 'Unknown';
    return host == team
        ? 'Home'
        : host == opponent
        ? 'Away'
        : 'Neutral';
  }

  String get opponent =>
      (g['teams'] as List).firstWhere((t) => t != team, orElse: () => '—');
  String get event => g['event_name'] ?? 'Unspecified';
}

Future<List<Appearance>> historyFor(PlayerRecord p) async {
  final store = await league();
  _index ??= {for (final g in store['matches']) g['match_id']: g};
  final id = p.playerId!;
  final bytes = await rootBundle.load('assets/cards/${id.substring(0, 2)}.gz');
  final entries = decodeIndex(Uint8List.sublistView(bytes))[id] as List;
  return [for (final line in entries) Appearance(_index![line[0]]!, line)];
}

class Totals {
  Totals(this.rows);
  final List<Appearance> rows;
  int sum(int i) => rows.fold(0, (s, r) => s + r[i]);
  String ratio(int n, int d) => d == 0 ? '—' : (n / d).toStringAsFixed(2);
  String get best {
    final sorted = rows.where((r) => r[11] > 0).toList()
      ..sort(
        (a, b) =>
            b[15] != a[15] ? b[15].compareTo(a[15]) : a[16].compareTo(b[16]),
      );
    return sorted.isEmpty ? '—' : '${sorted.first[15]}/${sorted.first[16]}';
  }

  List<Object> get batting => [
    rows.length,
    sum(2),
    sum(2) - sum(5),
    sum(3),
    sum(2) == 0 ? '—' : rows.map((r) => r[8]).reduce(max),
    ratio(sum(3), sum(5)),
    sum(4),
    ratio(100 * sum(3), sum(4)),
    sum(9),
    sum(10),
    sum(6),
    sum(7),
  ];
  List<Object> get bowling => [
    rows.length,
    sum(11),
    '${sum(12) ~/ 6}.${sum(12) % 6}',
    sum(13),
    sum(14),
    best,
    ratio(sum(13), sum(14)),
    ratio(6 * sum(13), sum(12)),
    ratio(sum(12), sum(14)),
    sum(17),
    sum(18),
  ];
  String consistency(int i) {
    final xs = rows
        .where((r) => r[i == 3 ? 2 : 11] > 0)
        .map((r) => r[i])
        .toList();
    if (xs.length < 2) return '—';
    final avg = xs.reduce((a, b) => a + b) / xs.length;
    return sqrt(
      xs.fold<double>(0, (n, x) => n + pow(x - avg, 2)) / xs.length,
    ).toStringAsFixed(2);
  }
}

Map<String, List<Appearance>> group(
  List<Appearance> rows,
  String Function(Appearance) key,
) {
  final out = <String, List<Appearance>>{};
  for (final r in rows) {
    (out[key(r)] ??= []).add(r);
  }
  return out;
}

Widget grid(List<String> labels, Map<String, List<Object>> values) =>
    SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowColor: const WidgetStatePropertyAll(Color(0x15008980)),
        columnSpacing: 18,
        horizontalMargin: 12,
        headingRowHeight: 40,
        dataRowMinHeight: 42,
        dataRowMaxHeight: 46,
        columns: [
          for (final label in labels)
            DataColumn(
              label: Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
        ],
        rows: [
          for (final e in values.entries)
            DataRow(
              cells: [
                DataCell(
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 180),
                    child: Text(
                      e.key,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                for (final v in e.value) DataCell(Text('$v')),
              ],
            ),
        ],
      ),
    );

class Career extends StatefulWidget {
  const Career(this.player, {super.key, this.compare});
  final PlayerRecord player;
  final VoidCallback? compare;
  @override
  State<Career> createState() => _CareerState();
}

class _CareerState extends State<Career> {
  late final future = historyFor(widget.player);
  String tab = 'Overview', split = 'Year', format = 'All';
  int window = 5, limit = 20, eventLimit = 10;
  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: future,
    builder: (context, s) {
      if (s.hasError) {
        return const Center(child: Text('Player records unavailable.'));
      }
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      final all = s.data!, p = widget.player;
      if (all.isEmpty) {
        return const Center(child: Text('No recorded appearances.'));
      }
      final rows = all
          .where((r) => format == 'All' || r.format == format)
          .toList();
      final formats = group(rows, (r) => r.format);
      final events = group(
        rows.where((r) => r.g['event_name'] != null).toList(),
        (r) => r.event,
      );
      final t = Totals(rows);
      final recent = rows.take(window).toList();
      final splits = group(
        rows,
        (r) => switch (split) {
          'Year' => r.date.substring(0, 4),
          'Opponent' => r.opponent,
          'Home / away' => r.location,
          'Venue' => r.g['venue'] ?? '—',
          _ => r.event,
        },
      );
      Widget title(String text) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Text(
          text,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
      );
      Widget table(Map<String, List<Appearance>> source, String dimension) =>
          grid(
            [
              dimension,
              ...switch (tab) {
                'Batting' => [
                  'M',
                  'Inn',
                  'NO',
                  'Runs',
                  'HS',
                  'Avg',
                  'BF',
                  'SR',
                  '100',
                  '50',
                  '4s',
                  '6s',
                ],
                'Bowling' => [
                  'M',
                  'Inn',
                  'Overs¹',
                  'Runs',
                  'W',
                  'Best',
                  'Avg',
                  'Econ',
                  'SR',
                  '4W',
                  '5W+',
                ],
                'Fielding' => ['M', 'Catches', 'Stumpings', 'Run-outs'],
                _ => ['M', 'Runs', 'Avg', 'SR', 'W'],
              },
            ],
            {for (final e in source.entries) e.key: result(Totals(e.value))},
          );
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              PlayerAvatar(p, radius: 32),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.name,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      [
                        if (p.country != null)
                          '${flag(p.country!)} ${p.country}',
                        if (p.role != null) p.role!,
                        p.period,
                      ].join(' · '),
                    ),
                    if (p.aliases.isNotEmpty && p.aliases.first != p.name)
                      Text('Also listed as ${p.aliases.first}'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Available matches · ${all.length} · ${all.last.date} – ${all.first.date}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const Text('Cricsheet · partial historical coverage'),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final v in [
                  'Overview',
                  'Batting',
                  'Bowling',
                  'Fielding',
                  'Matches',
                  'Analysis',
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 5),
                    child: ChoiceChip(
                      showCheckmark: false,
                      label: Text(v),
                      selected: tab == v,
                      onSelected: (_) => setState(() => tab = v),
                    ),
                  ),
              ],
            ),
          ),
          if (tab == 'Overview') ...[
            title('Teams & leagues'),
            Text(p.teams.join(' · ')),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Seasons & player details'),
              children: [
                Text(
                  rows
                      .map((r) => r.g['season'])
                      .whereType<String>()
                      .toSet()
                      .join(', '),
                ),
                Text(
                  'Role · ${p.role ?? "—"}\nBatting · ${p.battingStyle ?? "—"}\nBowling · ${p.bowlingStyle ?? "—"}\nBorn · ${p.birthDate ?? "—"}',
                ),
              ],
            ),
          ],
          if (tab == 'Matches' || tab == 'Analysis')
            Wrap(
              spacing: 6,
              children: [
                for (final f in ['All', ...p.formats])
                  ChoiceChip(
                    label: Text(f),
                    selected: format == f,
                    onSelected: (_) => setState(() => format = f),
                  ),
              ],
            )
          else ...[
            if (format != 'All')
              ActionChip(
                label: Text('$format ×'),
                onPressed: () => setState(() => format = 'All'),
              ),
            title('$tab by format'),
            table({...formats, 'Overall': rows}, 'Format'),
            if (tab == 'Bowling')
              const Text('¹ Six-ball equivalents. Economy per six balls.'),
            if (tab == 'Overview')
              SeriesBars(
                'Recent match runs · oldest first',
                recent.reversed
                    .where((r) => r[2] > 0)
                    .map((r) => r[3])
                    .toList(),
              ),
            if (events.isNotEmpty) ...[
              title('Competitions'),
              const Text('Subsets of the format totals'),
              table(
                Map.fromEntries(
                  (events.entries.toList()..sort(
                        (a, b) => b.value.length.compareTo(a.value.length),
                      ))
                      .take(eventLimit),
                ),
                'Event',
              ),
              if (events.length > eventLimit)
                TextButton(
                  onPressed: () => setState(() => eventLimit += 25),
                  child: Text(
                    'More events · ${events.length - eventLimit} left',
                  ),
                ),
            ],
            if (widget.compare != null)
              FilledButton(
                onPressed: widget.compare,
                child: const Text('Compare player'),
              ),
          ],
          if (tab == 'Analysis') ...[
            OutlinedButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PressurePerformanceScreen(player: p),
                ),
              ),
              child: const Text('Pressure performance'),
            ),
            OutlinedButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => Forecast(p)),
              ),
              child: const Text('Predictions'),
            ),

            Wrap(
              spacing: 6,
              children: [
                for (final n in [5, 10])
                  ChoiceChip(
                    label: Text('Last $n'),
                    selected: window == n,
                    onSelected: (_) => setState(() => window = n),
                  ),
              ],
            ),
            for (final i in [3, 14])
              SeriesBars(
                i == 3 ? 'Runs · oldest first' : 'Wickets · oldest first',
                recent.reversed
                    .where((r) => r[i == 3 ? 2 : 11] > 0)
                    .map((r) => r[i])
                    .toList(),
              ),
            title('Consistency · standard deviation'),
            Text(
              'Match runs ${t.consistency(3)} · wickets ${t.consistency(14)}',
            ),
            if (rows.any((r) => ['T20', 'T20I'].contains(r.format))) ...[
              title('T20 batting · fixed over bands'),
              grid(
                ['Overs', 'Runs', 'Balls', 'SR'],
                {
                  for (final (j, label) in [
                    '1–6 · Powerplay',
                    '7–15 · Middle',
                    '16–20 · Death',
                  ].indexed)
                    label: [
                      t.sum(22 + j * 2),
                      t.sum(23 + j * 2),
                      t.ratio(t.sum(22 + j * 2) * 100, t.sum(23 + j * 2)),
                    ],
                },
              ),
            ],
            Wrap(
              spacing: 5,
              children: [
                for (final v in [
                  'Year',
                  'Opponent',
                  'Venue',
                  'Competition',
                  'Home / away',
                ])
                  ChoiceChip(
                    label: Text(v),
                    selected: split == v,
                    onSelected: (_) => setState(() => split = v),
                  ),
              ],
            ),
            if (split == 'Home / away')
              const Text(
                'International host city relative to the two teams. Unmapped venues are unknown.',
              ),
            table(splits, split),
          ],
          if (tab == 'Matches') ...[
            for (final r in rows.take(limit))
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('vs ${r.opponent} · ${r.format}'),
                subtitle: Text('${r.date} · ${r.team}'),
                trailing: Text('${r[2] > 0 ? r[3] : "—"} runs · ${r[14]} W'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        MatchDetailScreen(match: MatchRecord.fromSupabase(r.g)),
                  ),
                ),
              ),
            if (rows.length > limit)
              TextButton(
                onPressed: () => setState(() => limit += 20),
                child: const Text('More matches'),
              ),
          ],
        ],
      );
    },
  );
  List<Object> result(Totals t) => switch (tab) {
    'Batting' => t.batting,
    'Bowling' => t.bowling,
    'Fielding' => [t.rows.length, t.sum(19), t.sum(20), t.sum(21)],
    _ => [t.rows.length, t.sum(3), t.batting[5], t.batting[7], t.sum(14)],
  };
}

class PairView extends StatefulWidget {
  const PairView(
    this.a,
    this.b,
    this.pickA,
    this.pickB,
    this.duel, {
    super.key,
  });
  final PlayerRecord a, b;
  final VoidCallback pickA, pickB, duel;
  @override
  State<PairView> createState() => _PairViewState();
}

class _PairViewState extends State<PairView> {
  late final future = Future.wait([historyFor(widget.a), historyFor(widget.b)]);
  String format = 'All formats', event = 'All events';
  DateTimeRange? dates;
  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: future,
    builder: (context, s) {
      if (s.hasError) {
        return const Center(child: Text('Comparison unavailable'));
      }
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      final rows = s.data!;
      final all = rows.expand((r) => r);
      Totals filter(List<Appearance> list) => Totals(
        list.where((r) {
          final date = DateTime.parse(r.date);
          return (format == 'All formats' || r.format == format) &&
              (event == 'All events' || r.event == event) &&
              (dates == null ||
                  (!date.isBefore(dates!.start) && !date.isAfter(dates!.end)));
        }).toList(),
      );
      final a = filter(rows.first), b = filter(rows.last);
      final ids = {for (final r in a.rows) r.g['match_id']: r.team};
      final direct = b.rows
          .where(
            (r) =>
                ids.containsKey(r.g['match_id']) &&
                ids[r.g['match_id']] != r.team,
          )
          .toList();
      Widget pick(PlayerRecord p, VoidCallback tap) => Expanded(
        child: InkWell(
          onTap: tap,
          child: Column(
            children: [
              PlayerAvatar(p, radius: 28),
              Text(
                p.name,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const Text('Change ▾'),
            ],
          ),
        ),
      );
      Widget bar(String label, num x, num y) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            Row(
              children: [
                Text('$x'),
                Expanded(child: Text(label, textAlign: TextAlign.center)),
                Text('$y'),
              ],
            ),
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: x + y == 0 ? 0 : x / (x + y),
              backgroundColor: x + y == 0
                  ? Colors.grey.shade200
                  : const Color(0xff24456a),
            ),
          ],
        ),
      );
      Widget drop(
        String current,
        Iterable<String> choices,
        ValueChanged<String> change,
      ) => DropdownButton<String>(
        isExpanded: true,
        value: current,
        items: [
          for (final v in choices)
            DropdownMenuItem(
              value: v,
              child: Text(v, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) => setState(() => change(v!)),
      );
      return ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Row(
            children: [
              pick(widget.a, widget.pickA),
              const Text('vs'),
              pick(widget.b, widget.pickB),
            ],
          ),
          drop(format, {
            'All formats',
            ...all.map((r) => r.format),
          }, (v) => format = v),
          drop(event, {
            'All events',
            ...all.map((r) => r.event),
          }, (v) => event = v),
          TextButton(
            onPressed: () async {
              final v = await showDateRangePicker(
                context: context,
                firstDate: DateTime(1877),
                lastDate: DateTime.now(),
              );
              if (mounted && v != null) setState(() => dates = v);
            },
            child: Text(
              dates == null
                  ? 'Filter dates'
                  : '${dates!.start.toString().split(" ").first} – ${dates!.end.toString().split(" ").first}',
            ),
          ),
          if (dates != null)
            TextButton(
              onPressed: () => setState(() => dates = null),
              child: const Text('Clear dates'),
            ),
          if (a.rows.isEmpty || b.rows.isEmpty)
            const Text('No shared coverage for this selection.')
          else ...[
            bar('Available matches', a.rows.length, b.rows.length),
            for (final (i, label) in [
              (3, 'Runs'),
              (14, 'Wickets'),
              (19, 'Catches'),
            ])
              bar(label, a.sum(i), b.sum(i)),
            grid(
              ['Metric', 'Left', 'Right'],
              {
                'Batting avg': [a.batting[5], b.batting[5]],
                'Strike rate': [a.batting[7], b.batting[7]],
                'Bowling avg': [a.bowling[6], b.bowling[6]],
                'Economy': [a.bowling[7], b.bowling[7]],
              },
            ),
            for (final (p, t) in [(widget.a, a), (widget.b, b)])
              SeriesBars(
                '${p.name} · last five match runs',
                t.rows
                    .take(5)
                    .toList()
                    .reversed
                    .where((r) => r[2] > 0)
                    .map((r) => r[3])
                    .toList(),
              ),
            Text('Opposing appearances · ${direct.length}'),
            OutlinedButton(
              onPressed: () => showReport(
                context,
                'Cricsheet · $format · $event\n${widget.a.name} vs ${widget.b.name}\nRuns ${a.sum(3)} / ${b.sum(3)} · wickets ${a.sum(14)} / ${b.sum(14)}',
              ),
              child: const Text('Save comparison'),
            ),
          ],
          FilledButton(
            onPressed: widget.duel,
            child: const Text('Explore batter vs bowler matchup'),
          ),
        ],
      );
    },
  );
}
