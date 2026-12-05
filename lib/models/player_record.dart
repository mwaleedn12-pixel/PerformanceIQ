class PlayerRecord {
  const PlayerRecord({
    this.playerId,
    required this.name,
    required this.country,
    required this.role,
    required this.battingStyle,
    required this.bowlingStyle,
    required this.team,
    this.teams = const [],
    required this.formats,
    required this.period,
    this.firstYear,
    this.lastYear,
    this.matchCount,
  });

  final String? playerId;
  final String name;
  final String? country;
  final String? role;
  final String? battingStyle;
  final String? bowlingStyle;
  final String team;
  final List<String> teams;
  final List<String> formats;
  final String period;
  final int? firstYear;
  final int? lastYear;
  final int? matchCount;

  factory PlayerRecord.fromSupabase(Map<String, dynamic> row) {
    final firstYear = row['first_year'] as int?;
    final lastYear = row['last_year'] as int?;
    final teams = List<String>.from(row['teams'] ?? const <String>[]);
    return PlayerRecord(
      playerId: row['player_id']?.toString(),
      name: row['name'] as String? ?? 'Unknown player',
      country: row['country'] as String?,
      role: row['role'] as String?,
      battingStyle: row['batting_style'] as String?,
      bowlingStyle: row['bowling_style'] as String?,
      team: teams.join(', '),
      teams: teams,
      formats: List<String>.from(row['formats'] ?? const <String>[]),
      period: firstYear == null
          ? 'Unknown'
          : '$firstYear–${lastYear ?? firstYear}',
      firstYear: firstYear,
      lastYear: lastYear,
      matchCount: row['match_count'] as int?,
    );
  }

  String get initials => name
      .split(' ')
      .take(2)
      .map((part) => part.isEmpty ? '' : part[0])
      .join()
      .toUpperCase();
}
