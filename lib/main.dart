import 'package:flutter/foundation.dart' show kIsWeb;
import 'core/local.dart';
import 'features/curator.dart';
import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/account.dart';
import 'core/design.dart';
import 'features/showcase.dart';
import 'features/lab.dart';
import 'features/scouting.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'core/archive.dart' as http;

import 'core/supabase_config.dart';
import 'team_profile_screen.dart';
import 'models/player_record.dart';
import 'models/match_record.dart';
import 'player_profile_screen.dart';
import 'player_comparison_screen.dart';
import 'team_comparison_screen.dart';
import 'match_detail_screen.dart';

bool supabaseAvailable = false;
StreamSubscription<AuthState>? launchListener;
bool pendingReset = false;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await SupabaseConfig.restore();
  } catch (_) {
    debugPrint(
      'Cloud initialization failed. Guest browsing remains available.',
    );
  }
  supabaseAvailable = SupabaseConfig.isConfigured;
  if (supabaseAvailable) {
    launchListener = db!.auth.onAuthStateChange.listen((s) {
      if (s.event == AuthChangeEvent.passwordRecovery) pendingReset = true;
    }, onError: (_) {});
  }
  runApp(const PerformanceIqApp());
}

class PerformanceIqApp extends StatelessWidget {
  const PerformanceIqApp({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: light,
    builder: (_, day, child) => MaterialApp(
      title: 'PerformanceIQ',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(day),
      home: const Launch(AuthScreen()),
    ),
  );
}

enum AuthMode { signIn, createAccount, recover }

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _playerSearchController = TextEditingController();
  AuthMode _mode = AuthMode.signIn;
  bool _obscurePassword = true;
  bool _busy = false;
  bool _signedIn = false;
  int _selectedSection = 0;
  bool _showTeams = false;
  bool _showMatches = false;
  bool _showHistory = false;
  String _historySeason = 'All seasons';
  String _historyEvent = 'All tournaments';
  String _playerCountry = 'All countries';
  String _playerRole = 'All roles';
  String _battingStyle = 'Any batting style';
  String _bowlingStyle = 'Any bowling style';
  String _playerTeam = 'All teams';
  String _playerFormat = 'All formats';
  String _playerPeriod = 'All time';
  bool _weeklyDigest = false;
  String coverage = 'Loading Cricsheet…';
  List<String> events = [], leaders = [];
  bool _loadingPlayers = false;
  String? _playerLoadError;
  List<PlayerRecord>? _remotePlayers;
  List<MatchRecord>? _remoteMatches;
  List<MatchRecord>? _directoryMatches;
  bool _loadingMatches = false;
  String? _matchLoadError;
  List<PlayerRecord> get _directoryPlayers => _remotePlayers ?? const [];
  String _preferredFormat = 'T20';
  final _favoritePlayers = <String>{}, _favoriteTeams = <String>{};

  @override
  void dispose() {
    debounce?.cancel();
    sub?.cancel();
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _playerSearchController.dispose();
    super.dispose();
  }

  String get _title => switch (_mode) {
    AuthMode.signIn => 'Welcome back.',
    AuthMode.createAccount => 'Build your edge.',
    AuthMode.recover => 'Back in the game.',
  };

  String get _subtitle => switch (_mode) {
    AuthMode.signIn => 'Sign in to your cricket intelligence hub.',
    AuthMode.createAccount => 'Create an account to make every number count.',
    AuthMode.recover => 'We’ll send a recovery link to your email.',
  };

  String get _buttonLabel => switch (_mode) {
    AuthMode.signIn => 'Sign in',
    AuthMode.createAccount => 'Create account',
    AuthMode.recover => 'Send recovery link',
  };

  StreamSubscription<AuthState>? sub;
  int limit = 30;
  Timer? debounce;
  void search(String s) {
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => limit = 30);
    });
  }

  void remember(String s) {
    if (s.trim().isEmpty || !ready) return;
    setState(
      () => account.data['search'] = {
        s.trim(),
        ...List<String>.from(account.data['search'] ?? []),
      }.take(6).toList(),
    );
    persist();
  }

  Widget history() => Wrap(
    spacing: 4,
    children: [
      for (final s in account.data['search'] ?? [])
        ActionChip(
          label: Text(s),
          onPressed: () => setState(() => _playerSearchController.text = s),
        ),
      if ((account.data['search'] ?? []).isNotEmpty)
        TextButton(
          onPressed: () {
            setState(() => account.data.remove('search'));
            persist();
          },
          child: const Text('Clear history'),
        ),
    ],
  );

  bool resetting = false;
  bool ready = false;
  DateTime? fetched;
  @override
  void initState() {
    super.initState();
    resetting = pendingReset;
    pendingReset = false;
    launchListener?.cancel();
    watchAuth();
  }

  void watchAuth() {
    sub = db?.auth.onAuthStateChange.listen((event) {
      if (!mounted) return;
      if (event.event == AuthChangeEvent.passwordRecovery) {
        setState(() => resetting = true);
      }
      if (event.session != null &&
          (!_signedIn || account.id != event.session!.user.id)) {
        enter();
      }
      if (event.event == AuthChangeEvent.signedOut && mounted) {
        clearSession();
      }
    }, onError: (_) => notice('Session unavailable. Sign in again.'));
    if (db?.auth.currentSession != null) enter();
  }

  Future<void> configureCloud() async {
    String value = '';
    final key = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Connect Supabase'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(Uri.parse(SupabaseConfig.url).host),
              const SizedBox(height: 14),
              TextField(
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(
                  labelText: 'Publishable key',
                  hintText: 'sb_publishable_…',
                ),
                onChanged: (s) => value = s.trim(),
              ),
              const Text(
                'Use only the public client key. It will be saved on this device.',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, value),
            child: const Text('Connect'),
          ),
        ],
      ),
    );
    if (key == null || !mounted) return;
    if (!SupabaseConfig.publicKey(key)) {
      notice('Enter the project publishable key. Secret keys are rejected.');
      return;
    }
    setState(() => _busy = true);
    try {
      await SupabaseConfig.connect(key);
      if (!mounted) return;
      setState(() => supabaseAvailable = true);
      watchAuth();
      notice('Supabase connected. Sign in to sync your profile.');
    } catch (_) {
      if (mounted) {
        notice(
          'Connection failed. Check the project key and internet connection.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  bool checkingCloud = false;
  String? syncStatus;
  Future<void> verifySync() async {
    final owner = account;
    setState(() {
      checkingCloud = true;
      syncStatus = null;
    });
    try {
      if (!owner.loaded || owner.id == null) {
        throw StateError('Profile unavailable');
      }
      await owner.save();
      await owner.checkRemote();
      if (mounted && owner == account) {
        setState(
          () => syncStatus = 'Verified · saved and read back from Supabase',
        );
      }
    } catch (_) {
      if (mounted && owner == account) {
        setState(
          () => syncStatus =
              'Could not verify. Check the connection and profile permissions.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => checkingCloud = false);
      }
    }
  }

  void clearSession() {
    Navigator.of(context).popUntil((r) => r.isFirst);
    debounce?.cancel();
    account = Account(null);
    _nameController.clear();
    _emailController.clear();
    _passwordController.clear();
    _playerSearchController.clear();
    setState(() {
      _signedIn = false;
      _selectedSection = 0;
      ready = false;
      resetting = false;
      _mode = AuthMode.signIn;
      _favoritePlayers.clear();
      _favoriteTeams.clear();
    });
  }

  void notice(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> enter() async {
    final user = db?.auth.currentUser;
    final current = account = Account(user?.id);
    syncStatus = null;
    _passwordController.clear();
    _emailController.text = user?.email ?? '';
    _nameController.text = user?.userMetadata?['full_name'] ?? '';
    setState(() {
      _signedIn = true;
      ready = false;
    });
    PlayerImageService.load();
    _loadCricketData();
    try {
      await current.load();
      if (!mounted || account != current) return;
      final d = current.data;
      setState(() {
        _nameController.text = d['name'] ?? _nameController.text;
        _favoritePlayers
          ..clear()
          ..addAll(List<String>.from(d['players'] ?? []));
        _favoriteTeams
          ..clear()
          ..addAll(List<String>.from(d['teams'] ?? []));
        _preferredFormat = d['format'] ?? 'T20';
        _weeklyDigest = d['digest'] ?? false;
        ready = true;
        migrateFavorites();
      });
    } catch (_) {
      notice('Profile unavailable. Check the migration and connection.');
    }
  }

  void migrateFavorites() {
    if (!ready || _remotePlayers == null) return;
    for (final old in _favoritePlayers.toList()) {
      final hits = _directoryPlayers
          .where((p) => p.name == old || p.aliases.contains(old))
          .toList();
      if (hits.length == 1) {
        _favoritePlayers.remove(old);
        _favoritePlayers.add(hits.single.key);
      }
    }
  }

  Future<void> persist() async {
    if (!ready) return;
    account.data.addAll({
      'name': _nameController.text,
      'players': _favoritePlayers.toList(),
      'teams': _favoriteTeams.toList(),
      'format': _preferredFormat,
      'digest': _weeklyDigest,
    });
    try {
      await account.save();
    } catch (_) {
      notice('Could not save changes. Retry from Profile.');
    }
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    final auth = db?.auth;
    if (auth == null) {
      notice('Supabase publishable key required. Guest browsing is available.');
      return;
    }
    setState(() => _busy = true);
    final email = _emailController.text.trim(),
        password = _passwordController.text;
    final redirect = kIsWeb
        ? Uri.base.resolve('.').toString()
        : 'performanceiq://auth';
    try {
      if (_mode == AuthMode.recover) {
        await auth.resetPasswordForEmail(email, redirectTo: redirect);
        notice('Check your email for a recovery link.');
      } else if (_mode == AuthMode.createAccount) {
        final res = await auth.signUp(
          email: email,
          password: password,
          emailRedirectTo: redirect,
          data: {'full_name': _nameController.text.trim()},
        );
        if (res.session == null) {
          notice('Check your email to verify the account.');
        }
      } else {
        await auth.signInWithPassword(email: email, password: password);
      }
    } on AuthException catch (e) {
      notice(e.message);
    } catch (_) {
      notice('Check your connection and try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadCricketData() async {
    setState(() {
      _loadingPlayers = true;
      _playerLoadError = null;
    });
    try {
      if (!SupabaseConfig.remoteArchive) {
        final data = await league();
        if (!mounted) return;
        final c = data['coverage'];
        final matches = (data['matches'] as List)
            .cast<Map<String, dynamic>>()
            .map(MatchRecord.fromSupabase)
            .toList();
        final ranks = [...data['ranks']]
          ..sort((a, b) => b['runs'].compareTo(a['runs']));
        setState(() {
          _remotePlayers = (data['players'] as List)
              .cast<Map<String, dynamic>>()
              .map(PlayerRecord.fromSupabase)
              .toList();
          migrateFavorites();
          final names = {for (final p in _remotePlayers!) p.key: p.name};
          for (final (index, match) in matches.indexed) {
            match.lineups.addAll(
              (data['matches'][index]['ids'] as List).map(
                (id) => names[id] ?? '',
              ),
            );
          }
          _directoryMatches = matches;
          _remoteMatches = matches
              .where((m) => m.winner != null)
              .take(6)
              .toList();
          coverage =
              "Available matches · ${c['matches']} · ${c['start']} – ${c['end']} · Cricsheet";
          events = List<String>.from(c['events'].keys)
            ..sort(
              (a, b) =>
                  (c['events'][b] as int).compareTo(c['events'][a] as int),
            );
          leaders = ranks
              .take(3)
              .map<String>((r) => r['player_id'] as String)
              .toList();
          _loadingPlayers = false;
          fetched = DateTime.now();
        });
        return;
      }
      final rows = <Map<String, dynamic>>[];
      var start = 0;
      while (true) {
        final uri = Uri.parse('${SupabaseConfig.url}/rest/v1/cricket_players')
            .replace(
              queryParameters: {
                'select':
                    'player_id,name,teams,formats,first_year,last_year,match_count,country,role,batting_style,bowling_style',
                'order': 'name.asc',
                'limit': '1000',
                'offset': '$start',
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
            'Cricsheet player request returned ${response.statusCode}.',
          );
        }
        final page = jsonDecode(response.body) as List<dynamic>;
        rows.addAll(page.cast<Map<String, dynamic>>());
        if (page.length < 1000) break;
        start += 1000;
      }
      final matchResponse = await http.get(
        Uri.parse('${SupabaseConfig.url}/rest/v1/cricket_matches').replace(
          queryParameters: {
            'select':
                'match_id,match_date,match_type,teams,season,venue,winner,event_name',
            'order': 'match_date.desc,match_id.desc',
            'limit': '6',
          },
        ),
        headers: {
          'apikey': SupabaseConfig.publishableKey,
          'Accept': 'application/json',
        },
      );
      if (matchResponse.statusCode != 200) {
        throw StateError(
          'Recent match request returned ${matchResponse.statusCode}.',
        );
      }
      final matchRows = (jsonDecode(matchResponse.body) as List<dynamic>)
          .cast<Map<String, dynamic>>();
      if (!mounted) return;
      setState(() {
        fetched = DateTime.now();
        _remotePlayers = rows.map(PlayerRecord.fromSupabase).toList();
        _remoteMatches = matchRows.map(MatchRecord.fromSupabase).toList();
        _loadingPlayers = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _playerLoadError = error.toString();
        _loadingPlayers = false;
      });
    }
  }

  Future<void> _editProfile() async {
    final name = TextEditingController(text: _nameController.text);
    final email = TextEditingController(text: _emailController.text);
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: email,
              readOnly: true,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save changes'),
          ),
        ],
      ),
    );
    if (saved == true && mounted) {
      setState(() {
        _nameController.text = name.text.trim();
        _emailController.text = email.text.trim();
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Profile updated locally')));
    }
    await persist();
  }

  void _openPlayerProfile(PlayerRecord player) {
    setState(
      () => account.data['recent'] = {
        player.key,
        ...List<String>.from(account.data['recent'] ?? []),
      }.take(8).toList(),
    );
    persist();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlayerProfileScreen(
          player: player,
          onCompare: () => _openPlayerComparison(player),
          favorite: _favoritePlayers.contains(player.key),
          onStar: () {
            setState(() {
              if (!_favoritePlayers.remove(player.key)) {
                _favoritePlayers.add(player.key);
              }
            });
            persist();
          },
        ),
      ),
    );
  }

  void _openTeamProfile(String team) {
    final squad = _directoryPlayers
        .where(
          (player) =>
              (player.teams.isNotEmpty ? player.teams : player.team.split(', '))
                  .contains(team),
        )
        .toList();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TeamProfileScreen(teamName: team, squad: squad),
      ),
    );
  }

  void _openMatchDetails(MatchRecord match) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => MatchDetailScreen(match: match)),
    );
  }

  void _openPlayerComparison([PlayerRecord? selected]) {
    final players = _directoryPlayers;
    if (players.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('At least two player records are needed to compare.'),
        ),
      );
      return;
    }
    final first =
        selected ??
        players.where((p) => _favoritePlayers.contains(p.key)).firstOrNull ??
        players.first;
    final second =
        players
            .where(
              (p) => p.key != first.key && _favoritePlayers.contains(p.key),
            )
            .firstOrNull ??
        players.firstWhere(
          (player) => player.key != first.key,
          orElse: () => players[1],
        );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlayerComparisonScreen(
          players: players,
          firstPlayer: first,
          secondPlayer: second,
        ),
      ),
    );
  }

  void _openTeamComparison() {
    final teams = _availableTeams;
    if (teams.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('At least two team records are needed to compare.'),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TeamComparisonScreen(
          teams: teams,
          firstTeam: teams.first,
          secondTeam: teams.firstWhere((team) => team != teams.first),
        ),
      ),
    );
  }

  void _selectExploreMode({
    required bool teams,
    required bool matches,
    bool history = false,
  }) {
    setState(() {
      _showTeams = teams;
      _showMatches = matches;
      _showHistory = history;
    });
    if ((matches || history) && _directoryMatches == null && !_loadingMatches) {
      _loadMatchDirectory();
    }
    if (history &&
        _remotePlayers == null &&
        !_loadingPlayers &&
        supabaseAvailable) {
      _loadCricketData();
    }
  }

  Future<void> _loadMatchDirectory() async {
    setState(() {
      _loadingMatches = true;
      _matchLoadError = null;
    });
    try {
      final rows = <Map<String, dynamic>>[];
      var offset = 0;
      while (true) {
        final uri = Uri.parse('${SupabaseConfig.url}/rest/v1/cricket_matches')
            .replace(
              queryParameters: {
                'select':
                    'match_id,match_date,match_type,teams,season,venue,winner,event_name',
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
          throw StateError(
            'Match directory request returned ${response.statusCode}.',
          );
        }
        final page = (jsonDecode(response.body) as List<dynamic>)
            .cast<Map<String, dynamic>>();
        rows.addAll(page);
        if (page.length < 500) break;
        offset += 500;
      }
      if (!mounted) return;
      setState(() {
        _directoryMatches = rows.map(MatchRecord.fromSupabase).toList();
        _loadingMatches = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _matchLoadError = error.toString();
        _loadingMatches = false;
      });
    }
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Enter a valid email address';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (resetting) {
      return Scaffold(
        appBar: AppBar(title: const Text('Reset password')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              TextField(
                controller: _passwordController,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'New password'),
              ),
              FilledButton(
                onPressed: () async {
                  if (_passwordController.text.length < 8) {
                    notice('Use at least 8 characters');
                    return;
                  }
                  try {
                    await db!.auth.updateUser(
                      UserAttributes(password: _passwordController.text),
                    );
                    _passwordController.clear();
                    if (mounted) setState(() => resetting = false);
                  } catch (_) {
                    notice(
                      'Request a new reset link or try a stronger password.',
                    );
                  }
                },
                child: const Text('Save password'),
              ),
            ],
          ),
        ),
      );
    }
    const labels = ['Home', 'Players', 'Matches', 'Compare', 'Saved'];
    const icons = [
      Icons.home_rounded,
      Icons.people_outline,
      Icons.sports_cricket,
      Icons.compare_arrows,
      Icons.bookmark_outline,
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            _LogoMark(),
            SizedBox(width: 10),
            Text('Performance', style: TextStyle(fontWeight: FontWeight.w900)),
            Text(
              'IQ',
              style: TextStyle(
                color: AppColors.cyan,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
        actions: [
          if (_signedIn)
            IconButton(
              onPressed: () => setState(() => _selectedSection = 4),
              icon: const Icon(Icons.account_circle_outlined),
            ),
        ],
      ),
      bottomNavigationBar: !_signedIn
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: NavigationBar(
                    selectedIndex: _selectedSection,
                    onDestinationSelected: (i) {
                      if (i == 1 || i == 2) {
                        _playerSearchController.clear();
                        explore(matches: i == 2);
                      } else {
                        setState(() => _selectedSection = i);
                      }
                    },
                    destinations: [
                      for (int i = 0; i < 5; i++)
                        NavigationDestination(
                          icon: Icon(icons[i]),
                          label: labels[i],
                        ),
                    ],
                  ),
                ),
              ),
            ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            http.invalidate();
            await _loadCricketData();
            if (_showHistory || _showMatches) await _loadMatchDirectory();
          },
          child: SingleChildScrollView(
            key: PageStorageKey(_signedIn ? _selectedSection : -1),
            physics: const AlwaysScrollableScrollPhysics(),
            child: Center(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 740),
                padding: const EdgeInsets.all(16),
                child: !_signedIn
                    ? _authPanel()
                    : switch (_selectedSection) {
                        0 => _homeDashboard(),
                        1 => _playerDirectory(),
                        2 => _matchDirectory(),
                        3 => Column(
                          children: [
                            action(
                              'Player comparison',
                              Icons.people,
                              _openPlayerComparison,
                            ),
                            action(
                              'Team comparison',
                              Icons.shield,
                              _openTeamComparison,
                            ),
                            action('Rankings', Icons.leaderboard, rankings),
                            action(
                              'Scouting lab',
                              Icons.analytics,
                              () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const Scouting(),
                                ),
                              ),
                            ),
                          ],
                        ),

                        _ => _profilePanel(),
                      },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget shortcut(String title, IconData icon, VoidCallback tap, Color color) =>
      Expanded(
        child: Card(
          color: Theme.of(context).colorScheme.surface,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: tap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icon, color: color),
                      const Spacer(),
                      const Icon(
                        Icons.north_east,
                        size: 15,
                        color: AppColors.muted,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    title,
                    style: const TextStyle(
                      color: AppColors.cyan,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
  Widget action(String title, IconData icon, VoidCallback tap) => Card(
    child: ListTile(
      onTap: tap,
      leading: Icon(icon, color: AppColors.cyan),
      title: Text(title),
      trailing: const Icon(Icons.arrow_forward_ios, size: 14),
    ),
  );
  void rankings() => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => Rankings(_directoryPlayers, _openPlayerProfile),
    ),
  );
  void explore({
    bool history = false,
    bool teams = false,
    bool matches = false,
  }) {
    setState(() => _selectedSection = matches ? 2 : 1);
    _selectExploreMode(teams: teams, matches: matches, history: history);
  }

  Widget _authPanel() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const _LiveTag(),
      const SizedBox(height: 22),
      Text(_title, style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 8),
      Text(_subtitle, style: Theme.of(context).textTheme.bodyMedium),
      const SizedBox(height: 28),
      Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_mode == AuthMode.createAccount) ...[
              const _FieldLabel('YOUR NAME'),
              const SizedBox(height: 8),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  hintText: 'e.g. Alex Morgan',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter your name'
                    : null,
              ),
              const SizedBox(height: 18),
            ],
            const _FieldLabel('EMAIL ADDRESS'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: _mode == AuthMode.recover
                  ? TextInputAction.done
                  : TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(
                hintText: 'you@example.com',
                prefixIcon: Icon(Icons.mail_outline_rounded),
              ),
              validator: _validateEmail,
              onFieldSubmitted: (_) =>
                  _mode == AuthMode.recover ? _submit() : null,
            ),
            if (_mode != AuthMode.recover) ...[
              const SizedBox(height: 18),
              const _FieldLabel('PASSWORD'),
              const SizedBox(height: 8),
              if (_mode == AuthMode.createAccount)
                ValueListenableBuilder(
                  valueListenable: _passwordController,
                  builder: (_, v, child) => LinearProgressIndicator(
                    value: (v.text.length / 14).clamp(0, 1),
                  ),
                ),
              TextFormField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                textInputAction: TextInputAction.done,
                autofillHints: _mode == AuthMode.signIn
                    ? const [AutofillHints.password]
                    : const [AutofillHints.newPassword],
                decoration: InputDecoration(
                  hintText: 'At least 8 characters',
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
                validator: (value) => value == null || value.length < 8
                    ? 'Use at least 8 characters'
                    : null,
                onFieldSubmitted: (_) => _submit(),
              ),
            ],
            if (_mode == AuthMode.signIn) ...[
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => setState(() => _mode = AuthMode.recover),
                  child: const Text('Forgot password?'),
                ),
              ),
            ],
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: FilledButton(
                onPressed: _busy ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF008479),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            _buttonLabel,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 9),
                          const Icon(Icons.arrow_forward_rounded, size: 18),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 22),
      Center(
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              _mode == AuthMode.signIn
                  ? 'New to PerformanceIQ? '
                  : 'Already have an account? ',
              style: const TextStyle(color: Color(0xFF65768c)),
            ),
            TextButton(
              onPressed: () => setState(
                () => _mode = _mode == AuthMode.signIn
                    ? AuthMode.createAccount
                    : AuthMode.signIn,
              ),
              child: Text(
                _mode == AuthMode.signIn ? 'Create account' : 'Sign in',
              ),
            ),
          ],
        ),
      ),
      if (_mode == AuthMode.recover)
        Center(
          child: TextButton.icon(
            onPressed: () => setState(() => _mode = AuthMode.signIn),
            icon: const Icon(Icons.arrow_back_rounded, size: 17),
            label: const Text('Back to sign in'),
          ),
        ),
      const SizedBox(height: 26),
      const Row(
        children: [
          Expanded(child: Divider(color: Color(0xFFcbd9e6))),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 14),
            child: Text(
              'BUILT FOR THE GAME',
              style: TextStyle(
                fontSize: 10,
                letterSpacing: 1.1,
                color: Color(0xFF65768c),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(child: Divider(color: Color(0xFFcbd9e6))),
        ],
      ),
      const SizedBox(height: 18),
      const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.shield_outlined, size: 15, color: Color(0xFF65768c)),
          SizedBox(width: 7),
          Flexible(
            child: Text(
              'Beyond the Score.',
              style: TextStyle(fontSize: 12, color: Color(0xFF65768c)),
            ),
          ),
        ],
      ),
      Center(
        child: TextButton(
          onPressed: _busy ? null : enter,
          child: const Text('Continue as guest'),
        ),
      ),
      if (!supabaseAvailable)
        Center(
          child: TextButton.icon(
            onPressed: _busy ? null : configureCloud,
            icon: const Icon(Icons.cloud_outlined),
            label: const Text('Connect Supabase'),
          ),
        ),
    ],
  );
  Widget _homeDashboard() {
    final list = _directoryPlayers;
    final countries =
        list.map((p) => p.country).whereType<String>().toSet().toList()..sort();
    final caps = <String, int>{};
    for (final p in list) {
      if (p.country != null) {
        caps[p.country!] = (caps[p.country!] ?? 0) + (p.matchCount ?? 0);
      }
    }
    countries.sort((a, b) => caps[b]!.compareTo(caps[a]!));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Find a cricketer',
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 16),
        SearchBar(
          hintText: 'Search players, teams or countries',
          leading: const Icon(Icons.search),
          readOnly: true,
          onTap: () {
            _playerSearchController.clear();
            _playerFormat = 'All formats';
            _playerCountry = 'All countries';
            _playerTeam = 'All teams';
            _playerPeriod = 'All time';
            _playerRole = 'All roles';
            _battingStyle = 'Any batting style';
            _bowlingStyle = 'Any bowling style';
            explore();
          },
        ),
        const SizedBox(height: 18),
        if (_loadingPlayers) const LinearProgressIndicator(),
        if (_playerLoadError != null)
          action(
            'Archive unavailable • Retry',
            Icons.cloud_off,
            _loadCricketData,
          ),
        _sectionTitle('BROWSE BY FORMAT'),
        Wrap(
          spacing: 6,
          children: [
            for (final f in [
              'All formats',
              ...list.expand((p) => p.formats).toSet(),
            ])
              ActionChip(
                label: Text(f),
                onPressed: () {
                  _playerSearchController.clear();
                  _playerFormat = f;
                  explore();
                },
              ),
          ],
        ),
        if (countries.isNotEmpty) ...[
          const SizedBox(height: 16),
          _sectionTitle('INTERNATIONAL TEAMS'),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final c in countries.take(14))
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ActionChip(
                      label: Text('${flag(c)} $c'),
                      onPressed: () => _openTeamProfile(c),
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (countries.isNotEmpty)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () {
                _playerSearchController.clear();
                explore(teams: true);
              },
              child: const Text('All teams'),
            ),
          ),
        if (events.isNotEmpty)
          ExpansionTile(
            key: const PageStorageKey('home-events'),
            title: const Text('Leagues & tournaments'),

            children: [
              for (final e in events.take(10))
                ListTile(
                  title: Text(e),
                  onTap: () {
                    _playerSearchController.text = e;
                    explore(matches: true);
                  },
                ),
            ],
          ),
        if (events.length > 10)
          TextButton(
            onPressed: () {
              _playerSearchController.clear();
              explore(history: true);
            },
            child: Text('Browse all ${events.length} events'),
          ),
        for (final group in {
          'Recently viewed': List<String>.from(account.data['recent'] ?? []),
          'Favorites': _favoritePlayers,
          'Top run scorers': leaders,
        }.entries)
          if (group.value.isNotEmpty) ...[
            _sectionTitle(group.key),
            for (final id in group.value.take(4))
              if (list.where((p) => p.key == id || p.name == id).firstOrNull
                  case final p?)
                _playerCard(p),
          ],
        const SizedBox(height: 16),
        if (_weeklyDigest)
          for (final match in (_remoteMatches ?? <MatchRecord>[]).where(
            (m) =>
                m.teams.any(_favoriteTeams.contains) &&
                !(account.data['seen'] ?? []).contains(m.matchId),
          ))
            Card(
              child: ListTile(
                leading: const Icon(Icons.notifications_active_outlined),
                title: Text(match.teams.join(' vs ')),
                subtitle: Text(
                  'Archive • ${match.matchDate ?? "Date unavailable"}',
                ),
                onTap: () => _openMatchDetails(match),
                trailing: IconButton(
                  tooltip: 'Mark read',
                  icon: const Icon(Icons.done),
                  onPressed: () {
                    setState(
                      () => account.data['seen'] = [
                        match.matchId,
                        ...?account.data['seen'],
                      ].take(100).toList(),
                    );
                    persist();
                  },
                ),
              ),
            ),
        _sectionTitle('QUICK ANALYTICS'),
        const SizedBox(height: 10),
        Row(
          children: [
            shortcut(
              'Player form',
              Icons.show_chart,
              () => explore(),
              AppColors.cyan,
            ),
            shortcut(
              'Compare',
              Icons.compare_arrows,
              () => setState(() => _selectedSection = 3),
              AppColors.lime,
            ),
          ],
        ),
        Row(
          children: [
            shortcut(
              'Leaderboards',
              Icons.leaderboard,
              rankings,
              AppColors.purple,
            ),
            shortcut(
              'Match centre',
              Icons.sports_cricket,
              () => explore(matches: true),
              AppColors.cyan,
            ),
          ],
        ),
        action(
          'Ask the analyst',
          Icons.auto_awesome,
          () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => Scaffold(
                appBar: AppBar(title: const Text('PerformanceIQ')),
                body: const SafeArea(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(18),
                    child: Analyst(),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        _sectionTitle('RECENT MATCHES'),
        if (!SupabaseConfig.remoteArchive)
          Text(
            coverage,
            style: const TextStyle(color: AppColors.muted, fontSize: 11),
          ),
        if (_remoteMatches == null)
          const Text('Loading historical scorecards…')
        else
          ..._remoteMatches!.map(_matchDataRow),
        const SizedBox(height: 18),
        _sectionTitle('TEAMS'),
        Wrap(
          spacing: 6,
          children: [
            for (final t in {..._favoriteTeams, ..._availableTeams.take(6)})
              ActionChip(label: Text(t), onPressed: () => _openTeamProfile(t)),
          ],
        ),
        Text(
          _remotePlayers == null
              ? 'Archive not loaded'
              : 'Cricsheet • ODC-By 1.0 • fetched ${fetched?.toLocal().toString().split(".").first}',
        ),
      ],
    );
  }

  Widget _matchDataRow(MatchRecord match) {
    final teams = match.teams.length >= 2
        ? '${match.teams[0]}  ·  ${match.teams[1]}'
        : match.teams.join();
    final contextLine = [
      match.matchType,
      match.eventName,
      match.matchDate,
    ].whereType<String>().join('  ·  ');
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _openMatchDetails(match),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFcbd9e6)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.sports_cricket_rounded,
              color: Color(0xFF008479),
              size: 18,
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    teams,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    contextLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF65768c),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
            if (match.winner != null)
              Flexible(
                child: Text(
                  '${match.winner} won',
                  style: const TextStyle(color: Color(0xFF65768c), fontSize: 9),
                ),
              ),
            const SizedBox(width: 4),
            const Icon(
              Icons.chevron_right_rounded,
              size: 16,
              color: Color(0xFF65768c),
            ),
          ],
        ),
      ),
    );
  }

  List<PlayerRecord> get _filteredPlayers {
    final query = _playerSearchController.text.trim().toLowerCase();
    final normalized = PlayerRecord.normalize(query);
    final result = _directoryPlayers.where((player) {
      final searchMatch =
          query.isEmpty || player.searchKey.contains(normalized);
      return searchMatch &&
          (_playerCountry == 'All countries' ||
              player.country == _playerCountry) &&
          (_playerRole == 'All roles' || player.role == _playerRole) &&
          (_battingStyle == 'Any batting style' ||
              player.battingStyle == _battingStyle) &&
          (_bowlingStyle == 'Any bowling style' ||
              player.bowlingStyle == _bowlingStyle) &&
          (_playerTeam == 'All teams' ||
              player.team.split(', ').contains(_playerTeam)) &&
          (_playerFormat == 'All formats' ||
              player.formats.contains(_playerFormat)) &&
          _matchesPlayerPeriod(player);
    }).toList();
    if (query.isNotEmpty) {
      int score(PlayerRecord p) =>
          (p.matchCount ?? 0) +
          ([
                p.name,
                ...p.aliases,
              ].any((v) => PlayerRecord.normalize(v) == normalized)
              ? 100000
              : 0);
      result.sort((a, b) => score(b).compareTo(score(a)));
    }
    return result;
  }

  bool _matchesPlayerPeriod(PlayerRecord player) {
    if (_playerPeriod == 'All time') return true;
    final sampleYear = int.tryParse(player.period.split('–').first);
    final last = player.lastYear ?? sampleYear ?? 0;
    final first = player.firstYear ?? sampleYear ?? last;
    return switch (_playerPeriod) {
      '2020–present' => last >= 2020,
      '2015–2019' => first <= 2019 && last >= 2015,
      '2010–2014' => first <= 2014 && last >= 2010,
      'Before 2010' => first < 2010,
      _ => true,
    };
  }

  int get _activePlayerFilterCount => [
    _playerCountry != 'All countries',
    _playerRole != 'All roles',
    _battingStyle != 'Any batting style',
    _bowlingStyle != 'Any bowling style',
    _playerTeam != 'All teams',
    _playerFormat != 'All formats',
    _playerPeriod != 'All time',
  ].where((active) => active).length;

  List<String> _playerValues(
    String? Function(PlayerRecord) field, {
    String? exclude,
  }) {
    final values =
        _directoryPlayers
            .map(field)
            .whereType<String>()
            .where((value) => value != exclude)
            .toSet()
            .toList()
          ..sort();
    return values;
  }

  List<String> get _availableTeams => _sortedValues(
    _directoryPlayers.expand(
      (player) =>
          player.teams.isNotEmpty ? player.teams : player.team.split(', '),
    ),
  );
  List<String> get _availableFormats =>
      _sortedValues(_directoryPlayers.expand((player) => player.formats));

  List<String> _sortedValues(Iterable<String> input) {
    final values = input.where((value) => value.isNotEmpty).toSet().toList()
      ..sort();
    return values;
  }

  Widget _playerDirectory() {
    if (_showTeams) return _teamDirectory();
    if (_showMatches) return _matchDirectory();
    if (_showHistory) return _historicalStats();
    final players = _filteredPlayers;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _exploreModeSwitch(),
        history(),
        const SizedBox(height: 16),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Explore players',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.8,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Compare players',
              onPressed: _openPlayerComparison,
              icon: const Icon(
                Icons.compare_arrows_rounded,
                color: Color(0xFF008479),
              ),
            ),
            if (_remotePlayers == null)
              const _SampleBadge()
            else
              const _SourceBadge(),
          ],
        ),
        const SizedBox(height: 6),
        const Text(
          'Find a player by name, team, role, or playing style.',
          style: TextStyle(color: Color(0xFF65768c), height: 1.45),
        ),
        const SizedBox(height: 19),
        TextField(
          controller: _playerSearchController,
          onChanged: search,
          onSubmitted: remember,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Search players and teams',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _playerSearchController.text.isEmpty
                ? null
                : IconButton(
                    onPressed: () {
                      _playerSearchController.clear();
                      setState(() {});
                    },
                    icon: const Icon(Icons.close_rounded),
                  ),
          ),
        ),
        const SizedBox(height: 11),
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: _showPlayerFilters,
              icon: const Icon(Icons.tune_rounded, size: 17),
              label: Text(
                _activePlayerFilterCount == 0
                    ? 'Filters'
                    : 'Filters · $_activePlayerFilterCount',
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '${players.length} players',
              style: const TextStyle(color: Color(0xFF65768c), fontSize: 12),
            ),
            const Spacer(),
            if (_activePlayerFilterCount > 0)
              TextButton(
                onPressed: () => setState(() {
                  _playerCountry = 'All countries';
                  _playerRole = 'All roles';
                  _battingStyle = 'Any batting style';
                  _bowlingStyle = 'Any bowling style';
                  _playerTeam = 'All teams';
                  _playerFormat = 'All formats';
                  _playerPeriod = 'All time';
                }),
                child: const Text('Clear all'),
              ),
          ],
        ),
        const SizedBox(height: 6),
        if (_loadingPlayers)
          const LinearProgressIndicator(
            minHeight: 2,
            color: Color(0xFF008479),
            backgroundColor: Color(0xFF0D1526),
          ),
        if (_playerLoadError != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Material(
              color: const Color(0xFF2A2016),
              borderRadius: BorderRadius.circular(10),
              child: ListTile(
                dense: true,
                leading: const Icon(
                  Icons.cloud_off_rounded,
                  color: Color(0xFFF1BD73),
                ),
                title: const Text(
                  'Could not load Cricsheet data',
                  style: TextStyle(fontSize: 12),
                ),
                subtitle: const Text(
                  'Showing example entries instead.',
                  style: TextStyle(fontSize: 10),
                ),
                trailing: IconButton(
                  tooltip: 'Retry',
                  onPressed: _loadCricketData,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ),
            ),
          ),
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 15,
                color: Color(0xFF65768c),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _remotePlayers == null
                      ? 'Waiting for archive'
                      : 'Source: Cricsheet · ${_remotePlayers!.length} players · ODC-By 1.0',
                  style: const TextStyle(
                    fontSize: 10,
                    color: Color(0xFF65768c),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (players.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFcbd9e6)),
            ),
            child: const Column(
              children: [
                Icon(
                  Icons.search_off_rounded,
                  size: 30,
                  color: Color(0xFF65768c),
                ),
                SizedBox(height: 10),
                Text(
                  'No players match those filters',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                SizedBox(height: 5),
                Text(
                  'Try another name or clear a filter.',
                  style: TextStyle(color: Color(0xFF65768c), fontSize: 12),
                ),
              ],
            ),
          )
        else
          ...players.take(limit).map(_playerCard),
        if (players.length > limit)
          TextButton(
            onPressed: () => setState(() => limit += 30),
            child: const Text("Show more"),
          ),
      ],
    );
  }

  Widget _playerCard(PlayerRecord player) {
    final isFavorite = _favoritePlayers.contains(player.key);
    final details = [
      player.role,
      player.country,
      ...player.teams.where((team) => team != player.country).take(2),
    ].whereType<String>().toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openPlayerProfile(player),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFcbd9e6)),
          ),
          child: Row(
            children: [
              PlayerAvatar(player),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      player.name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      details.isEmpty
                          ? 'Player entry · profile details not in this source'
                          : details.join('  ·  '),
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF65768c),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 5,
                      children: [
                        if (player.formats.isNotEmpty)
                          _playerTag(player.formats.join(' / ')),
                        if (player.battingStyle != null)
                          _playerTag(player.battingStyle!),
                        if (player.bowlingStyle != null &&
                            player.bowlingStyle != '—')
                          _playerTag(player.bowlingStyle!),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: isFavorite ? 'Remove favorite' : 'Add favorite',
                onPressed: () => setState(() {
                  isFavorite
                      ? _favoritePlayers.remove(player.key)
                      : _favoritePlayers.add(player.key);
                  persist();
                }),
                icon: Icon(
                  isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
                  color: isFavorite
                      ? const Color(0xFF008479)
                      : const Color(0xFF65768c),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _exploreModeSwitch() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final v in ['Players', 'Teams', 'Matches', 'History'])
          Padding(
            padding: const EdgeInsets.only(right: 5),
            child: ChoiceChip(
              showCheckmark: false,
              label: Text(v),
              selected:
                  v ==
                  (_showTeams
                      ? 'Teams'
                      : _showMatches
                      ? 'Matches'
                      : _showHistory
                      ? 'History'
                      : 'Players'),
              onSelected: (_) => explore(
                teams: v == 'Teams',
                matches: v == 'Matches',
                history: v == 'History',
              ),
            ),
          ),
      ],
    ),
  );
  Widget _historicalStats() {
    final sourceMatches =
        _directoryMatches ?? _remoteMatches ?? const <MatchRecord>[];
    final seasons = [
      'All seasons',
      ...sourceMatches
          .map((match) => match.season)
          .whereType<String>()
          .where((value) => value.isNotEmpty)
          .toSet()
          .toList()
        ..sort(),
    ];
    final tournaments = [
      'All tournaments',
      ...sourceMatches
          .map((match) => match.eventName)
          .whereType<String>()
          .where((value) => value.isNotEmpty)
          .toSet()
          .toList()
        ..sort(),
    ];
    final season = seasons.contains(_historySeason)
        ? _historySeason
        : 'All seasons';
    final tournament = tournaments.contains(_historyEvent)
        ? _historyEvent
        : 'All tournaments';
    final query = _playerSearchController.text.trim().toLowerCase();
    final players = _directoryPlayers
        .where((player) => player.matches(query))
        .toList();
    final teams = _availableTeams
        .where((team) => query.isEmpty || team.toLowerCase().contains(query))
        .toList();
    final matches = sourceMatches.where((match) {
      final fields = [
        ...match.teams,
        ...match.lineups,
        match.matchType,
        match.eventName,
        match.venue,
        match.season,
        match.winner,
        match.matchDate,
      ].whereType<String>();
      return (query.isEmpty ||
              fields.any((field) => field.toLowerCase().contains(query))) &&
          (season == 'All seasons' || match.season == season) &&
          (tournament == 'All tournaments' || match.eventName == tournament);
    }).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _exploreModeSwitch(),
        history(),
        const SizedBox(height: 17),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Historical statistics',
                style: TextStyle(
                  fontSize: 27,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.7,
                ),
              ),
            ),
            if (_directoryMatches != null) const _SourceBadge(),
          ],
        ),
        const SizedBox(height: 6),
        const Text(
          'Search the imported archive by player, team, match, season or tournament.',
          style: TextStyle(color: Color(0xFF65768c), height: 1.45),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _playerSearchController,
          onChanged: search,
          onSubmitted: remember,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Player, team, venue or tournament',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _playerSearchController.text.isEmpty
                ? null
                : IconButton(
                    onPressed: () {
                      _playerSearchController.clear();
                      setState(() {});
                    },
                    icon: const Icon(Icons.close_rounded),
                  ),
          ),
        ),
        const SizedBox(height: 11),
        Wrap(
          spacing: 9,
          runSpacing: 8,
          children: [
            _historyFilter(
              'Season',
              season,
              seasons,
              (value) => setState(() => _historySeason = value),
            ),
            _historyFilter(
              'Tournament',
              tournament,
              tournaments,
              (value) => setState(() => _historyEvent = value),
            ),
          ],
        ),
        const SizedBox(height: 15),
        Row(
          children: [
            Expanded(
              child: _historyStat(
                _remotePlayers == null ? '—' : '${_remotePlayers!.length}',
                'PLAYERS',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(child: _historyStat('${_availableTeams.length}', 'TEAMS')),
            const SizedBox(width: 8),
            Expanded(
              child: _historyStat(
                _directoryMatches == null
                    ? '—'
                    : '${_directoryMatches!.length}',
                'MATCHES',
              ),
            ),
          ],
        ),
        if (_loadingPlayers || _loadingMatches) ...[
          const SizedBox(height: 12),
          const LinearProgressIndicator(minHeight: 2, color: Color(0xFF008479)),
        ],
        if (_playerLoadError != null || _matchLoadError != null) ...[
          const SizedBox(height: 10),
          Material(
            color: const Color(0xFF2A2016),
            borderRadius: BorderRadius.circular(10),
            child: ListTile(
              dense: true,
              title: const Text(
                'Some historical data could not load',
                style: TextStyle(fontSize: 12),
              ),
              subtitle: Text(
                _matchLoadError ?? _playerLoadError!,
                style: const TextStyle(fontSize: 10),
              ),
              trailing: IconButton(
                onPressed: () {
                  if (_directoryMatches == null) _loadMatchDirectory();
                  if (_remotePlayers == null) _loadCricketData();
                },
                icon: const Icon(Icons.refresh_rounded),
              ),
            ),
          ),
        ],
        const SizedBox(height: 17),
        _historySectionTitle('Players', players.length),
        if (players.isEmpty)
          _historyEmpty('No players match this search.')
        else
          ...players.take(12).map(_playerCard),
        const SizedBox(height: 8),
        _historySectionTitle('Teams', teams.length),
        if (teams.isEmpty)
          _historyEmpty('No teams match this search.')
        else
          ...teams.take(12).map(_historyTeamCard),
        const SizedBox(height: 8),
        _historySectionTitle('Matches', matches.length),
        if (matches.isEmpty)
          _historyEmpty(
            _directoryMatches == null
                ? 'Match archive unavailable.'
                : 'No matches match these filters.',
          )
        else
          ...matches
              .take(40)
              .map(
                (match) => Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: _matchDataRow(match),
                ),
              ),
        if (matches.length > 40)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Center(
              child: Text(
                'Showing 40 of ${matches.length} matches. Refine your search to narrow the archive.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF65768c), fontSize: 11),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            _directoryMatches == null
                ? 'Offline Cricsheet archive · partial historical coverage.'
                : 'Match source: Cricsheet · ODC-By 1.0. Player directory: ${_remotePlayers == null ? 'unavailable' : 'Cricsheet'}. Coverage depends on imported records.',
            style: const TextStyle(fontSize: 10, color: Color(0xFF65768c)),
          ),
        ),
      ],
    );
  }

  Widget _historyFilter(
    String label,
    String value,
    List<String> options,
    ValueChanged<String> onChanged,
  ) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: const Color(0xFFcbd9e6)),
    ),
    child: DropdownButton<String>(
      value: value,
      underline: const SizedBox.shrink(),
      dropdownColor: Theme.of(context).colorScheme.surfaceContainer,
      style: const TextStyle(color: Color(0xFFDAE6FF), fontSize: 11),
      items: options
          .map(
            (option) => DropdownMenuItem(
              value: option,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 190),
                child: Text('$label: $option', overflow: TextOverflow.ellipsis),
              ),
            ),
          )
          .toList(),
      onChanged: (next) {
        if (next != null) onChanged(next);
      },
    ),
  );

  Widget _historyStat(String value, String label) => Container(
    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFcbd9e6)),
    ),
    child: Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Color(0xFF008479),
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF65768c),
            fontSize: 8,
            fontWeight: FontWeight.w700,
            letterSpacing: .7,
          ),
        ),
      ],
    ),
  );

  Widget _historySectionTitle(String title, int count) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Row(
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        const SizedBox(width: 7),
        Text(
          '$count',
          style: const TextStyle(fontSize: 11, color: Color(0xFF65768c)),
        ),
        const Spacer(),
        if (count > 12)
          const Text(
            'Top 12',
            style: TextStyle(fontSize: 9, color: Color(0xFF65768c)),
          ),
      ],
    ),
  );

  Widget _historyEmpty(String label) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
    child: Text(
      label,
      style: const TextStyle(fontSize: 11, color: Color(0xFF65768c)),
    ),
  );

  Widget _historyTeamCard(String team) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: InkWell(
      borderRadius: BorderRadius.circular(13),
      onTap: () => _openTeamProfile(team),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: const Color(0xFFcbd9e6)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.shield_outlined,
              size: 17,
              color: Color(0xFF008479),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                team,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 16,
              color: Color(0xFF65768c),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _teamDirectory() {
    final query = _playerSearchController.text.trim().toLowerCase();
    final teams = _availableTeams
        .where((team) => team.toLowerCase().contains(query))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _exploreModeSwitch(),
        history(),
        const SizedBox(height: 16),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Explore teams',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.8,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Compare teams',
              onPressed: _openTeamComparison,
              icon: const Icon(
                Icons.compare_arrows_rounded,
                color: Color(0xFF008479),
              ),
            ),
            if (_remotePlayers != null) const _SourceBadge(),
          ],
        ),
        const SizedBox(height: 6),
        const Text(
          'Browse teams represented in the imported match data.',
          style: TextStyle(color: Color(0xFF65768c), height: 1.45),
        ),
        const SizedBox(height: 18),
        TextField(
          controller: _playerSearchController,
          onChanged: search,
          onSubmitted: remember,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Search teams',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _playerSearchController.text.isEmpty
                ? null
                : IconButton(
                    onPressed: () {
                      _playerSearchController.clear();
                      setState(() {});
                    },
                    icon: const Icon(Icons.close_rounded),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          '${teams.length} teams',
          style: const TextStyle(color: Color(0xFF65768c), fontSize: 12),
        ),
        const SizedBox(height: 10),
        if (teams.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(
              child: Text(
                'No teams match that search.',
                style: TextStyle(color: Color(0xFF65768c)),
              ),
            ),
          )
        else
          ...teams.map((team) {
            final squad = _directoryPlayers
                .where(
                  (player) =>
                      (player.teams.isNotEmpty
                              ? player.teams
                              : player.team.split(', '))
                          .contains(team),
                )
                .toList();
            final formats = _sortedValues(
              squad.expand((player) => player.formats),
            );
            return Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: InkWell(
                borderRadius: BorderRadius.circular(15),
                onTap: () => _openTeamProfile(team),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: const Color(0xFFcbd9e6)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: const Color(0xFFd7f5ef),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: const Icon(
                          Icons.shield_outlined,
                          color: Color(0xFF008479),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              team,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${squad.length} historical players${formats.isEmpty ? '' : '  ·  ${formats.join(' / ')}'}',
                              style: const TextStyle(
                                fontSize: 10,
                                color: Color(0xFF65768c),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: Color(0xFF65768c),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _matchDirectory() {
    final query = _playerSearchController.text.trim().toLowerCase();
    final matches = (_directoryMatches ?? const <MatchRecord>[]).where((match) {
      final fields = [
        ...match.teams,
        ...match.lineups,
        match.matchType,
        match.eventName,
        match.venue,
        match.season,
        match.winner,
      ].whereType<String>();
      return query.isEmpty ||
          fields.any((field) => field.toLowerCase().contains(query));
    }).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _exploreModeSwitch(),
        history(),
        const SizedBox(height: 16),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Match directory',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.8,
                ),
              ),
            ),
            if (_directoryMatches != null) const _SourceBadge(),
          ],
        ),
        const SizedBox(height: 6),
        const Text(
          'Open a match to view its result, venue and innings scorecards.',
          style: TextStyle(color: Color(0xFF65768c), height: 1.45),
        ),
        const SizedBox(height: 18),
        TextField(
          controller: _playerSearchController,
          onChanged: search,
          onSubmitted: remember,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Search teams, tournament or venue',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _playerSearchController.text.isEmpty
                ? null
                : IconButton(
                    onPressed: () {
                      _playerSearchController.clear();
                      setState(() {});
                    },
                    icon: const Icon(Icons.close_rounded),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        if (_loadingMatches)
          const LinearProgressIndicator(minHeight: 2, color: Color(0xFF008479)),
        if (_matchLoadError != null)
          Material(
            color: const Color(0xFF2A2016),
            borderRadius: BorderRadius.circular(10),
            child: ListTile(
              title: const Text(
                'Could not load match directory',
                style: TextStyle(fontSize: 12),
              ),
              subtitle: Text(
                _matchLoadError!,
                style: const TextStyle(fontSize: 10),
              ),
              trailing: IconButton(
                onPressed: _loadMatchDirectory,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ),
          )
        else if (_directoryMatches == null && !_loadingMatches)
          const Padding(
            padding: EdgeInsets.all(18),
            child: Text(
              'The match index is unavailable. Pull down to retry.',
              style: TextStyle(color: Color(0xFF65768c), fontSize: 11),
            ),
          )
        else ...[
          Text(
            '${matches.length} matches',
            style: const TextStyle(color: Color(0xFF65768c), fontSize: 12),
          ),
          const SizedBox(height: 10),
          if (matches.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: Text(
                  'No matches found.',
                  style: TextStyle(color: Color(0xFF65768c)),
                ),
              ),
            )
          else
            ...matches
                .take(limit)
                .map(
                  (match) => Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: _matchDataRow(match),
                  ),
                ),
          if (matches.length > limit)
            TextButton(
              onPressed: () => setState(() => limit += 30),
              child: const Text("More matches"),
            ),
        ],
      ],
    );
  }

  Widget _playerTag(String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainer,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      label,
      style: const TextStyle(fontSize: 9, color: Color(0xFF65768c)),
    ),
  );

  Future<void> _showPlayerFilters() async {
    var country = _playerCountry;
    var role = _playerRole;
    var batting = _battingStyle;
    var bowling = _bowlingStyle;
    var team = _playerTeam;
    var format = _playerFormat;
    var period = _playerPeriod;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, updateSheet) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              22,
              12,
              22,
              MediaQuery.viewInsetsOf(context).bottom + 18,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFF285177),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Filter players',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Narrow the directory by player and data context.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF65768c)),
                  ),
                  const SizedBox(height: 17),
                  if (_playerValues((p) => p.country).isNotEmpty)
                    _filterDropdown('Country', country, [
                      'All countries',
                      ..._playerValues((p) => p.country),
                    ], (v) => updateSheet(() => country = v)),
                  if (_playerValues((p) => p.role).isNotEmpty)
                    _filterDropdown('Role', role, [
                      'All roles',
                      ..._playerValues((p) => p.role),
                    ], (v) => updateSheet(() => role = v)),
                  if (_playerValues((p) => p.battingStyle).isNotEmpty)
                    _filterDropdown('Batting style', batting, [
                      'Any batting style',
                      ..._playerValues((p) => p.battingStyle),
                    ], (v) => updateSheet(() => batting = v)),
                  if (_playerValues(
                    (p) => p.bowlingStyle,
                    exclude: '—',
                  ).isNotEmpty)
                    _filterDropdown('Bowling style', bowling, [
                      'Any bowling style',
                      ..._playerValues((p) => p.bowlingStyle, exclude: '—'),
                    ], (v) => updateSheet(() => bowling = v)),
                  _filterDropdown('Team', team, [
                    'All teams',
                    ..._availableTeams,
                  ], (v) => updateSheet(() => team = v)),
                  _filterDropdown('Format', format, [
                    'All formats',
                    ..._availableFormats,
                  ], (v) => updateSheet(() => format = v)),
                  _filterDropdown('Data period', period, [
                    'All time',
                    '2020–present',
                    '2015–2019',
                    '2010–2014',
                    'Before 2010',
                  ], (v) => updateSheet(() => period = v)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            setState(() {
                              _playerCountry = 'All countries';
                              _playerRole = 'All roles';
                              _battingStyle = 'Any batting style';
                              _bowlingStyle = 'Any bowling style';
                              _playerTeam = 'All teams';
                              _playerFormat = 'All formats';
                              _playerPeriod = 'All time';
                            });
                            Navigator.pop(context);
                          },
                          child: const Text('Reset'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: () {
                            setState(() {
                              _playerCountry = country;
                              _playerRole = role;
                              _battingStyle = batting;
                              _bowlingStyle = bowling;
                              _playerTeam = team;
                              _playerFormat = format;
                              _playerPeriod = period;
                            });
                            Navigator.pop(context);
                          },
                          child: const Text('Show players'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _filterDropdown(
    String label,
    String value,
    List<String> choices,
    ValueChanged<String> onChanged,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 13,
          vertical: 12,
        ),
      ),
      items: choices
          .map(
            (choice) => DropdownMenuItem(
              value: choice,
              child: Text(choice, overflow: TextOverflow.ellipsis),
            ),
          )
          .toList(),
      onChanged: (next) {
        if (next != null) onChanged(next);
      },
    ),
  );

  Widget _profilePanel() {
    final displayName = _nameController.text.trim().isEmpty
        ? 'Cricket fan'
        : _nameController.text.trim();
    final email = _emailController.text.trim().isEmpty
        ? 'Guest • stored on this device'
        : _emailController.text.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _LiveTag(),
        const SizedBox(height: 22),
        Text('Your profile', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 8),
        const Text(
          'Your cricket world, all in one place.',
          style: TextStyle(color: Color(0xFF65768c)),
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFcbd9e6)),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: const Color(0xFFd7f5ef),
                child: Text(
                  displayName.substring(0, 1).toUpperCase(),
                  style: const TextStyle(
                    color: Color(0xFF008479),
                    fontWeight: FontWeight.w800,
                    fontSize: 20,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      email,
                      style: const TextStyle(
                        color: Color(0xFF65768c),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _editProfile,
                tooltip: 'Edit profile',
                icon: const Icon(Icons.edit_outlined, color: Color(0xFF008479)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        if (db?.auth.currentUser?.appMetadata['piq_role'] == 'curator' &&
            _remotePlayers != null)
          action(
            'Data management',
            Icons.admin_panel_settings,
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => Curator(_remotePlayers!)),
            ),
          ),
        _sectionTitle('PREFERENCES'),
        const SizedBox(height: 8),
        _profileCard(
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.sports_cricket_outlined,
                color: Color(0xFF008479),
              ),
              title: const Text('Preferred format'),
              subtitle: const Text('Your preferred format'),
              trailing: DropdownButton<String>(
                value: _preferredFormat,
                underline: const SizedBox(),
                items: const ['T20', 'ODI', 'Test']
                    .map(
                      (format) =>
                          DropdownMenuItem(value: format, child: Text(format)),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _preferredFormat = value);
                    persist();
                  }
                },
              ),
            ),
            const Divider(height: 18, color: Color(0xFFcbd9e6)),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(
                Icons.mark_email_unread_outlined,
                color: Color(0xFF008479),
              ),
              title: const Text('Archive notifications'),
              subtitle: const Text(
                'Show unseen historical results for teams you follow on Home.',
              ),
              value: _weeklyDigest,
              activeThumbColor: const Color(0xFF008479),
              onChanged: (value) {
                setState(() => _weeklyDigest = value);
                persist();
              },
            ),
          ],
        ),
        const SizedBox(height: 22),
        if (account.id != null)
          Card(
            child: ListTile(
              leading: const Icon(Icons.cloud_sync),
              title: const Text('Save & verify cloud profile'),
              subtitle: Text(
                syncStatus ??
                    (ready
                        ? 'Sync favorites, settings and reports'
                        : 'Profile not loaded. Sign in again to retry.'),
              ),
              onTap: ready && !checkingCloud ? verifySync : null,
              trailing: checkingCloud
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(),
                    )
                  : null,
            ),
          ),
        _sectionTitle('FOLLOWING'),
        const SizedBox(height: 8),
        _profileCard(
          children: [
            if (!SupabaseConfig.remoteArchive) Text(coverage),
            for (final p in _directoryPlayers.where(
              (p) =>
                  _favoritePlayers.contains(p.key) ||
                  _favoritePlayers.contains(p.name),
            ))
              _playerCard(p),
            _favoriteGroup(
              'TEAMS',
              Icons.shield_outlined,
              _favoriteTeams,
              {..._favoriteTeams, ..._availableTeams.take(12)}.toList(),
            ),
          ],
        ),
        const SizedBox(height: 22),
        SwitchListTile(
          title: const Text('Light theme'),
          value: light.value,
          onChanged: (v) async {
            light.value = v;
            (await SharedPreferences.getInstance()).setBool('day', v);
          },
        ),
        if (!ready)
          action('Retry profile sync', Icons.refresh, enter)
        else
          action('Save preferences', Icons.save, persist),
        _sectionTitle('SAVED REPORTS & COMPARISONS'),
        if ((account.data['reports'] ?? {}).isEmpty)
          const Text('Save a report from a match, player or comparison.'),
        ...savedReports(context),
        action(
          account.id == null ? 'Exit guest mode' : 'Sign out',
          Icons.logout,
          () async {
            if (account.id != null) {
              try {
                await db!.auth.signOut();
              } catch (_) {
                notice('Sign out failed. Please retry.');
              }
            } else {
              clearSession();
            }
          },
        ),
      ],
    );
  }

  Widget _sectionTitle(String title) => Text(
    title,
    style: const TextStyle(
      fontSize: 10,
      fontWeight: FontWeight.w800,
      letterSpacing: 1.3,
      color: Color(0xFF65768c),
    ),
  );

  Widget _profileCard({required List<Widget> children}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFcbd9e6)),
    ),
    child: Material(
      color: Colors.transparent,
      child: Column(children: children),
    ),
  );

  Widget _favoriteGroup(
    String title,
    IconData icon,
    Set<String> favorites,
    List<String> suggestions,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Icon(icon, size: 18, color: const Color(0xFF008479)),
          const SizedBox(width: 9),
          Text(
            title,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
              color: Color(0xFF65768c),
            ),
          ),
          const Spacer(),
          Text(
            '${favorites.length} followed',
            style: const TextStyle(fontSize: 11, color: Color(0xFF65768c)),
          ),
        ],
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 2,
        children: suggestions
            .map(
              (name) => FilterChip(
                label: Text(name),
                selected: favorites.contains(name),
                showCheckmark: false,
                selectedColor: const Color(0xFFd7f5ef),
                backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
                side: BorderSide(
                  color: favorites.contains(name)
                      ? const Color(0xFF285177)
                      : const Color(0xFFcbd9e6),
                ),
                labelStyle: TextStyle(
                  fontSize: 11,
                  color: favorites.contains(name)
                      ? const Color(0xFF008479)
                      : const Color(0xFF65768c),
                ),
                onSelected: (selected) => setState(() {
                  selected ? favorites.add(name) : favorites.remove(name);
                  persist();
                }),
              ),
            )
            .toList(),
      ),
    ],
  );
}

class _LogoMark extends StatelessWidget {
  const _LogoMark();

  @override
  Widget build(BuildContext context) => Container(
    width: 34,
    height: 34,
    decoration: BoxDecoration(
      color: const Color(0xFF008479),
      borderRadius: BorderRadius.circular(11),
    ),
    child: const Icon(
      Icons.insights_rounded,
      size: 21,
      color: Color(0xFF080D1A),
    ),
  );
}

class _LiveTag extends StatelessWidget {
  const _LiveTag();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
    decoration: BoxDecoration(
      color: const Color(0xFFd7f5ef),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: const Color(0xFFcbd9e6)),
    ),
    child: const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.sports_cricket_rounded, size: 14, color: Color(0xFF008479)),
        SizedBox(width: 7),
        Text(
          'THE CRICKET INTELLIGENCE HUB',
          style: TextStyle(
            color: Color(0xFF008479),
            fontSize: 9,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.05,
          ),
        ),
      ],
    ),
  );
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Text(
    label,
    style: const TextStyle(
      fontSize: 10,
      fontWeight: FontWeight.w800,
      letterSpacing: 1.25,
      color: Color(0xFF65768c),
    ),
  );
}

class _SampleBadge extends StatelessWidget {
  const _SampleBadge();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainer,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFF285177)),
    ),
    child: const Text(
      'WAITING',
      style: TextStyle(
        color: Color(0xFF65768c),
        fontSize: 8,
        fontWeight: FontWeight.w800,
        letterSpacing: .8,
      ),
    ),
  );
}

class _SourceBadge extends StatelessWidget {
  const _SourceBadge();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0xFFd7f5ef),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFcbd9e6)),
    ),
    child: const Text(
      'CRICSHEET',
      style: TextStyle(
        color: Color(0xFF008479),
        fontSize: 8,
        fontWeight: FontWeight.w800,
        letterSpacing: .8,
      ),
    ),
  );
}
