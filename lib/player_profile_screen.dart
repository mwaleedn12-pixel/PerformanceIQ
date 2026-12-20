import 'features/charts.dart';
import 'features/lab.dart';
import 'features/forecast.dart';
import 'features/showcase.dart';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'core/archive.dart' as http;

import 'core/supabase_config.dart';
import 'models/player_record.dart';
import 'pressure_performance_screen.dart';

const _lime = Color(0xFF00D4FF);
const _muted = Color(0xFF94A3B8);
const _line = Color(0xFF263956);

class PlayerProfileScreen extends StatefulWidget {
  const PlayerProfileScreen({
    super.key,
    required this.player,
    this.onCompare,
    this.onStar,
    this.favorite = false,
  });
  final VoidCallback? onCompare, onStar;
  final bool favorite;

  final PlayerRecord player;

  @override
  State<PlayerProfileScreen> createState() => _PlayerProfileScreenState();
}

class _PlayerProfileScreenState extends State<PlayerProfileScreen> {
  late Future<Map<String, PlayerFormatStats>> _statsFuture;
  String? _selectedFormat;
  int _formWindow = 5;
  String _formMetric = 'Runs';
  late bool starred = widget.favorite;
  String section = 'Overview';

  @override
  void initState() {
    super.initState();
    _statsFuture = _loadStats();
    _selectedFormat = widget.player.formats.isEmpty
        ? null
        : widget.player.formats.first;
  }

  Future<Map<String, PlayerFormatStats>> _loadStats() async {
    if (widget.player.team.isEmpty) {
      return const {};
    }

    final teams = widget.player.teams.isNotEmpty
        ? widget.player.teams
        : widget.player.team
              .split(', ')
              .where((team) => team.isNotEmpty)
              .toList();
    final teamFilter = 'ov.{${teams.map(_quoteArrayValue).join(',')}}';
    final allRows = <Map<String, dynamic>>[];
    var offset = 0;
    while (true) {
      final uri = Uri.parse('${SupabaseConfig.url}/rest/v1/cricket_matches')
          .replace(
            queryParameters: {
              'select':
                  'match_id,match_date,match_type,teams,full_data,imported_at',
              'teams': teamFilter,
              'order': 'match_date.desc,match_id.desc',
              if (!SupabaseConfig.isConfigured &&
                  [widget.player].every((p) => p.playerId != null))
                'iq_players': [widget.player].map((p) => p.playerId).join(','),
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
          'Player match request returned ${response.statusCode}.',
        );
      }
      final page = (jsonDecode(response.body) as List<dynamic>)
          .cast<Map<String, dynamic>>();
      allRows.addAll(page);
      if (page.length < 500) break;
      offset += 500;
    }

    final importDates = allRows
        .map((row) => DateTime.tryParse(row['imported_at']?.toString() ?? ''))
        .whereType<DateTime>()
        .toList();
    final latestImport = importDates.isEmpty
        ? null
        : importDates.reduce((a, b) => a.isAfter(b) ? a : b).toUtc();
    final byFormat = <String, PlayerFormatStats>{};
    for (final row in allRows) {
      final matchId = row['match_id']?.toString();
      final fullData = row['full_data'];
      if (matchId == null || fullData is! Map<String, dynamic>) continue;
      final info = fullData['info'];
      if (info is! Map<String, dynamic>) continue;
      final registry = info['registry']?['people'];
      final id = widget.player.playerId;
      final matchName = id != null && registry is Map
          ? registry.keys
                    .where((key) => registry[key] == id)
                    .firstOrNull
                    ?.toString() ??
                widget.player.name
          : widget.player.name;
      if (id != null &&
          registry is Map &&
          registry[matchName] != null &&
          registry[matchName] != id) {
        continue;
      }
      if (!_isInMatch(info, matchName)) continue;
      final format = (info['match_type'] ?? row['match_type'] ?? 'Unknown')
          .toString();
      final stats = byFormat.putIfAbsent(format, PlayerFormatStats.new);
      if (!stats.matchIds.add(matchId)) continue;
      final matchTeams = (info['teams'] as List<dynamic>? ?? const [])
          .map((team) => team.toString())
          .toList();
      final lineup = info['players'] is Map<String, dynamic>
          ? info['players'] as Map<String, dynamic>
          : const <String, dynamic>{};
      final playerTeams = lineup.entries
          .where(
            (entry) =>
                entry.value is List &&
                (entry.value as List).contains(matchName),
          )
          .map((entry) => entry.key)
          .toSet();
      stats.recentPerformances.add(
        stats.addMatch(
          fullData,
          matchName,
          matchDate: row['match_date']?.toString(),
          opposition: matchTeams
              .where((team) => !playerTeams.contains(team))
              .join(' · '),
        ),
      );
    }
    for (final stats in byFormat.values) {
      stats.latestImportedAt = latestImport;
    }
    return byFormat;
  }

  bool _isInMatch(Map<String, dynamic> info, String matchName) {
    final teams = info['players'];
    if (teams is! Map<String, dynamic>) return false;
    return teams.values.any(
      (names) => names is List && names.contains(matchName),
    );
  }

  String _quoteArrayValue(String value) =>
      '"${value.replaceAll(r'\', r'\\').replaceAll('"', r'\"')}"';

  void _openPressurePerformance() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PressurePerformanceScreen(player: widget.player),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      actions: [
        if (widget.onStar != null)
          IconButton(
            onPressed: () {
              widget.onStar!();
              setState(() => starred = !starred);
            },
            tooltip: 'Favorite',
            icon: Icon(starred ? Icons.star : Icons.star_border),
          ),
        if (widget.onCompare != null)
          IconButton(
            onPressed: widget.onCompare,
            tooltip: 'Compare',
            icon: const Icon(Icons.compare_arrows),
          ),
      ],
      title: const Text('Player profile', style: TextStyle(fontSize: 15)),
    ),
    body: SafeArea(
      child: FutureBuilder<Map<String, PlayerFormatStats>>(
        future: _statsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: _lime));
          }
          if (snapshot.hasError) {
            return _errorState(snapshot.error.toString());
          }
          final formats = snapshot.data ?? const <String, PlayerFormatStats>{};
          final availableFormats = formats.keys.toList()..sort();
          final selected =
              _selectedFormat != null && formats.containsKey(_selectedFormat)
              ? _selectedFormat!
              : (availableFormats.isNotEmpty ? availableFormats.first : null);
          final stats = selected == null ? null : formats[selected];
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Showcase(widget.player),
                FilledButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => Forecast(widget.player)),
                  ),
                  icon: const Icon(Icons.insights),
                  label: const Text('Predictions'),
                ),
                _identityCard(widget.player),
                if (stats?.latestImportedAt != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Cricsheet data imported ${stats!.latestImportedAt!.toIso8601String().replaceFirst('T', ' ').split('.').first} UTC',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: _openPressurePerformance,
                  icon: const Icon(Icons.bolt_rounded, size: 17),
                  label: const Text('Pressure performance'),
                ),
                const SizedBox(height: 15),
                Row(
                  children: [
                    const Expanded(child: _Eyebrow('CAREER OVERVIEW')),
                    if (availableFormats.isNotEmpty)
                      DropdownButton<String>(
                        value: selected,
                        underline: const SizedBox(),
                        items: availableFormats
                            .map(
                              (format) => DropdownMenuItem(
                                value: format,
                                child: Text(format),
                              ),
                            )
                            .toList(),
                        onChanged: (format) =>
                            setState(() => _selectedFormat = format),
                      ),
                  ],
                ),
                const SizedBox(height: 11),
                if (stats == null)
                  _emptyStats()
                else ...[
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final label in [
                          'Overview',
                          'Batting',
                          'Bowling',
                          'Fielding',
                          'Form',
                          'DNA',
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(label),
                              selected: section == label,
                              onSelected: (_) =>
                                  setState(() => section = label),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (section == 'Overview') ...[
                    _overviewGrid(stats),
                    TextButton.icon(
                      onPressed: () => showReport(
                        context,
                        '${widget.player.name} • $selected • Cricsheet\n${stats.matches} matches • ${stats.runs} runs • ${stats.wickets} wickets\nBatting strike rate: ${stats.battingStrikeRate} • Economy: ${stats.economy}',
                      ),
                      label: const Text('Save or share summary'),
                      icon: const Icon(Icons.share),
                    ),
                  ],
                  if (section == 'Overview' || section == 'Form') ...[
                    const SizedBox(height: 21),
                    _recentFormCard(stats),
                    SeriesBars(
                      "Wickets • newest first",
                      stats.recentPerformances
                          .take(_formWindow)
                          .map((e) => e.wickets)
                          .toList(),
                    ),
                  ],
                  if (section == "Overview" || section == "DNA") ...[
                    const SizedBox(height: 21),
                    _performanceDnaCard(stats),
                  ],
                  if (section == "Overview" || section == "Batting") ...[
                    const SizedBox(height: 21),
                    const _Eyebrow('BATTING'),
                    const SizedBox(height: 10),
                    _metricCard([
                      _Metric(
                        'Runs',
                        '${stats.runs}',
                        Icons.sports_cricket_rounded,
                      ),
                      _Metric(
                        'Average',
                        stats.battingAverage,
                        Icons.show_chart_rounded,
                      ),
                      _Metric(
                        'Strike rate',
                        stats.battingStrikeRate,
                        Icons.speed_rounded,
                      ),
                      _Metric(
                        'Highest',
                        '${stats.highestScore}${stats.highestNotOut ? '*' : ''}',
                        Icons.trending_up_rounded,
                      ),
                      _Metric(
                        '4s / 6s',
                        '${stats.fours} / ${stats.sixes}',
                        Icons.bolt_rounded,
                      ),
                      _Metric(
                        'Balls faced',
                        '${stats.ballsFaced}',
                        Icons.sports_cricket_outlined,
                      ),
                      _Metric(
                        '50s / 100s',
                        '${stats.fifties} / ${stats.hundreds}',
                        Icons.workspace_premium_outlined,
                      ),
                      _Metric('Ducks', '${stats.ducks}', Icons.exposure_zero),
                      _Metric(
                        'Dot balls %',
                        stats.ballsFaced == 0
                            ? '—'
                            : (100 * stats.batDots / stats.ballsFaced)
                                  .toStringAsFixed(1),
                        Icons.circle_outlined,
                      ),
                      _Metric(
                        'Boundary balls %',
                        stats.ballsFaced == 0
                            ? '—'
                            : (100 *
                                      (stats.fours + stats.sixes) /
                                      stats.ballsFaced)
                                  .toStringAsFixed(1),
                        Icons.sports_cricket,
                      ),
                      _Metric(
                        'Not outs',
                        '${stats.notOuts}',
                        Icons.shield_outlined,
                      ),
                    ]),
                    const SizedBox(height: 19),
                  ],
                  if (section == "Overview" || section == "Bowling") ...[
                    const _Eyebrow('BOWLING'),
                    const SizedBox(height: 10),
                    _metricCard([
                      _Metric(
                        'Wickets',
                        '${stats.wickets}',
                        Icons.sports_handball_outlined,
                      ),
                      _Metric('Economy', stats.economy, Icons.speed_rounded),
                      _Metric(
                        'Average',
                        stats.bowlingAverage,
                        Icons.show_chart_rounded,
                      ),
                      _Metric(
                        'Strike rate',
                        stats.bowlingStrikeRate,
                        Icons.timer_outlined,
                      ),
                      _Metric(
                        'Overs',
                        stats.overs,
                        Icons.sports_cricket_outlined,
                      ),
                      _Metric(
                        'Runs conceded',
                        '${stats.runsConceded}',
                        Icons.south_east_rounded,
                      ),
                      _Metric(
                        'Best figures',
                        stats.bestFigures,
                        Icons.workspace_premium_outlined,
                      ),
                      _Metric(
                        'Legal balls',
                        '${stats.bowlingBalls}',
                        Icons.sports_cricket,
                      ),
                      _Metric(
                        '4 / 5+ wicket innings',
                        '${stats.fourWickets} / ${stats.fiveWickets}',
                        Icons.stars,
                      ),
                      _Metric(
                        'Dot balls',
                        '${stats.dotBalls}',
                        Icons.circle_outlined,
                      ),
                    ]),
                    if (stats.wicketTypes.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      const _Eyebrow('BOWLER-CREDITED WICKET TYPES'),
                      const SizedBox(height: 9),
                      _wicketTypeCard(stats),
                    ],
                    const SizedBox(height: 19),
                  ],
                  if (section == "Overview" || section == "Fielding") ...[
                    const _Eyebrow('FIELDING'),
                    const SizedBox(height: 10),
                    _metricCard([
                      _Metric(
                        'Catches',
                        '${stats.catches}',
                        Icons.back_hand_outlined,
                      ),
                      _Metric(
                        'Run-out involvements',
                        '${stats.runOuts}',
                        Icons.directions_run_rounded,
                      ),
                      _Metric(
                        'Stumpings',
                        '${stats.stumpings}',
                        Icons.sports_cricket_outlined,
                      ),
                      _Metric(
                        'Total involvements',
                        '${stats.fieldingInvolvements}',
                        Icons.military_tech_outlined,
                      ),
                      _Metric(
                        'Per match',
                        stats.fieldingRate,
                        Icons.insights_outlined,
                      ),
                    ]),
                  ],
                ],
                const SizedBox(height: 18),
                const Text(
                  'Calculated from available Cricsheet ball-by-ball records. Run-out involvements count each fielder listed; fielding rate divides involvements by listed matches. Best figures show wickets/runs in one innings; dot balls count legal deliveries with zero total runs. Missing source coverage can affect these figures.',
                  style: TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 11,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 8),
                const Align(
                  alignment: Alignment.centerRight,
                  child: _SourceBadge(),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );

  Widget _errorState(String error) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_rounded, color: _muted, size: 32),
          const SizedBox(height: 12),
          const Text(
            'Could not load player statistics',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            error,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _muted, fontSize: 12),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () => setState(() => _statsFuture = _loadStats()),
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ],
      ),
    ),
  );

  Widget _identityCard(PlayerRecord player) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(19),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFF153353), Color(0xFF153353)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFF285177)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            PlayerAvatar(player),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    player.name,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      player.role,
                      player.country,
                    ].whereType<String>().join(' · '),
                    style: const TextStyle(color: _muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            const Icon(Icons.insights_rounded, color: _lime),
          ],
        ),
        const SizedBox(height: 17),
        const Divider(color: Color(0xFF285177), height: 1),
        const SizedBox(height: 13),
        _identityDetail(Icons.shield_outlined, 'Teams', player.team),
        const SizedBox(height: 9),
        _identityDetail(Icons.calendar_month_outlined, 'Career', player.period),
        const SizedBox(height: 9),
        _identityDetail(
          Icons.sports_cricket_outlined,
          'Styles',
          [
            player.battingStyle,
            player.bowlingStyle,
          ].whereType<String>().where((style) => style != '—').join(' · '),
        ),
      ],
    ),
  );

  Widget _recentFormCard(PlayerFormatStats stats) {
    final recent = stats.recentPerformances.take(_formWindow).toList();
    final trend = _formTrend(recent);
    final consistency = _consistencyIndex(recent);
    final batted = recent.where((match) => match.batted).toList();
    final averageRuns = batted.isEmpty
        ? '—'
        : (batted.fold<int>(0, (total, match) => total + match.runs) /
                  batted.length)
              .toStringAsFixed(1);
    final wickets = recent.fold<int>(
      0,
      (total, match) => total + match.wickets,
    );
    final maxRuns = recent.fold<int>(
      0,
      (highest, match) => match.runs > highest ? match.runs : highest,
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: _Eyebrow('RECENT FORM')),
              DropdownButton<int>(
                value: _formWindow,
                underline: const SizedBox(),
                isDense: true,
                items: const [5, 10, 15, 20]
                    .map(
                      (count) => DropdownMenuItem(
                        value: count,
                        child: Text('Last $count'),
                      ),
                    )
                    .toList(),
                onChanged: (count) {
                  if (count != null) setState(() => _formWindow = count);
                },
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            '${recent.length} matches available · newest first',
            style: const TextStyle(color: _muted, fontSize: 10),
          ),
          const SizedBox(height: 3),
          const Text(
            'Trend compares the latest half with the earlier half; DNB counts as 0 in the trend.',
            style: TextStyle(color: Color(0xFF94A3B8), fontSize: 9),
          ),
          const SizedBox(height: 10),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'Runs', label: Text('Runs')),
              ButtonSegment(value: 'Wickets', label: Text('Wkts')),
              ButtonSegment(value: 'Strike rate', label: Text('SR')),
              ButtonSegment(value: 'Economy', label: Text('Econ')),
            ],
            selected: {_formMetric},
            onSelectionChanged: (selection) =>
                setState(() => _formMetric = selection.first),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 130,
            child: _RecentFormChart(
              values: recent.reversed
                  .map(
                    (match) => switch (_formMetric) {
                      'Wickets' => match.wickets.toDouble(),
                      'Strike rate' => match.battingStrikeRate ?? 0,
                      'Economy' => match.bowlingEconomy ?? 0,
                      _ => match.runs.toDouble(),
                    },
                  )
                  .toList(),
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(height: 13),
          Row(
            children: [
              Expanded(child: _formSummary('AVG RUNS', averageRuns)),
              Expanded(child: _formSummary('WICKETS', '$wickets')),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text(
                      'RUNS TREND',
                      style: TextStyle(
                        color: _muted,
                        fontSize: 9,
                        letterSpacing: .6,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Icon(trend.icon, size: 14, color: trend.color),
                        const SizedBox(width: 4),
                        Text(
                          trend.label,
                          style: TextStyle(
                            color: trend.color,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _consistencyCard(consistency),
          const SizedBox(height: 14),
          if (recent.isEmpty)
            const Text(
              'No recent match data for this format.',
              style: TextStyle(color: _muted, fontSize: 11),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: recent.map((match) {
                  final ratio = maxRuns == 0 ? 0.0 : match.runs / maxRuns;
                  final barHeight = 7 + ratio * 52;
                  return SizedBox(
                    width: 58,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            match.batted ? '${match.runs}' : 'DNB',
                            style: const TextStyle(fontSize: 9, color: _muted),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            height: barHeight,
                            decoration: BoxDecoration(
                              color: match == recent.first
                                  ? _lime
                                  : const Color(0xFF285177),
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            match.shortDate,
                            style: const TextStyle(fontSize: 8, color: _muted),
                          ),
                          Text(
                            match.oppositionShort,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 8, color: _muted),
                          ),
                          if (match.wickets > 0)
                            Text(
                              'W${match.wickets}',
                              style: const TextStyle(
                                fontSize: 8,
                                color: _lime,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _performanceDnaCard(PlayerFormatStats stats) {
    final recent = stats.recentPerformances.take(_formWindow).toList();
    final recentBatting = recent.where((match) => match.batted).toList();
    final recentBowling = recent.where((match) => match.bowled).toList();
    final careerBatting = stats.battingInnings == 0
        ? null
        : stats.runs / stats.battingInnings;
    final recentBattingAverage = recentBatting.length < 3
        ? null
        : recentBatting.fold<int>(0, (sum, match) => sum + match.runs) /
              recentBatting.length;
    final battingChange =
        careerBatting == null ||
            careerBatting == 0 ||
            recentBattingAverage == null
        ? null
        : recentBattingAverage / careerBatting - 1;
    final careerWicketRate = stats.bowlingAppearances == 0
        ? null
        : stats.wickets / stats.bowlingAppearances;
    final recentWicketRate = recentBowling.length < 3
        ? null
        : recentBowling.fold<int>(0, (sum, match) => sum + match.wickets) /
              recentBowling.length;
    final bowlingChange =
        careerWicketRate == null ||
            careerWicketRate == 0 ||
            recentWicketRate == null
        ? null
        : recentWicketRate / careerWicketRate - 1;
    final boundaryShare = stats.runs == 0
        ? null
        : ((stats.fours * 4 + stats.sixes * 6) / stats.runs)
              .clamp(0.0, 1.0)
              .toDouble();
    final radarValues = <double?>[
      stats.dismissals == 0
          ? null
          : (stats.runs / stats.dismissals / 50).clamp(0.0, 1.0),
      stats.ballsFaced == 0
          ? null
          : (stats.runs * 100 / stats.ballsFaced / 200).clamp(0.0, 1.0),
      boundaryShare,
      stats.bowlingBalls == 0
          ? null
          : (1 - stats.runsConceded * 6 / stats.bowlingBalls / 15).clamp(
              0.0,
              1.0,
            ),
      stats.matches == 0
          ? null
          : (stats.fieldingInvolvements / stats.matches / 1.5).clamp(0.0, 1.0),
    ];
    final strengths = <_DnaSignal>[];
    final areasToWatch = <_DnaSignal>[];
    void addSignal(String label, double? change) {
      if (change == null) return;
      final percent = '${(change.abs() * 100).round()}% vs career baseline';
      if (change >= .15) {
        strengths.add(_DnaSignal(label, percent, Icons.trending_up_rounded));
      } else if (change <= -.15) {
        areasToWatch.add(
          _DnaSignal(label, percent, Icons.trending_down_rounded),
        );
      }
    }

    addSignal('Recent scoring rate', battingChange);
    addSignal('Recent wickets per bowling appearance', bowlingChange);
    final role = widget.player.role?.trim().isNotEmpty == true
        ? widget.player.role!
        : stats.battingInnings > 0 && stats.bowlingBalls > 0
        ? 'Batting + bowling'
        : stats.bowlingBalls > 0
        ? 'Bowling profile'
        : stats.battingInnings > 0
        ? 'Batting profile'
        : 'Role emerging';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0D1526), Color(0xFF131C30)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF263956)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bubble_chart_rounded, color: _lime, size: 18),
              const SizedBox(width: 8),
              const Expanded(child: _Eyebrow('PERFORMANCE DNA')),
              _dnaRoleTag(role),
            ],
          ),
          const SizedBox(height: 5),
          const Text(
            'Stat tendencies from this format',
            style: TextStyle(color: _muted, fontSize: 10),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 210,
            child: Center(child: _PerformanceRadar(values: radarValues)),
          ),
          const Text(
            'Normalised scales: average 50, strike rate 200, boundary share 100%, economy 15, fielding involvements 1.5 per match. Missing data leaves an axis empty.',
            style: TextStyle(color: _muted, fontSize: 9),
          ),
          const SizedBox(height: 14),
          _dnaFactor(
            'Runs from boundaries',
            boundaryShare == null ? '—' : '${(boundaryShare * 100).round()}%',
            boundaryShare,
          ),
          const SizedBox(height: 11),
          _dnaFactor(
            'Recent scoring vs career',
            _dnaChangeLabel(battingChange),
            battingChange == null
                ? null
                : ((battingChange + 1).clamp(0.0, 2.0) / 2),
          ),
          const SizedBox(height: 11),
          _dnaFactor(
            'Recent wickets vs career',
            _dnaChangeLabel(bowlingChange),
            bowlingChange == null
                ? null
                : ((bowlingChange + 1).clamp(0.0, 2.0) / 2),
          ),
          const SizedBox(height: 14),
          _dnaSignalList('STRENGTH SIGNALS', strengths, _lime),
          const SizedBox(height: 10),
          _dnaSignalList(
            'AREAS TO WATCH',
            areasToWatch,
            const Color(0xFFF1BD73),
          ),
          const SizedBox(height: 8),
          const Text(
            'Signals compare recent output with this player’s own career baseline; changes under 15% are not labelled. They are descriptive, not peer rankings or predictions.',
            style: TextStyle(
              color: Color(0xFF94A3B8),
              fontSize: 9,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  String _dnaChangeLabel(double? change) => change == null
      ? 'Need more sample'
      : '${change >= 0 ? '+' : ''}${(change * 100).round()}%';

  Widget _dnaRoleTag(String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0xFF103550),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: const TextStyle(
        color: _lime,
        fontSize: 9,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  Widget _dnaFactor(String label, String value, double? progress) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: _muted, fontSize: 10),
            ),
          ),
          Text(
            value,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
          ),
        ],
      ),
      const SizedBox(height: 5),
      ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(
          value: progress == null ? 0 : progress.clamp(0.0, 1.0),
          minHeight: 5,
          backgroundColor: const Color(0xFF263956),
          valueColor: const AlwaysStoppedAnimation<Color>(_lime),
        ),
      ),
    ],
  );

  Widget _dnaSignalList(String title, List<_DnaSignal> signals, Color color) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Eyebrow(title),
          const SizedBox(height: 6),
          if (signals.isEmpty)
            const Text(
              'Not enough sample to identify a clear signal.',
              style: TextStyle(color: _muted, fontSize: 10),
            )
          else
            ...signals.map(
              (signal) => Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Row(
                  children: [
                    Icon(signal.icon, size: 14, color: color),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        signal.label,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      signal.detail,
                      style: TextStyle(color: color, fontSize: 9),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );

  Widget _formSummary(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(color: _muted, fontSize: 9, letterSpacing: .6),
      ),
      const SizedBox(height: 3),
      Text(
        value,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
      ),
    ],
  );

  Widget _consistencyCard(_ConsistencyIndex? result) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: _line),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(child: _Eyebrow('CONSISTENCY INDEX')),
            Text(
              result == null ? '—' : '${result.score.round()} / 100',
              style: const TextStyle(
                color: _lime,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: LinearProgressIndicator(
            value: result?.scoreFraction ?? 0,
            minHeight: 6,
            backgroundColor: const Color(0xFF263956),
            valueColor: const AlwaysStoppedAnimation<Color>(_lime),
          ),
        ),
        const SizedBox(height: 7),
        Text(
          result == null
              ? 'Need 3 batting appearances with a positive average in this window.'
              : 'Last ${result.sampleSize} batting appearances · DNB excluded, ducks included; match innings are combined.',
          style: const TextStyle(color: _muted, fontSize: 9, height: 1.35),
        ),
        const SizedBox(height: 3),
        const Text(
          'Formula: 100 ÷ (1 + population SD ÷ mean runs). Higher means less score variation; small samples are less reliable.',
          style: TextStyle(color: Color(0xFF94A3B8), fontSize: 9, height: 1.35),
        ),
      ],
    ),
  );

  _ConsistencyIndex? _consistencyIndex(List<PlayerMatchPerformance> matches) {
    final scores = matches
        .where((match) => match.batted)
        .map((match) => match.runs.toDouble())
        .toList();
    if (scores.length < 3) return null;
    final mean = scores.reduce((total, score) => total + score) / scores.length;
    if (mean <= 0) return null;
    final variance =
        scores.fold<double>(
          0,
          (total, score) => total + math.pow(score - mean, 2),
        ) /
        scores.length;
    final coefficientOfVariation = math.sqrt(variance) / mean;
    final score = (100 / (1 + coefficientOfVariation)).clamp(0, 100).toDouble();
    return _ConsistencyIndex(score: score, sampleSize: scores.length);
  }

  _FormTrend _formTrend(List<PlayerMatchPerformance> matches) {
    final split = (matches.length / 2).ceil();
    if (matches.length < 2 || split >= matches.length) {
      return const _FormTrend('Need more data', Icons.remove_rounded, _muted);
    }
    final latest =
        matches.take(split).fold<int>(0, (sum, match) => sum + match.runs) /
        split;
    final earlierMatches = matches.skip(split).toList();
    final earlier =
        earlierMatches.fold<int>(0, (sum, match) => sum + match.runs) /
        earlierMatches.length;
    final difference = latest - earlier;
    if (difference > 0.5) {
      return const _FormTrend('Rising', Icons.trending_up_rounded, _lime);
    }
    if (difference < -0.5) {
      return const _FormTrend(
        'Falling',
        Icons.trending_down_rounded,
        Color(0xFFF1BD73),
      );
    }
    return const _FormTrend('Steady', Icons.trending_flat_rounded, _muted);
  }

  Widget _identityDetail(IconData icon, String label, String value) => Row(
    children: [
      Icon(icon, size: 15, color: _lime),
      const SizedBox(width: 8),
      SizedBox(
        width: 51,
        child: Text(label, style: const TextStyle(color: _muted, fontSize: 11)),
      ),
      Expanded(
        child: Text(
          value.isEmpty ? 'Not available' : value,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        ),
      ),
    ],
  );

  Widget _overviewGrid(PlayerFormatStats stats) => Wrap(
    spacing: 9,
    runSpacing: 9,
    children: [
      _overviewTile(
        'MATCHES',
        '${stats.matches}',
        Icons.sports_cricket_rounded,
      ),
      _overviewTile(
        'INNINGS',
        '${stats.battingInnings}',
        Icons.view_list_rounded,
      ),
      _overviewTile('NOT OUTS', '${stats.notOuts}', Icons.shield_outlined),
      _overviewTile('DISMISSALS', '${stats.dismissals}', Icons.logout_rounded),
    ],
  );

  Widget _overviewTile(String label, String value, IconData icon) => SizedBox(
    width: 154,
    child: Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: _lime, size: 16),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: const TextStyle(
              color: _muted,
              fontSize: 9,
              letterSpacing: .8,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _metricCard(List<_Metric> metrics) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _line),
    ),
    child: Wrap(
      spacing: 4,
      runSpacing: 14,
      children: metrics
          .map(
            (metric) => SizedBox(
              width: 145,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(metric.icon, color: _lime, size: 15),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          metric.value,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          metric.label,
                          style: const TextStyle(color: _muted, fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    ),
  );

  Widget _wicketTypeCard(PlayerFormatStats stats) {
    final wicketTypes = stats.wicketTypes.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: _line),
      ),
      child: Wrap(
        spacing: 7,
        runSpacing: 7,
        children: wicketTypes
            .map(
              (entry) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  '${entry.key}  ${entry.value}',
                  style: const TextStyle(
                    color: _muted,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _emptyStats() => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _line),
    ),
    child: const Column(
      children: [
        Icon(Icons.query_stats_rounded, color: _lime, size: 28),
        SizedBox(height: 9),
        Text(
          'No match statistics found',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        SizedBox(height: 5),
        Text(
          'This player has no matching records in the imported dataset.',
          textAlign: TextAlign.center,
          style: TextStyle(color: _muted, fontSize: 11, height: 1.4),
        ),
      ],
    ),
  );
}

class PlayerFormatStats {
  DateTime? latestImportedAt;
  final Set<String> matchIds = {};
  final List<PlayerMatchPerformance> recentPerformances = [];
  int ducks = 0, batDots = 0, fourWickets = 0, fiveWickets = 0;
  int battingInnings = 0;
  int notOuts = 0;
  int runs = 0;
  int dismissals = 0;
  int ballsFaced = 0;
  int fours = 0;
  int sixes = 0;
  int fifties = 0;
  int hundreds = 0;
  int highestScore = 0;
  bool highestNotOut = false;
  int bowlingBalls = 0;
  int dotBalls = 0;
  int runsConceded = 0;
  int wickets = 0;
  int bowlingAppearances = 0;
  int bestBowlingWickets = 0;
  int? bestBowlingRuns;
  final Map<String, int> wicketTypes = {};
  int catches = 0;
  int runOuts = 0;
  int stumpings = 0;

  int get matches => matchIds.length;
  int get fieldingInvolvements => catches + runOuts + stumpings;
  String get fieldingRate =>
      matches == 0 ? '—' : (fieldingInvolvements / matches).toStringAsFixed(2);
  String get battingAverage =>
      dismissals == 0 ? '—' : (runs / dismissals).toStringAsFixed(2);
  String get battingStrikeRate =>
      ballsFaced == 0 ? '—' : (runs * 100 / ballsFaced).toStringAsFixed(2);
  String get bowlingAverage =>
      wickets == 0 ? '—' : (runsConceded / wickets).toStringAsFixed(2);
  String get economy => bowlingBalls == 0
      ? '—'
      : (runsConceded * 6 / bowlingBalls).toStringAsFixed(2);
  String get bowlingStrikeRate =>
      wickets == 0 ? '—' : (bowlingBalls / wickets).toStringAsFixed(2);
  String get overs => '${bowlingBalls ~/ 6}.${bowlingBalls % 6}';
  String get bestFigures =>
      bestBowlingRuns == null ? '—' : '$bestBowlingWickets/$bestBowlingRuns';

  PlayerMatchPerformance addMatch(
    Map<String, dynamic> fullData,
    String name, {
    required String? matchDate,
    required String opposition,
  }) {
    final innings = fullData['innings'];
    if (innings is! List) {
      return PlayerMatchPerformance(
        matchDate: matchDate,
        opposition: opposition,
        runs: 0,
        wickets: 0,
        batted: false,
        bowled: false,
      );
    }
    var matchRuns = 0;
    var matchWickets = 0;
    var matchBattingBalls = 0;
    var matchBowlingBalls = 0;
    var matchRunsConceded = 0;
    var matchBattingInnings = 0;
    var matchBowled = false;
    for (final item in innings) {
      if (item is! Map<String, dynamic> || item['super_over'] == true) continue;
      final overs = item['overs'];
      if (overs is! List) continue;
      var appearedAtBat = false;
      var dismissedInInnings = false;
      var inningRuns = 0;
      var bowlerInningsRuns = 0;
      var bowlerInningsWickets = 0;
      var bowledInInnings = false;
      for (final over in overs) {
        if (over is! Map<String, dynamic> || over['deliveries'] is! List) {
          continue;
        }
        for (final delivery in over['deliveries'] as List) {
          if (delivery is! Map<String, dynamic>) continue;
          final batter = delivery['batter']?.toString();
          final nonStriker = delivery['non_striker']?.toString();
          final bowler = delivery['bowler']?.toString();
          final runs = delivery['runs'] is Map<String, dynamic>
              ? delivery['runs'] as Map<String, dynamic>
              : const <String, dynamic>{};
          final batterRuns = (runs['batter'] as num?)?.toInt() ?? 0;
          final extras = delivery['extras'] is Map<String, dynamic>
              ? delivery['extras'] as Map<String, dynamic>
              : const <String, dynamic>{};
          final illegalBall =
              extras.containsKey('wides') || extras.containsKey('noballs');

          if (batter == name || nonStriker == name) appearedAtBat = true;
          if (batter == name) {
            inningRuns += batterRuns;
            if (!extras.containsKey('wides')) {
              ballsFaced++;
              matchBattingBalls++;
              if (batterRuns == 0) batDots++;
            }
            if (batterRuns == 4 && runs['non_boundary'] != true) fours++;
            if (batterRuns == 6 && runs['non_boundary'] != true) sixes++;
          }
          if (bowler == name) {
            bowledInInnings = true;
            if (!illegalBall) {
              bowlingBalls++;
              matchBowlingBalls++;
            }
            final totalRuns = (runs['total'] as num?)?.toInt() ?? 0;
            if (!illegalBall && totalRuns == 0) dotBalls++;
            final bowlerPenalty =
                ((extras['byes'] as num?)?.toInt() ?? 0) +
                ((extras['legbyes'] as num?)?.toInt() ?? 0) +
                ((extras['penalty'] as num?)?.toInt() ?? 0);
            final conceded = totalRuns - bowlerPenalty;
            runsConceded += conceded;
            matchRunsConceded += conceded;
            bowlerInningsRuns += conceded;
          }

          final wicketsInDelivery = delivery['wickets'];
          if (wicketsInDelivery is! List) continue;
          for (final wicket in wicketsInDelivery) {
            if (wicket is! Map<String, dynamic>) continue;
            final kind = wicket['kind']?.toString().toLowerCase() ?? '';
            final playerOut = wicket['player_out']?.toString();
            if (playerOut == name &&
                !const {
                  'retired hurt',
                  'absent hurt',
                  'retired not out',
                }.contains(kind)) {
              dismissedInInnings = true;
            }
            if (bowler == name && !_isBowlerUncredited(kind)) {
              wickets++;
              bowlerInningsWickets++;
              matchWickets++;
              final wicketType = _displayWicketType(kind);
              wicketTypes.update(
                wicketType,
                (count) => count + 1,
                ifAbsent: () => 1,
              );
            }
            final fielders = wicket['fielders'];
            final creditedFielders = fielders is List
                ? fielders
                      .map(
                        (entry) =>
                            entry is Map ? entry['name']?.toString() : null,
                      )
                      .whereType<String>()
                      .toList()
                : [wicket['fielder']?.toString()].whereType<String>().toList();
            if (!creditedFielders.contains(name) &&
                !(kind == 'caught and bowled' && bowler == name)) {
              continue;
            }
            if (kind == 'caught' || kind == 'caught and bowled') catches++;
            if (kind == 'stumped') stumpings++;
            if (kind == 'run out') runOuts++;
          }
        }
      }
      if (bowledInInnings) {
        matchBowled = true;
        if (bowlerInningsWickets == 4) fourWickets++;
        if (bowlerInningsWickets >= 5) fiveWickets++;
        final isBetter =
            bestBowlingRuns == null ||
            bowlerInningsWickets > bestBowlingWickets ||
            (bowlerInningsWickets == bestBowlingWickets &&
                bowlerInningsRuns < bestBowlingRuns!);
        if (isBetter) {
          bestBowlingWickets = bowlerInningsWickets;
          bestBowlingRuns = bowlerInningsRuns;
        }
      }
      if (!appearedAtBat) continue;
      battingInnings++;
      matchBattingInnings++;
      runs += inningRuns;
      matchRuns += inningRuns;
      if (inningRuns >= 100) {
        hundreds++;
      } else if (inningRuns >= 50) {
        fifties++;
      }
      if (dismissedInInnings) {
        dismissals++;
        if (inningRuns == 0) ducks++;
      } else {
        notOuts++;
      }
      if (inningRuns > highestScore) {
        highestScore = inningRuns;
        highestNotOut = !dismissedInInnings;
      } else if (inningRuns == highestScore && !dismissedInInnings) {
        highestNotOut = true;
      }
    }
    if (matchBowled) bowlingAppearances++;
    return PlayerMatchPerformance(
      matchDate: matchDate,
      opposition: opposition,
      runs: matchRuns,
      wickets: matchWickets,
      batted: matchBattingInnings > 0,
      bowled: matchBowled,
      battingStrikeRate: matchBattingBalls == 0
          ? null
          : matchRuns * 100 / matchBattingBalls,
      bowlingEconomy: matchBowlingBalls == 0
          ? null
          : matchRunsConceded * 6 / matchBowlingBalls,
    );
  }

  bool _isBowlerUncredited(String kind) => const {
    'run out',
    'retired hurt',
    'retired out',
    'obstructing the field',
  }.contains(kind);

  String _displayWicketType(String kind) => switch (kind) {
    'bowled' => 'Bowled',
    'caught' => 'Caught',
    'caught and bowled' => 'Caught & bowled',
    'lbw' => 'LBW',
    'stumped' => 'Stumped',
    'hit wicket' => 'Hit wicket',
    'hit the ball twice' => 'Hit ball twice',
    'handled the ball' => 'Handled ball',
    'obstructing the field' => 'Obstructing field',
    _ => kind.isEmpty ? 'Other' : kind,
  };
}

class PlayerMatchPerformance {
  const PlayerMatchPerformance({
    required this.matchDate,
    required this.opposition,
    required this.runs,
    required this.wickets,
    required this.batted,
    required this.bowled,
    this.battingStrikeRate,
    this.bowlingEconomy,
  });

  final String? matchDate;
  final String opposition;
  final int runs;
  final int wickets;
  final bool batted;
  final bool bowled;
  final double? battingStrikeRate;
  final double? bowlingEconomy;

  String get shortDate => matchDate != null && matchDate!.length >= 10
      ? matchDate!.substring(5, 10)
      : '—';
  String get oppositionShort {
    final team = opposition.trim();
    if (team.isEmpty) return 'Match';
    return team.length <= 10 ? team : '${team.substring(0, 9)}…';
  }
}

class _FormTrend {
  const _FormTrend(this.label, this.icon, this.color);

  final String label;
  final IconData icon;
  final Color color;
}

class _ConsistencyIndex {
  const _ConsistencyIndex({required this.score, required this.sampleSize});

  final double score;
  final int sampleSize;

  double get scoreFraction => score / 100;
}

class _RecentFormChart extends StatelessWidget {
  const _RecentFormChart({required this.values, required this.color});
  final List<double> values;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _RecentFormPainter(
      values,
      color,
      Theme.of(context).colorScheme.outlineVariant,
      Theme.of(context).colorScheme.onSurfaceVariant,
    ),
    child: const SizedBox.expand(),
  );
}

class _RecentFormPainter extends CustomPainter {
  _RecentFormPainter(this.values, this.color, this.grid, this.label);
  final List<double> values;
  final Color color, grid, label;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Rect.fromLTRB(18, 8, size.width - 10, size.height - 20);
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i < 3; i++) {
      final y = bounds.top + bounds.height * i / 2;
      canvas.drawLine(
        Offset(bounds.left, y),
        Offset(bounds.right, y),
        gridPaint,
      );
    }
    if (values.isEmpty) {
      final empty = TextPainter(
        text: TextSpan(
          text: 'No recent innings data',
          style: TextStyle(color: label, fontSize: 11),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      empty.paint(
        canvas,
        Offset(
          (size.width - empty.width) / 2,
          (size.height - empty.height) / 2,
        ),
      );
      return;
    }
    final maxValue = math.max(1.0, values.reduce(math.max));
    final points = [
      for (var i = 0; i < values.length; i++)
        Offset(
          values.length == 1
              ? bounds.center.dx
              : bounds.left + bounds.width * i / (values.length - 1),
          bounds.bottom - bounds.height * values[i] / maxValue,
        ),
    ];
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    for (final point in points) {
      canvas.drawCircle(point, 3.5, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _RecentFormPainter old) =>
      old.values != values || old.color != color || old.grid != grid;
}

class _PerformanceRadar extends StatelessWidget {
  const _PerformanceRadar({required this.values});
  final List<double?> values;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(280, 210),
    painter: _PerformanceRadarPainter(
      values,
      Theme.of(context).colorScheme.primary,
      Theme.of(context).colorScheme.outlineVariant,
      Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  );
}

class _PerformanceRadarPainter extends CustomPainter {
  _PerformanceRadarPainter(this.values, this.accent, this.grid, this.label);
  final List<double?> values;
  final Color accent, grid, label;
  static const names = [
    'Average',
    'Strike',
    'Boundaries',
    'Economy',
    'Fielding',
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width * .32, size.height * .36);
    Offset point(int index, double scale) {
      final angle = -math.pi / 2 + 2 * math.pi * index / values.length;
      return center + Offset(math.cos(angle), math.sin(angle)) * radius * scale;
    }

    final gridPaint = Paint()
      ..color = grid
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final scale in [.33, .66, 1.0]) {
      final ring = Path();
      for (var i = 0; i < values.length; i++) {
        final p = point(i, scale);
        if (i == 0) {
          ring.moveTo(p.dx, p.dy);
        } else {
          ring.lineTo(p.dx, p.dy);
        }
      }
      ring.close();
      canvas.drawPath(ring, gridPaint);
    }
    for (var i = 0; i < values.length; i++) {
      final p = point(i, 1);
      canvas.drawLine(center, p, gridPaint);
      final angle = -math.pi / 2 + 2 * math.pi * i / values.length;
      final labelPoint =
          center + Offset(math.cos(angle), math.sin(angle)) * (radius + 19);
      final painter = TextPainter(
        text: TextSpan(
          text: names[i],
          style: TextStyle(color: label, fontSize: 9),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 74);
      painter.paint(
        canvas,
        Offset(
          labelPoint.dx - painter.width / 2,
          labelPoint.dy - painter.height / 2,
        ),
      );
    }
    final profile = Path();
    var count = 0;
    for (var i = 0; i < values.length; i++) {
      final value = values[i];
      if (value == null) continue;
      final p = point(i, value.clamp(0.0, 1.0));
      if (count == 0) {
        profile.moveTo(p.dx, p.dy);
      } else {
        profile.lineTo(p.dx, p.dy);
      }
      count++;
    }
    if (count >= 3) {
      profile.close();
      canvas.drawPath(
        profile,
        Paint()
          ..color = accent.withValues(alpha: .18)
          ..style = PaintingStyle.fill,
      );
      canvas.drawPath(
        profile,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PerformanceRadarPainter old) =>
      old.values != values ||
      old.accent != accent ||
      old.grid != grid ||
      old.label != label;
}

class _DnaSignal {
  const _DnaSignal(this.label, this.detail, this.icon);

  final String label;
  final String detail;
  final IconData icon;
}

class _Metric {
  const _Metric(this.label, this.value, this.icon);
  final String label;
  final String value;
  final IconData icon;
}

class _Eyebrow extends StatelessWidget {
  const _Eyebrow(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Text(
    label,
    style: const TextStyle(
      fontSize: 10,
      fontWeight: FontWeight.w800,
      letterSpacing: 1.2,
      color: _muted,
    ),
  );
}

class _SourceBadge extends StatelessWidget {
  const _SourceBadge();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0xFF103550),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFF263956)),
    ),
    child: const Text(
      'CRICSHEET',
      style: TextStyle(
        color: _lime,
        fontSize: 8,
        fontWeight: FontWeight.w800,
        letterSpacing: .8,
      ),
    ),
  );
}
