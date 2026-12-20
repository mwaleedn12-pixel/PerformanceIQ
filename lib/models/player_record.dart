class PlayerRecord {
  const PlayerRecord({
    this.playerId,
    this.aliases = const [],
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

  // ICC Champions Trophy 2025 media guide, Teams & Players.
  // https://images.icc-cricket.com/image/upload/prd/ckaurwlyy95snl3502m1.pdf
  static const biographies = {
    'ba607b88': ('5 Nov 1988', 'Right-hand bat', 'Right-arm medium', 'Batter'),
    '8a75e999': ('15 Oct 1994', 'Right-hand bat', 'Off spin', 'Batter'),
    '45a7e761': (
      '6 Apr 2000',
      'Left-hand bat',
      'Left-arm fast-medium',
      'Bowler',
    ),
    '740742ef': ('30 Apr 1987', 'Right-hand bat', 'Off spin', 'Batter'),
  };
  String? get birthDate => biographies[playerId]?.$1;
  final String? playerId;
  final List<String> aliases;
  String matchName(Map info) {
    final ids = info['registry']?['people'];
    if (playerId == null || ids is! Map) return name;
    return ids.keys.where((k) => ids[k] == playerId).firstOrNull?.toString() ??
        '';
  }

  String get key => playerId ?? name;
  static final separators = RegExp(r"[.\s’'_-]+");
  static String normalize(String s) =>
      s.toLowerCase().replaceAll(separators, '');
  static final _keys = Expando<String>();
  String get searchKey => _keys[this] ??= buildSearchKey();
  String buildSearchKey() {
    final values = <String>{};
    for (final v in [
      name,
      ...aliases,
      if (playerId == '45a7e761') 'Shaheen Afridi',
      if (playerId == '30a45b23') 'Steven Smith',
      country,
      role,
      battingStyle,
      bowlingStyle,
      ...teams,
    ].whereType<String>()) {
      final parts = v.split(' ').where((v) => v.isNotEmpty).toList();
      values.add(normalize(v));
      if (parts.length > 1) {
        values.add(normalize(parts.first[0] + parts.last));
        values.add(normalize(parts.map((part) => part[0]).join()));
      }
    }
    return values.join('|');
  }

  bool matches(String query) => searchKey.contains(normalize(query));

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
    final bio = biographies[row['player_id']];
    final firstYear = row['first_year'] as int?;
    final lastYear = row['last_year'] as int?;
    final teams = List<String>.from(row['teams'] ?? const <String>[]);
    return PlayerRecord(
      aliases: List<String>.from(row['aliases'] ?? []),
      playerId: row['player_id']?.toString(),
      name: row['name'] as String? ?? 'Unknown player',
      country: row['country'] as String?,
      role: row['role'] as String? ?? bio?.$4,
      battingStyle: row['batting_style'] as String? ?? bio?.$2,
      bowlingStyle: row['bowling_style'] as String? ?? bio?.$3,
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
