import 'features/showcase.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'core/archive.dart' as http;

import 'core/supabase_config.dart';
import 'models/player_record.dart';
import 'player_profile_screen.dart';

const _teamLime = Color(0xFF00D4FF);
const _teamPanel = Color(0xFF131C30);
const _teamMuted = Color(0xFF94A3B8);
const _teamLine = Color(0xFF263956);

Future<TeamAnalytics> loadTeamAnalytics(String teamName) async {
  final rows = <Map<String, dynamic>>[];
  var offset = 0;
  while (true) {
    final escapedTeam =
        '"${teamName.replaceAll(r'\', r'\\').replaceAll('"', r'\"')}"';
    final uri = Uri.parse('${SupabaseConfig.url}/rest/v1/cricket_matches').replace(
      queryParameters: {
        'select':
            'match_id,match_date,match_type,winner,teams,season,event_name,full_data,imported_at',
        'teams': 'cs.{$escapedTeam}',
        'order': 'match_date.desc,match_id.desc',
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
      throw StateError('Team match request returned ${response.statusCode}.');
    }
    final page = (jsonDecode(response.body) as List<dynamic>)
        .cast<Map<String, dynamic>>();
    rows.addAll(page);
    if (page.length < 500) break;
    offset += 500;
  }

  final analytics = TeamAnalytics();
  for (final row in rows) {
    final importedAt = DateTime.tryParse(row['imported_at']?.toString() ?? '');
    if (importedAt != null &&
        (analytics.latestImportedAt == null ||
            importedAt.isAfter(analytics.latestImportedAt!))) {
      analytics.latestImportedAt = importedAt.toUtc();
    }
    final fullData = row['full_data'];
    if (fullData is! Map<String, dynamic>) continue;
    final info = fullData['info'];
    if (info is! Map<String, dynamic>) continue;
    final matchTeams = (info['teams'] as List<dynamic>? ?? const [])
        .map((value) => value.toString())
        .toList();
    if (!matchTeams.contains(teamName)) continue;
    analytics.addMatch(
      teamName: teamName,
      matchId: row['match_id']?.toString() ?? '',
      matchDate: row['match_date']?.toString(),
      winner: row['winner']?.toString(),
      teams: matchTeams,
      season: row['season']?.toString() ?? info['season']?.toString(),
      tournament:
          row['event_name']?.toString() ??
          (info['event'] is Map ? info['event']['name']?.toString() : null),
      fullData: fullData,
    );
  }
  return analytics;
}

class TeamProfileScreen extends StatefulWidget {
  const TeamProfileScreen({
    super.key,
    required this.teamName,
    required this.squad,
  });

  final String teamName;
  final List<PlayerRecord> squad;

  @override
  State<TeamProfileScreen> createState() => _TeamProfileScreenState();
}

class _TeamProfileScreenState extends State<TeamProfileScreen> {
  late final Future<TeamAnalytics> _analytics = _loadAnalytics();
  String _formatFilter = 'All formats';
  String _seasonFilter = 'All seasons';
  String _tournamentFilter = 'All tournaments';
  DateTimeRange? _dateRange;
  int _trendWindow = 10;

  Future<TeamAnalytics> _loadAnalytics() => loadTeamAnalytics(widget.teamName);

  Widget _filterPanel(TeamAnalytics data) {
    final seasons = data.seasons;
    final tournaments = data.tournaments;
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: _teamPanel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _teamLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: _TeamEyebrow('FILTER TEAM PERFORMANCE')),
              TextButton(
                onPressed: () => setState(() {
                  _formatFilter = 'All formats';
                  _seasonFilter = 'All seasons';
                  _tournamentFilter = 'All tournaments';
                  _dateRange = null;
                }),
                child: const Text('Reset', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: _filterDropdown('Format', _formatFilter, [
                  'All formats',
                  ...data.formats.toList()..sort(),
                ], (value) => setState(() => _formatFilter = value)),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _filterDropdown('Season', _seasonFilter, [
                  'All seasons',
                  ...seasons,
                ], (value) => setState(() => _seasonFilter = value)),
              ),
            ],
          ),
          const SizedBox(height: 9),
          _filterDropdown('Tournament', _tournamentFilter, [
            'All tournaments',
            ...tournaments,
          ], (value) => setState(() => _tournamentFilter = value)),
          const SizedBox(height: 9),
          OutlinedButton.icon(
            onPressed: _chooseDateRange,
            icon: const Icon(Icons.date_range_rounded, size: 16),
            label: Text(
              _dateRange == null
                  ? 'All dates'
                  : '${_dateLabel(_dateRange!.start)} – ${_dateLabel(_dateRange!.end)}',
            ),
          ),
        ],
      ),
    );
  }

  Widget _venuePanel(TeamAnalytics data) {
    final grouped = <String, List<TeamMatchSummary>>{};
    for (final match in data.recentMatches) {
      if (match.venue.isNotEmpty && match.venue != 'Unknown venue') {
        grouped.putIfAbsent(match.venue, () => []).add(match);
      }
    }
    final venues =
        grouped.entries.where((entry) => entry.value.length >= 3).toList()
          ..sort((a, b) => b.value.length.compareTo(a.value.length));
    if (venues.isEmpty) {
      return _emptyCard(
        'Venue splits need at least three recorded matches per ground.',
      );
    }
    return Column(
      children: [
        for (final entry in venues.take(6))
          ListTile(
            title: Text(entry.key),
            subtitle: Text(
              '${entry.value.where((m) => m.result == "WON").length} wins / ${entry.value.length} matches',
            ),
            trailing: Text(
              '${(100 * entry.value.where((m) => m.result == "WON").length / entry.value.length).toStringAsFixed(0)}%',
            ),
          ),
      ],
    );
  }

  Widget _filterDropdown(
    String label,
    String value,
    List<String> options,
    ValueChanged<String> onChanged,
  ) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(11),
      border: Border.all(color: _teamLine),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: _teamMuted, fontSize: 9)),
        DropdownButton<String>(
          value: value,
          isExpanded: true,
          isDense: true,
          underline: const SizedBox(),
          items: options
              .toSet()
              .map(
                (option) => DropdownMenuItem(
                  value: option,
                  child: Text(
                    option,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              )
              .toList(),
          onChanged: (next) {
            if (next != null) onChanged(next);
          },
        ),
      ],
    ),
  );

  Future<void> _chooseDateRange() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
      initialDateRange: _dateRange,
      helpText: 'Filter team match dates',
    );
    if (range != null && mounted) setState(() => _dateRange = range);
  }

  String _dateLabel(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Widget _trendPanel(TeamAnalytics data) {
    final matches = data.recentMatches
        .take(_trendWindow)
        .toList()
        .reversed
        .toList();
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(child: _TeamEyebrow('RUN SCORING TREND')),
                DropdownButton<int>(
                  value: _trendWindow,
                  isDense: true,
                  underline: const SizedBox.shrink(),
                  items: const [5, 10, 20]
                      .map(
                        (count) => DropdownMenuItem(
                          value: count,
                          child: Text('Last $count'),
                        ),
                      )
                      .toList(),
                  onChanged: (count) {
                    if (count != null) setState(() => _trendWindow = count);
                  },
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Runs scored and conceded in the most recent filtered matches.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            if (matches.isEmpty)
              const SizedBox(
                height: 110,
                child: Center(
                  child: Text('No match trend data for these filters.'),
                ),
              )
            else
              SizedBox(
                height: 130,
                child: CustomPaint(
                  painter: _TeamRunTrendPainter(
                    matches
                        .map((match) => match.runsScored.toDouble())
                        .toList(),
                    matches
                        .map((match) => match.runsConceded.toDouble())
                        .toList(),
                    colors.primary,
                    colors.tertiary,
                    colors.outlineVariant,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 16,
              children: [
                _trendLegend('Scored', colors.primary),
                _trendLegend('Conceded', colors.tertiary),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _trendLegend(String label, Color color) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 5),
      Text(label, style: Theme.of(context).textTheme.labelSmall),
    ],
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      title: const Text('Team profile', style: TextStyle(fontSize: 15)),
    ),
    body: SafeArea(
      child: FutureBuilder<TeamAnalytics>(
        future: _analytics,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: _teamLime),
            );
          }
          if (snapshot.hasError) return _error(snapshot.error.toString());
          final allData = snapshot.data ?? TeamAnalytics();
          final data = allData.filtered(
            format: _formatFilter,
            season: _seasonFilter,
            tournament: _tournamentFilter,
            dateRange: _dateRange,
          );
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
            children: [
              _heroCard(data),
              if (data.latestImportedAt != null)
                Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Text(
                    'Cricsheet data imported ${data.latestImportedAt!.toIso8601String().replaceFirst('T', ' ').split('.').first} UTC',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              const SizedBox(height: 16),
              _filterPanel(allData),
              const SizedBox(height: 22),
              _trendPanel(data),
              const SizedBox(height: 22),
              const _TeamEyebrow('MATCH RECORD'),
              const SizedBox(height: 10),
              Wrap(
                spacing: 9,
                runSpacing: 9,
                children: [
                  _statTile(
                    'Played',
                    '${data.matches}',
                    Icons.sports_cricket_rounded,
                  ),
                  _statTile('Won', '${data.wins}', Icons.emoji_events_outlined),
                  _statTile(
                    'Lost',
                    '${data.losses}',
                    Icons.trending_down_rounded,
                  ),
                  _statTile(
                    'Tied',
                    '${data.ties}',
                    Icons.compare_arrows_rounded,
                  ),
                  _statTile(
                    'No result',
                    '${data.noResults}',
                    Icons.remove_circle_outline,
                  ),
                  _statTile('Win rate', data.winRate, Icons.insights_outlined),
                ],
              ),
              const SizedBox(height: 22),
              const _TeamEyebrow('SCORING & BOWLING'),
              const SizedBox(height: 10),
              _metricPanel([
                _TeamMetric(
                  'Runs scored',
                  '${data.runsScored}',
                  Icons.north_east_rounded,
                ),
                _TeamMetric(
                  'Avg per innings',
                  data.averageScored,
                  Icons.show_chart_rounded,
                ),
                _TeamMetric(
                  'Runs conceded',
                  '${data.runsConceded}',
                  Icons.south_east_rounded,
                ),
                _TeamMetric(
                  'Avg conceded',
                  data.averageConceded,
                  Icons.speed_rounded,
                ),
                _TeamMetric(
                  'Bowler-credited wickets',
                  '${data.wicketsTaken}',
                  Icons.sports_handball_outlined,
                ),
                _TeamMetric(
                  'Wickets lost',
                  '${data.wicketsLost}',
                  Icons.logout_rounded,
                ),
              ]),
              const SizedBox(height: 22),
              const _TeamEyebrow('VENUE RECORD'),
              const SizedBox(height: 10),
              _venuePanel(data),
              const SizedBox(height: 22),
              const _TeamEyebrow('RECENT RESULTS'),
              const SizedBox(height: 10),
              if (data.recentMatches.isEmpty)
                _emptyCard(
                  'No match results found for this team in the imported data.',
                )
              else
                ...data.recentMatches.take(8).map(_matchCard),
              const SizedBox(height: 22),
              Row(
                children: [
                  const Expanded(
                    child: _TeamEyebrow('HISTORICAL PLAYER DIRECTORY'),
                  ),
                  Text(
                    '${widget.squad.length} players',
                    style: const TextStyle(color: _teamMuted, fontSize: 10),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (widget.squad.isEmpty)
                _emptyCard(
                  'No squad players are linked in the imported player directory.',
                )
              else ...[
                const Padding(
                  padding: EdgeInsets.only(bottom: 9),
                  child: Text(
                    'Players associated with this team across the imported seasons; this is not a current squad list.',
                    style: TextStyle(color: _teamMuted, fontSize: 10),
                  ),
                ),
                ...widget.squad.map(_squadCard),
              ],
              const SizedBox(height: 12),
              const Text(
                'Source: Cricsheet · historical records in the imported dataset · ODC-By 1.0. Win rate uses matches with a decisive result; ties and no-results are excluded.',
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

  Widget _heroCard(TeamAnalytics data) => Container(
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
    child: Row(
      children: [
        Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            color: const Color(0xFF285177),
            borderRadius: BorderRadius.circular(17),
          ),
          child: const Icon(Icons.shield_rounded, color: _teamLime, size: 28),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.teamName,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                '${data.matches} imported matches · ${data.formatsLabel}',
                style: const TextStyle(color: _teamMuted, fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _statTile(String label, String value, IconData icon) => SizedBox(
    width: 112,
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _teamPanel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _teamLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: _teamLime),
          const SizedBox(height: 9),
          Text(
            value,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 3),
          Text(label, style: const TextStyle(color: _teamMuted, fontSize: 9)),
        ],
      ),
    ),
  );

  Widget _metricPanel(List<_TeamMetric> metrics) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: _teamPanel,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _teamLine),
    ),
    child: Wrap(
      spacing: 6,
      runSpacing: 14,
      children: metrics
          .map(
            (metric) => SizedBox(
              width: 145,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(metric.icon, size: 15, color: _teamLime),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          metric.value,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          metric.label,
                          style: const TextStyle(
                            fontSize: 9,
                            color: _teamMuted,
                          ),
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

  Widget _matchCard(TeamMatchSummary match) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
    decoration: BoxDecoration(
      color: _teamPanel,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: _teamLine),
    ),
    child: Row(
      children: [
        Icon(
          match.result == 'WON'
              ? Icons.check_circle_outline
              : Icons.sports_cricket_rounded,
          color: match.result == 'WON' ? _teamLime : _teamMuted,
          size: 18,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${match.result} · ${match.opponent}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${match.dateLabel}  ·  ${match.format}',
                style: const TextStyle(color: _teamMuted, fontSize: 9),
              ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              match.teamScore,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
            Text(
              'opp ${match.opponentScore}',
              style: const TextStyle(color: _teamMuted, fontSize: 9),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _squadCard(PlayerRecord player) => Container(
    margin: const EdgeInsets.only(bottom: 7),
    decoration: BoxDecoration(
      color: _teamPanel,
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: _teamLine),
    ),
    child: Material(
      color: Colors.transparent,
      child: ListTile(
        dense: true,
        leading: PlayerAvatar(player),
        title: Text(
          player.name,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          [player.role, player.country].whereType<String>().join(' · '),
          style: const TextStyle(fontSize: 9, color: _teamMuted),
        ),
        trailing: const Icon(
          Icons.chevron_right_rounded,
          color: _teamMuted,
          size: 18,
        ),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => PlayerProfileScreen(player: player),
          ),
        ),
      ),
    ),
  );

  Widget _emptyCard(String message) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: _teamPanel,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: _teamLine),
    ),
    child: Text(
      message,
      style: const TextStyle(color: _teamMuted, fontSize: 11),
    ),
  );

  Widget _error(String message) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_rounded, color: _teamMuted, size: 32),
          const SizedBox(height: 12),
          const Text(
            'Could not load team analytics',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 7),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _teamMuted, fontSize: 11),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => setState(() {}),
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ],
      ),
    ),
  );
}

class TeamAnalytics {
  DateTime? latestImportedAt;
  final Set<String> matchIds = {};
  final Set<String> formats = {};
  final List<TeamMatchSummary> recentMatches = [];
  int wins = 0;
  int losses = 0;
  int ties = 0;
  int noResults = 0;
  int runsScored = 0;
  int runsConceded = 0;
  int scoringInnings = 0;
  int concedingInnings = 0;
  int wicketsTaken = 0;
  int wicketsLost = 0;

  int get matches => matchIds.length;
  String get winRate => wins + losses == 0
      ? '—'
      : '${(wins * 100 / (wins + losses)).toStringAsFixed(1)}%';
  String get averageScored => scoringInnings == 0
      ? '—'
      : (runsScored / scoringInnings).toStringAsFixed(1);
  String get averageConceded => concedingInnings == 0
      ? '—'
      : (runsConceded / concedingInnings).toStringAsFixed(1);
  String get formatsLabel => formats.isEmpty
      ? 'No match data'
      : (formats.toList()..sort()).join(' · ');
  List<String> get seasons =>
      recentMatches.map((match) => match.season).toSet().toList()
        ..sort((a, b) => b.compareTo(a));
  List<String> get tournaments =>
      recentMatches.map((match) => match.tournament).toSet().toList()..sort();

  TeamAnalytics filtered({
    required String format,
    required String season,
    required String tournament,
    required DateTimeRange? dateRange,
  }) {
    final result = TeamAnalytics();
    result.latestImportedAt = latestImportedAt;
    for (final match in recentMatches) {
      if (format != 'All formats' && match.format != format) continue;
      if (season != 'All seasons' && match.season != season) continue;
      if (tournament != 'All tournaments' && match.tournament != tournament) {
        continue;
      }
      final date = DateTime.tryParse(match.date ?? '');
      if (dateRange != null) {
        if (date == null) continue;
        final start = DateTime(
          dateRange.start.year,
          dateRange.start.month,
          dateRange.start.day,
        );
        final endExclusive = DateTime(
          dateRange.end.year,
          dateRange.end.month,
          dateRange.end.day + 1,
        );
        if (date.isBefore(start) || !date.isBefore(endExclusive)) continue;
      }
      result.matchIds.add(match.matchId);
      result.recentMatches.add(match);
      result.formats.add(match.format);
      switch (match.result) {
        case 'WON':
          result.wins++;
        case 'LOST':
          result.losses++;
        case 'TIED':
          result.ties++;
        default:
          result.noResults++;
      }
      result.runsScored += match.runsScored;
      result.runsConceded += match.runsConceded;
      result.scoringInnings += match.scoringInnings;
      result.concedingInnings += match.concedingInnings;
      result.wicketsTaken += match.wicketsTaken;
      result.wicketsLost += match.wicketsLost;
    }
    return result;
  }

  void addMatch({
    required String teamName,
    required String matchId,
    required String? matchDate,
    required String? winner,
    required List<String> teams,
    required String? season,
    required String? tournament,
    required Map<String, dynamic> fullData,
  }) {
    if (!matchIds.add(matchId)) return;
    final info = fullData['info'];
    final format = info is Map
        ? info['match_type']?.toString() ?? 'Unknown'
        : 'Unknown';
    final outcome = info is Map && info['outcome'] is Map
        ? info['outcome'] as Map
        : const <dynamic, dynamic>{};
    final outcomeType = outcome['result']?.toString().toLowerCase() ?? '';
    formats.add(format);
    if (winner == teamName) {
      wins++;
    } else if (winner != null && winner.isNotEmpty) {
      losses++;
    } else if (outcomeType.contains('tie') || outcomeType.contains('draw')) {
      ties++;
    } else {
      noResults++;
    }

    var ownRuns = 0;
    var ownWickets = 0;
    var opponentRuns = 0;
    var opponentWickets = 0;
    var scoringInningsForMatch = 0;
    var concedingInningsForMatch = 0;
    final innings = fullData['innings'];
    if (innings is List) {
      for (final item in innings) {
        if (item is! Map<String, dynamic> || item['super_over'] == true) {
          continue;
        }
        final battingTeam = item['team']?.toString();
        final overs = item['overs'];
        if (overs is! List) continue;
        var inningRuns = 0;
        var inningWickets = 0;
        for (final over in overs) {
          if (over is! Map<String, dynamic> || over['deliveries'] is! List) {
            continue;
          }
          for (final delivery in over['deliveries'] as List) {
            if (delivery is! Map<String, dynamic>) continue;
            final runs = delivery['runs'];
            if (runs is Map) {
              inningRuns += (runs['total'] as num?)?.toInt() ?? 0;
            }
            final wickets = delivery['wickets'];
            if (wickets is List) {
              inningWickets += wickets
                  .where(
                    (wicket) =>
                        wicket is! Map || wicket['kind'] != 'retired hurt',
                  )
                  .length;
            }
          }
        }
        if (battingTeam == teamName) {
          scoringInningsForMatch++;
          scoringInnings++;
          runsScored += inningRuns;
          ownRuns += inningRuns;
          ownWickets += inningWickets;
          wicketsLost += inningWickets;
        } else if (teams.contains(battingTeam)) {
          concedingInningsForMatch++;
          concedingInnings++;
          runsConceded += inningRuns;
          opponentRuns += inningRuns;
          opponentWickets += inningWickets;
        }
      }
    }
    // Opponent wickets lost are the team's bowler-credit wickets, excluding
    // dismissals that are not credited to the bowler.
    final matchWicketsTaken = _creditedWickets(fullData, teamName);
    wicketsTaken += matchWicketsTaken;
    recentMatches.add(
      TeamMatchSummary(
        matchId: matchId,
        date: matchDate,
        opponent: teams.where((team) => team != teamName).join(' · '),
        format: format,
        season: season ?? 'Unknown season',
        tournament: tournament ?? 'Unknown tournament',
        venue:
            (info is Map ? info['venue']?.toString() : null) ?? 'Unknown venue',
        result: winner == teamName
            ? 'WON'
            : winner != null
            ? 'LOST'
            : (outcomeType.contains('tie') || outcomeType.contains('draw'))
            ? 'TIED'
            : 'NO RESULT',
        teamScore: '$ownRuns/$ownWickets',
        opponentScore: '$opponentRuns/$opponentWickets',
        runsScored: ownRuns,
        runsConceded: opponentRuns,
        scoringInnings: scoringInningsForMatch,
        concedingInnings: concedingInningsForMatch,
        wicketsTaken: matchWicketsTaken,
        wicketsLost: ownWickets,
      ),
    );
  }

  int _creditedWickets(Map<String, dynamic> fullData, String teamName) {
    final info = fullData['info'];
    final players = info is Map ? info['players'] : null;
    final fieldingNames = <String>{};
    if (players is Map) {
      for (final entry in players.entries) {
        if (entry.key == teamName && entry.value is List) {
          fieldingNames.addAll(
            (entry.value as List).map((name) => name.toString()),
          );
        }
      }
    }
    var total = 0;
    final innings = fullData['innings'];
    if (innings is! List) return total;
    for (final item in innings) {
      if (item is! Map<String, dynamic> || item['team'] == teamName) continue;
      final overs = item['overs'];
      if (overs is! List) continue;
      for (final over in overs) {
        if (over is! Map<String, dynamic> || over['deliveries'] is! List) {
          continue;
        }
        for (final delivery in over['deliveries'] as List) {
          if (delivery is! Map<String, dynamic>) continue;
          final bowler = delivery['bowler']?.toString();
          if (!fieldingNames.contains(bowler)) continue;
          final wickets = delivery['wickets'];
          if (wickets is! List) continue;
          for (final wicket in wickets) {
            if (wicket is! Map) continue;
            final kind = wicket['kind']?.toString().toLowerCase();
            if (!const {
              'run out',
              'retired hurt',
              'retired out',
              'obstructing the field',
            }.contains(kind)) {
              total++;
            }
          }
        }
      }
    }
    return total;
  }
}

class TeamMatchSummary {
  const TeamMatchSummary({
    required this.matchId,
    required this.date,
    required this.opponent,
    required this.format,
    required this.season,
    required this.tournament,
    required this.venue,
    required this.result,
    required this.teamScore,
    required this.opponentScore,
    required this.runsScored,
    required this.runsConceded,
    required this.scoringInnings,
    required this.concedingInnings,
    required this.wicketsTaken,
    required this.wicketsLost,
  });

  final String matchId;
  final String? date;
  final String opponent;
  final String format;
  final String season;
  final String tournament;
  final String venue;
  final String result;
  final String teamScore;
  final String opponentScore;
  final int runsScored;
  final int runsConceded;
  final int scoringInnings;
  final int concedingInnings;
  final int wicketsTaken;
  final int wicketsLost;

  String get dateLabel => date != null && date!.length >= 10
      ? date!.substring(0, 10)
      : 'Date unknown';
}

class _TeamMetric {
  const _TeamMetric(this.label, this.value, this.icon);
  final String label;
  final String value;
  final IconData icon;
}

class _TeamRunTrendPainter extends CustomPainter {
  _TeamRunTrendPainter(
    this.scored,
    this.conceded,
    this.scoredColor,
    this.concededColor,
    this.gridColor,
  );

  final List<double> scored;
  final List<double> conceded;
  final Color scoredColor;
  final Color concededColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 8.0;
    final plotWidth = size.width - inset * 2;
    final plotHeight = size.height - inset * 2;
    final maximum = [
      ...scored,
      ...conceded,
    ].fold<double>(1, (maxValue, value) => maxValue > value ? maxValue : value);
    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var row = 0; row < 4; row++) {
      final y = inset + plotHeight * row / 3;
      canvas.drawLine(Offset(inset, y), Offset(size.width - inset, y), grid);
    }

    void drawSeries(List<double> values, Color color) {
      if (values.isEmpty) return;
      final points = [
        for (var index = 0; index < values.length; index++)
          Offset(
            values.length == 1
                ? size.width / 2
                : inset + plotWidth * index / (values.length - 1),
            size.height - inset - plotHeight * values[index] / maximum,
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
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      for (final point in points) {
        canvas.drawCircle(point, 3, Paint()..color = color);
      }
    }

    drawSeries(scored, scoredColor);
    drawSeries(conceded, concededColor);
  }

  @override
  bool shouldRepaint(covariant _TeamRunTrendPainter old) => true;
}

class _TeamEyebrow extends StatelessWidget {
  const _TeamEyebrow(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Text(
    label,
    style: const TextStyle(
      fontSize: 10,
      fontWeight: FontWeight.w800,
      letterSpacing: 1.2,
      color: _teamMuted,
    ),
  );
}
