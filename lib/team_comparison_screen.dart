import 'dart:math' as math;

import 'features/lab.dart';
import 'package:flutter/material.dart';

import 'match_detail_screen.dart';
import 'models/match_record.dart';
import 'team_profile_screen.dart'
    show TeamAnalytics, TeamMatchSummary, loadTeamAnalytics;

const _teamCompareLime = Color(0xFF00D4FF);
const _teamCompareBlue = Color(0xFF65C9D5);

const _teamCompareMuted = Color(0xFF94A3B8);

class TeamComparisonScreen extends StatefulWidget {
  const TeamComparisonScreen({
    super.key,
    required this.teams,
    required this.firstTeam,
    required this.secondTeam,
  });

  final List<String> teams;
  final String firstTeam;
  final String secondTeam;

  @override
  State<TeamComparisonScreen> createState() => _TeamComparisonScreenState();
}

class _TeamComparisonScreenState extends State<TeamComparisonScreen> {
  late String _first;
  late String _second;
  late Future<List<TeamAnalytics>> _analyticsFuture;
  String _format = 'All formats';
  String _season = 'All seasons';
  String _tournament = 'All tournaments';
  DateTimeRange? _dateRange;

  @override
  void initState() {
    super.initState();
    _first = widget.firstTeam;
    _second = widget.secondTeam;
    _analyticsFuture = _loadBoth();
  }

  Future<List<TeamAnalytics>> _loadBoth() =>
      Future.wait([_loadTeam(_first), _loadTeam(_second)]);

  Future<TeamAnalytics> _loadTeam(String teamName) =>
      loadTeamAnalytics(teamName);

  Future<void> _chooseTeam({required bool first}) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (context) => _TeamPickerSheet(
        teams: widget.teams,
        excluded: first ? _second : _first,
      ),
    );
    if (selected == null || !mounted) return;
    setState(() {
      if (first) {
        _first = selected;
      } else {
        _second = selected;
      }
      _resetFilters();
      _analyticsFuture = _loadBoth();
    });
  }

  void _resetFilters() {
    _format = 'All formats';
    _season = 'All seasons';
    _tournament = 'All tournaments';
    _dateRange = null;
  }

  Future<void> _chooseDateRange() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
      initialDateRange: _dateRange,
      helpText: 'Filter both teams by match date',
    );
    if (range != null && mounted) setState(() => _dateRange = range);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      title: const Text('Team comparison', style: TextStyle(fontSize: 15)),
    ),
    body: SafeArea(
      child: FutureBuilder<List<TeamAnalytics>>(
        future: _analyticsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: _teamCompareLime),
            );
          }
          if (snapshot.hasError) return _errorState(snapshot.error.toString());
          final loaded = snapshot.data ?? [TeamAnalytics(), TeamAnalytics()];
          final firstAll = loaded[0];
          final secondAll = loaded[1];
          final formats = _commonOptions(
            firstAll.formats,
            secondAll.formats,
            'All formats',
          );
          final seasons = _commonOptions(
            firstAll.seasons,
            secondAll.seasons,
            'All seasons',
          );
          final tournaments = _commonOptions(
            firstAll.tournaments,
            secondAll.tournaments,
            'All tournaments',
          );
          final format = formats.contains(_format) ? _format : 'All formats';
          final season = seasons.contains(_season) ? _season : 'All seasons';
          final tournament = tournaments.contains(_tournament)
              ? _tournament
              : 'All tournaments';
          final a = firstAll.filtered(
            format: format,
            season: season,
            tournament: tournament,
            dateRange: _dateRange,
          );
          final b = secondAll.filtered(
            format: format,
            season: season,
            tournament: tournament,
            dateRange: _dateRange,
          );
          final headToHead = a.recentMatches
              .where((match) => match.opponent.split(' · ').contains(_second))
              .toList();
          final aWins = headToHead
              .where((match) => match.result == 'WON')
              .length;
          final bWins = headToHead
              .where((match) => match.result == 'LOST')
              .length;
          final ties = headToHead
              .where((match) => match.result == 'TIED')
              .length;
          final noResults = headToHead
              .where((match) => match.result == 'NO RESULT')
              .length;
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
            children: [
              TextButton.icon(
                onPressed: () => showReport(
                  context,
                  'Cricsheet • $_first vs $_second • $format / $season / $tournament • ${_dateRange ?? "all dates"}\nHead to head: $aWins – $bWins • $ties tied • $noResults no result',
                ),
                icon: const Icon(Icons.bookmark_add),
                label: const Text('Save comparison'),
              ),
              const Text(
                'Team vs team',
                style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 5),
              const Text(
                'Compare match record, scoring, bowling and recent form across matching filters.',
                style: TextStyle(color: _teamCompareMuted, fontSize: 12),
              ),
              const SizedBox(height: 17),
              Row(
                children: [
                  Expanded(child: _teamCard(_first, first: true)),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 7),
                    child: Text(
                      'VS',
                      style: TextStyle(
                        color: _teamCompareMuted,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Expanded(child: _teamCard(_second, first: false)),
                ],
              ),
              const SizedBox(height: 12),
              _filters(formats, seasons, tournaments),
              const SizedBox(height: 14),
              _summaryCard(format, season, tournament, a, b),
              const SizedBox(height: 13),
              _TeamCompareRadar(first: a, second: b),
              const SizedBox(height: 13),
              _metricRow(
                'Win rate',
                _percent(a.wins, a.losses),
                _percent(b.wins, b.losses),
                _percentValue(a.wins, a.losses),
                _percentValue(b.wins, b.losses),
              ),
              _metricRow(
                'Matches played',
                '${a.matches}',
                '${b.matches}',
                a.matches.toDouble(),
                b.matches.toDouble(),
              ),
              _metricRow(
                'Average runs scored',
                a.averageScored,
                b.averageScored,
                _number(a.averageScored),
                _number(b.averageScored),
              ),
              _metricRow(
                'Runs conceded per innings',
                a.averageConceded,
                b.averageConceded,
                _number(a.averageConceded),
                _number(b.averageConceded),
                lowerIsBetter: true,
              ),
              _metricRow(
                'Bowler-credited wickets',
                '${a.wicketsTaken}',
                '${b.wicketsTaken}',
                a.wicketsTaken.toDouble(),
                b.wicketsTaken.toDouble(),
              ),
              _metricRow(
                'Wickets lost',
                '${a.wicketsLost}',
                '${b.wicketsLost}',
                a.wicketsLost.toDouble(),
                b.wicketsLost.toDouble(),
                lowerIsBetter: true,
              ),
              const SizedBox(height: 9),
              _headToHeadCard(headToHead, aWins, bWins, ties, noResults),
              const SizedBox(height: 17),
              _recentForm(
                '$_first · LAST 5',
                a.recentMatches.take(5).toList(),
                _teamCompareLime,
              ),
              const SizedBox(height: 11),
              _recentForm(
                '$_second · LAST 5',
                b.recentMatches.take(5).toList(),
                _teamCompareBlue,
              ),
              const SizedBox(height: 14),
              const Text(
                'Recent form uses the latest five matches available under the selected filters. Ties and no-results are shown separately from win rate. Historical comparisons do not adjust for opponent strength or playing conditions.',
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

  List<String> _commonOptions(
    Iterable<String> a,
    Iterable<String> b,
    String all,
  ) {
    final common = a.toSet().intersection(b.toSet()).toList()..sort();
    return [all, ...common];
  }

  Widget _teamCard(String team, {required bool first}) => InkWell(
    borderRadius: BorderRadius.circular(15),
    onTap: () => _chooseTeam(first: first),
    child: Container(
      height: 105,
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
          Icon(
            Icons.shield_outlined,
            size: 22,
            color: first ? _teamCompareLime : _teamCompareBlue,
          ),
          const Spacer(),
          Text(
            team,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 3),
          Text(
            'Tap to change team',
            style: TextStyle(
              fontSize: 9,
              color: first ? _teamCompareLime : _teamCompareBlue,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _filters(
    List<String> formats,
    List<String> seasons,
    List<String> tournaments,
  ) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFF263956)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'SHARED FILTERS',
                style: TextStyle(
                  color: _teamCompareMuted,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .8,
                ),
              ),
            ),
            TextButton(
              onPressed: () => setState(_resetFilters),
              child: const Text('Reset', style: TextStyle(fontSize: 10)),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: _dropdown(
                'Format',
                _safeValue(_format, formats),
                formats,
                (value) => setState(() => _format = value),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _dropdown(
                'Season',
                _safeValue(_season, seasons),
                seasons,
                (value) => setState(() => _season = value),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _dropdown(
                'Tournament',
                _safeValue(_tournament, tournaments),
                tournaments,
                (value) => setState(() => _tournament = value),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _chooseDateRange,
                icon: const Icon(Icons.date_range_rounded, size: 14),
                label: Text(
                  _dateRange == null
                      ? 'All dates'
                      : '${_dateRange!.start.year}–${_dateRange!.end.year}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10),
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  );

  String _safeValue(String current, List<String> options) =>
      options.contains(current) ? current : options.first;

  Widget _dropdown(
    String label,
    String value,
    List<String> options,
    ValueChanged<String> onChanged,
  ) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: const Color(0xFF263956)),
    ),
    child: DropdownButton<String>(
      value: value,
      isExpanded: true,
      underline: const SizedBox.shrink(),
      dropdownColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      style: const TextStyle(color: Color(0xFFDAE6FF), fontSize: 10),
      items: options
          .map(
            (option) => DropdownMenuItem(
              value: option,
              child: Text(
                '$label: $option',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          )
          .toList(),
      onChanged: (next) {
        if (next != null) onChanged(next);
      },
    ),
  );

  Widget _summaryCard(
    String format,
    String season,
    String tournament,
    TeamAnalytics a,
    TeamAnalytics b,
  ) => Container(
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
            Icon(Icons.insights_outlined, size: 14, color: _teamCompareLime),
            SizedBox(width: 6),
            Text(
              'SAME COMPARISON SCOPE',
              style: TextStyle(
                color: _teamCompareLime,
                fontSize: 9,
                fontWeight: FontWeight.w800,
                letterSpacing: .8,
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        Text(
          '$format · $season · $tournament',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          '${a.matches} vs ${b.matches} matches · ${a.formatsLabel} / ${b.formatsLabel}',
          style: const TextStyle(color: _teamCompareMuted, fontSize: 9),
        ),
      ],
    ),
  );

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
    double bar(double value) {
      if (maximum <= 0) return 0;
      return lowerIsBetter
          ? (value <= 0 ? 0 : (minimum / value).clamp(0.0, 1.0))
          : (value / maximum).clamp(0.0, 1.0);
    }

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
              color: _teamCompareMuted,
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
                    color: _teamCompareLime,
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
                    color: _teamCompareBlue,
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
                  value: bar(first),
                  minHeight: 4,
                  color: _teamCompareLime,
                  backgroundColor: const Color(0xFF263956),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: LinearProgressIndicator(
                  value: bar(second),
                  minHeight: 4,
                  color: _teamCompareBlue,
                  backgroundColor: const Color(0xFF263956),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _headToHeadCard(
    List<TeamMatchSummary> matches,
    int aWins,
    int bWins,
    int ties,
    int noResults,
  ) => Container(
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
            Icon(
              Icons.compare_arrows_rounded,
              size: 16,
              color: _teamCompareLime,
            ),
            SizedBox(width: 7),
            Text(
              'HEAD-TO-HEAD',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: .8,
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        Text(
          '${matches.length} meetings  ·  $_first $aWins wins  ·  $_second $bWins wins  ·  $ties ties  ·  $noResults no-results',
          style: const TextStyle(fontSize: 11, color: _teamCompareMuted),
        ),
        if (matches.isEmpty) ...[
          const SizedBox(height: 5),
          const Text(
            'No direct meetings found under these filters.',
            style: TextStyle(fontSize: 9, color: Color(0xFF94A3B8)),
          ),
        ] else ...[
          const SizedBox(height: 10),
          ...matches.take(12).map(_headToHeadMatchRow),
          if (matches.length > 12)
            Text(
              'Showing 12 of ${matches.length} meetings.',
              style: const TextStyle(fontSize: 9, color: Color(0xFF94A3B8)),
            ),
        ],
      ],
    ),
  );

  Widget _headToHeadMatchRow(TeamMatchSummary match) {
    final won = match.result == 'WON';
    final lost = match.result == 'LOST';
    final winner = won
        ? _first
        : lost
        ? _second
        : null;
    final matchRecord = MatchRecord(
      matchId: int.tryParse(match.matchId) ?? 0,
      matchDate: match.date,
      matchType: match.format,
      teams: [_first, _second],
      season: match.season,
      venue: null,
      winner: winner,
      eventName: match.tournament,
    );
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MatchDetailScreen(match: matchRecord),
        ),
      ),
      child: Container(
        margin: const EdgeInsets.only(top: 7),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: const Color(0xFF131C30),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 26,
              child: Text(
                won
                    ? 'W'
                    : lost
                    ? 'L'
                    : match.result == 'TIED'
                    ? 'T'
                    : 'NR',
                style: TextStyle(
                  color: won
                      ? _teamCompareLime
                      : lost
                      ? _teamCompareBlue
                      : _teamCompareMuted,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${match.teamScore}  ·  ${match.opponentScore}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${match.dateLabel}  ·  ${match.format}  ·  ${match.tournament}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 9,
                      color: _teamCompareMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.chevron_right_rounded,
              size: 15,
              color: Color(0xFF94A3B8),
            ),
          ],
        ),
      ),
    );
  }

  Widget _recentForm(
    String title,
    List<TeamMatchSummary> matches,
    Color color,
  ) => Container(
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: const Color(0xFF263956)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w800,
            color: color,
            letterSpacing: .7,
          ),
        ),
        const SizedBox(height: 9),
        if (matches.isEmpty)
          const Text(
            'No matches in this sample.',
            style: TextStyle(fontSize: 10, color: _teamCompareMuted),
          )
        else
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: matches.map((match) {
              final letter = switch (match.result) {
                'WON' => 'W',
                'LOST' => 'L',
                'TIED' => 'T',
                _ => 'NR',
              };
              return Tooltip(
                message: '$letter vs ${match.opponent} · ${match.dateLabel}',
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: color.withValues(alpha: .35)),
                  ),
                  child: Text(
                    letter,
                    style: TextStyle(
                      color: color,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
      ],
    ),
  );

  String _percent(int wins, int losses) => wins + losses == 0
      ? '—'
      : '${(wins * 100 / (wins + losses)).toStringAsFixed(1)}%';
  double _percentValue(int wins, int losses) =>
      wins + losses == 0 ? 0 : wins * 100 / (wins + losses);
  double _number(String value) => double.tryParse(value) ?? 0;

  Widget _errorState(String error) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.compare_arrows_rounded,
            color: _teamCompareLime,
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
            style: const TextStyle(color: _teamCompareMuted, fontSize: 11),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => setState(() => _analyticsFuture = _loadBoth()),
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ],
      ),
    ),
  );
}

class _TeamCompareRadar extends StatelessWidget {
  const _TeamCompareRadar({required this.first, required this.second});
  final TeamAnalytics first, second;

  List<double> values(TeamAnalytics team) {
    final matchCount = team.wins + team.losses;
    final winRate = matchCount == 0 ? 0.0 : team.wins * 100 / matchCount;
    final averageScored = double.tryParse(team.averageScored) ?? 0;
    final averageConceded = double.tryParse(team.averageConceded) ?? 0;
    final wicketsTakenPerMatch = team.matches == 0
        ? 0.0
        : team.wicketsTaken / team.matches;
    final wicketsLostPerMatch = team.matches == 0
        ? 0.0
        : team.wicketsLost / team.matches;
    return [
      (winRate / 100).clamp(0.0, 1.0).toDouble(),
      (averageScored / 200).clamp(0.0, 1.0).toDouble(),
      (wicketsTakenPerMatch / 2).clamp(0.0, 1.0).toDouble(),
      (1 - averageConceded / 200).clamp(0.0, 1.0).toDouble(),
      (1 - wicketsLostPerMatch / 10).clamp(0.0, 1.0).toDouble(),
    ];
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Normalised team profile',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 5),
          SizedBox(
            height: 205,
            child: CustomPaint(
              painter: _TeamRadarPainter(
                values(first),
                values(second),
                Theme.of(context).colorScheme.primary,
                Theme.of(context).colorScheme.tertiary,
                Theme.of(context).colorScheme.outlineVariant,
                Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              child: const SizedBox.expand(),
            ),
          ),
          Text(
            'Scale caps: win rate 100%, average runs 200, wickets/match 2; lower runs conceded and wickets lost score higher.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
  );
}

class _TeamRadarPainter extends CustomPainter {
  _TeamRadarPainter(
    this.first,
    this.second,
    this.firstColor,
    this.secondColor,
    this.grid,
    this.label,
  );
  final List<double> first, second;
  final Color firstColor, secondColor, grid, label;
  static const axes = [
    'Win rate',
    'Runs scored',
    'Wickets',
    'Runs conceded',
    'Wickets lost',
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.height * .33;
    Offset point(int index, double value) {
      final angle = -math.pi / 2 + 2 * math.pi * index / axes.length;
      return center + Offset(math.cos(angle), math.sin(angle)) * radius * value;
    }

    final gridPaint = Paint()
      ..color = grid
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final scale in [.33, .66, 1.0]) {
      final path = Path();
      for (var i = 0; i < axes.length; i++) {
        final angle = -math.pi / 2 + 2 * math.pi * i / axes.length;
        final p =
            center + Offset(math.cos(angle), math.sin(angle)) * radius * scale;
        if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      path.close();
      canvas.drawPath(path, gridPaint);
    }
    for (var i = 0; i < axes.length; i++) {
      final edge = point(i, 1);
      canvas.drawLine(center, edge, gridPaint);
      final angle = -math.pi / 2 + 2 * math.pi * i / axes.length;
      final at =
          center + Offset(math.cos(angle), math.sin(angle)) * (radius + 19);
      final text = TextPainter(
        text: TextSpan(
          text: axes[i],
          style: TextStyle(color: label, fontSize: 8),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 74);
      text.paint(
        canvas,
        Offset(at.dx - text.width / 2, at.dy - text.height / 2),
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
  bool shouldRepaint(covariant _TeamRadarPainter old) =>
      old.first != first ||
      old.second != second ||
      old.firstColor != firstColor ||
      old.secondColor != secondColor;
}

class _TeamPickerSheet extends StatefulWidget {
  const _TeamPickerSheet({required this.teams, required this.excluded});
  final List<String> teams;
  final String excluded;

  @override
  State<_TeamPickerSheet> createState() => _TeamPickerSheetState();
}

class _TeamPickerSheetState extends State<_TeamPickerSheet> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final teams = widget.teams
        .where(
          (team) =>
              team != widget.excluded &&
              (query.isEmpty || team.toLowerCase().contains(query)),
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
                      'Choose a team',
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
                  hintText: 'Search teams',
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                itemCount: teams.length,
                itemBuilder: (context, index) => ListTile(
                  leading: const Icon(
                    Icons.shield_outlined,
                    color: _teamCompareLime,
                  ),
                  title: Text(
                    teams[index],
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onTap: () => Navigator.pop(context, teams[index]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
