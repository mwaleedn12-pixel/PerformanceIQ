class MatchRecord {
  const MatchRecord({
    this.lineups = const [],
    this.importedAt,
    required this.matchId,
    required this.matchDate,
    required this.matchType,
    required this.teams,
    required this.season,
    required this.venue,
    required this.winner,
    required this.eventName,
  });

  final List<String> lineups;
  final String? importedAt;
  final int matchId;
  final String? matchDate;
  final String? matchType;
  final List<String> teams;
  final String? season;
  final String? venue;
  final String? winner;
  final String? eventName;

  factory MatchRecord.fromSupabase(Map<String, dynamic> row) => MatchRecord(
    lineups: List<String>.from(row['lineups'] ?? const []),
    importedAt: row['imported_at'] as String?,
    matchId: (row['match_id'] as num).toInt(),
    matchDate: row['match_date'] as String?,
    matchType: row['match_type'] as String?,
    teams: List<String>.from(row['teams'] ?? const <String>[]),
    season: row['season'] as String?,
    venue: row['venue'] as String?,
    winner: row['winner'] as String?,
    eventName: row['event_name'] as String?,
  );
}
