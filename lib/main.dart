import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'core/supabase_config.dart';
import 'team_profile_screen.dart';
import 'models/player_record.dart';
import 'models/match_record.dart';
import 'player_profile_screen.dart';
import 'player_comparison_screen.dart';
import 'team_comparison_screen.dart';
import 'match_detail_screen.dart';

bool supabaseAvailable = false;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  supabaseAvailable = SupabaseConfig.isConfigured;
  runApp(const PerformanceIqApp());
}

class PerformanceIqApp extends StatelessWidget {
  const PerformanceIqApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PerformanceIQ',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF090E0D),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFB9F36A),
          brightness: Brightness.dark,
          surface: const Color(0xFF121917),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF121917),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF29332F)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF29332F)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFB9F36A), width: 1.4),
          ),
          hintStyle: const TextStyle(color: Color(0xFF718078)),
        ),
        textTheme: const TextTheme(
          headlineMedium: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -1.1),
          titleLarge: TextStyle(fontWeight: FontWeight.w700),
          bodyMedium: TextStyle(color: Color(0xFF9AA69F), height: 1.5),
        ),
      ),
      home: const AuthScreen(),
    );
  }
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
  bool _weeklyDigest = true;
  bool _loadingPlayers = false;
  String? _playerLoadError;
  List<PlayerRecord>? _remotePlayers;
  List<MatchRecord>? _remoteMatches;
  List<MatchRecord>? _directoryMatches;
  bool _loadingMatches = false;
  String? _matchLoadError;
  List<PlayerRecord> get _directoryPlayers => _remotePlayers ?? samplePlayers;
  String _preferredFormat = 'T20';
  final Set<String> _favoritePlayers = {'Virat Kohli', 'Babar Azam'};
  final Set<String> _favoriteTeams = {'India', 'Pakistan'};

  @override
  void dispose() {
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

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    Future<void>.delayed(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _signedIn = _mode != AuthMode.recover;
      });
      if (_signedIn && supabaseAvailable) _loadCricketData();
      final message = _mode == AuthMode.recover
          ? 'Recovery link requested for ${_emailController.text.trim()}'
          : _mode == AuthMode.createAccount
              ? 'Account created — welcome to PerformanceIQ'
              : 'Signed in — welcome back';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    });
  }

  Future<void> _loadCricketData() async {
    setState(() {
      _loadingPlayers = true;
      _playerLoadError = null;
    });
    try {
      final rows = <Map<String, dynamic>>[];
      var start = 0;
      while (true) {
        final uri = Uri.parse('${SupabaseConfig.url}/rest/v1/cricket_players').replace(queryParameters: {
          'select': 'player_id,name,teams,formats,first_year,last_year,match_count,country,role,batting_style,bowling_style',
          'order': 'name.asc',
          'limit': '1000',
          'offset': '$start',
        });
        final response = await http.get(uri, headers: {
          'apikey': SupabaseConfig.publishableKey,
          'Accept': 'application/json',
        });
        if (response.statusCode != 200) {
          throw StateError('Cricsheet player request returned ${response.statusCode}.');
        }
        final page = jsonDecode(response.body) as List<dynamic>;
        rows.addAll(page.cast<Map<String, dynamic>>());
        if (page.length < 1000) break;
        start += 1000;
      }
      final matchResponse = await http.get(
        Uri.parse('${SupabaseConfig.url}/rest/v1/cricket_matches').replace(queryParameters: {
          'select': 'match_id,match_date,match_type,teams,season,venue,winner,event_name',
          'order': 'match_date.desc',
          'limit': '6',
        }),
        headers: {'apikey': SupabaseConfig.publishableKey, 'Accept': 'application/json'},
      );
      if (matchResponse.statusCode != 200) {
        throw StateError('Recent match request returned ${matchResponse.statusCode}.');
      }
      final matchRows = (jsonDecode(matchResponse.body) as List<dynamic>).cast<Map<String, dynamic>>();
      if (!mounted) return;
      setState(() {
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
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
          const SizedBox(height: 12),
          TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save changes')),
        ],
      ),
    );
    if (saved == true && mounted) {
      setState(() {
        _nameController.text = name.text.trim();
        _emailController.text = email.text.trim();
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile updated')));
    }
    name.dispose();
    email.dispose();
  }

  void _openPlayerProfile(PlayerRecord player) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => PlayerProfileScreen(player: player),
    ));
  }

  void _openTeamProfile(String team) {
    final squad = _directoryPlayers.where((player) =>
        (player.teams.isNotEmpty ? player.teams : player.team.split(', ')).contains(team)).toList();
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => TeamProfileScreen(teamName: team, squad: squad),
    ));
  }

  void _openMatchDetails(MatchRecord match) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => MatchDetailScreen(match: match),
    ));
  }

  void _openPlayerComparison() {
    final players = _directoryPlayers;
    if (players.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('At least two player records are needed to compare.')),
      );
      return;
    }
    final first = players.first;
    final second = players.firstWhere((player) => player.name != first.name);
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => PlayerComparisonScreen(
        players: players,
        firstPlayer: first,
        secondPlayer: second,
      ),
    ));
  }

  void _openTeamComparison() {
    final teams = _availableTeams;
    if (teams.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('At least two team records are needed to compare.')),
      );
      return;
    }
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => TeamComparisonScreen(
        teams: teams,
        firstTeam: teams.first,
        secondTeam: teams.firstWhere((team) => team != teams.first),
      ),
    ));
  }

  void _selectExploreMode({required bool teams, required bool matches, bool history = false}) {
    setState(() {
      _showTeams = teams;
      _showMatches = matches;
      _showHistory = history;
    });
    if ((matches || history) && _directoryMatches == null && !_loadingMatches) {
      _loadMatchDirectory();
    }
    if (history && _remotePlayers == null && !_loadingPlayers && supabaseAvailable) {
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
            .replace(queryParameters: {
          'select': 'match_id,match_date,match_type,teams,season,venue,winner,event_name',
          'order': 'match_date.desc',
          'limit': '500',
          'offset': '$offset',
        });
        final response = await http.get(uri, headers: {
          'apikey': SupabaseConfig.publishableKey,
          'Accept': 'application/json',
        });
        if (response.statusCode != 200) {
          throw StateError('Match directory request returned ${response.statusCode}.');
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
    if (email.isEmpty || !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Enter a valid email address';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: LayoutBuilder(builder: (context, constraints) {
              final wide = constraints.maxWidth > 760;
              return SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: wide ? 36 : 24, vertical: 24),
                child: _signedIn
                    ? _signedInPanel()
                    : wide
                    ? Row(children: [Expanded(child: _brandPanel()), const SizedBox(width: 56),
                        SizedBox(width: 420, child: _authPanel())])
                    : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        _brandHeader(), const SizedBox(height: 38), _authPanel(),
                      ]),
              );
            }),
          ),
        ),
      ),
    );
  }

  Widget _brandHeader() => Row(children: [
        const _LogoMark(), const SizedBox(width: 12),
        const Text('PERFORMANCE', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 1.8)),
        const SizedBox(width: 5), const Text('IQ', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Color(0xFFB9F36A), letterSpacing: 1.8)),
      ]);

  Widget _brandPanel() => Padding(
        padding: const EdgeInsets.only(right: 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _brandHeader(), const SizedBox(height: 76),
          const _LiveTag(), const SizedBox(height: 28),
          const Text('See the game\nbetween the numbers.', style: TextStyle(fontSize: 49, height: 1.08, fontWeight: FontWeight.w800, letterSpacing: -2.4)),
          const SizedBox(height: 20),
          const Text('Your cricket data, made meaningful. Track form, compare greats, and find your next edge.', style: TextStyle(fontSize: 16, height: 1.65, color: Color(0xFF9AA69F))),
          const SizedBox(height: 44),
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(color: const Color(0xFF121917), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFF26322C))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [Icon(Icons.auto_graph_rounded, size: 18, color: Color(0xFFB9F36A)), SizedBox(width: 9), Text('FORM WATCH', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.4, color: Color(0xFFB9F36A)))]),
              const SizedBox(height: 20),
              const Row(crossAxisAlignment: CrossAxisAlignment.end, children: [Text('Virat Kohli', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)), Spacer(), Text('↑ 18%', style: TextStyle(color: Color(0xFFB9F36A), fontWeight: FontWeight.w700))]),
              const SizedBox(height: 17),
              SizedBox(height: 52, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [32, 47, 29, 61, 43, 75, 54, 92, 66, 100, 72, 88].asMap().entries.map((e) => Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: Container(height: e.value * .48, decoration: BoxDecoration(color: e.key == 9 ? const Color(0xFFB9F36A) : const Color(0xFF34423A), borderRadius: BorderRadius.circular(4)))))).toList())),
              const SizedBox(height: 13), const Text('RUNS  ·  LAST 12 INNINGS', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1.1, color: Color(0xFF718078))),
            ]),
          ),
        ]),
      );

  Widget _authPanel() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (_signedIn) ...[_signedInPanel()] else ...[
          const _LiveTag(), const SizedBox(height: 22),
          Text(_title, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8), Text(_subtitle, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 28),
          Form(key: _formKey, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (_mode == AuthMode.createAccount) ...[
              const _FieldLabel('YOUR NAME'), const SizedBox(height: 8),
              TextFormField(controller: _nameController, textCapitalization: TextCapitalization.words, textInputAction: TextInputAction.next, decoration: const InputDecoration(hintText: 'e.g. Alex Morgan', prefixIcon: Icon(Icons.person_outline_rounded)), validator: (value) => value == null || value.trim().isEmpty ? 'Enter your name' : null),
              const SizedBox(height: 18),
            ],
            const _FieldLabel('EMAIL ADDRESS'), const SizedBox(height: 8),
            TextFormField(controller: _emailController, keyboardType: TextInputType.emailAddress, textInputAction: _mode == AuthMode.recover ? TextInputAction.done : TextInputAction.next, autofillHints: const [AutofillHints.email], decoration: const InputDecoration(hintText: 'you@example.com', prefixIcon: Icon(Icons.mail_outline_rounded)), validator: _validateEmail, onFieldSubmitted: (_) => _mode == AuthMode.recover ? _submit() : null),
            if (_mode != AuthMode.recover) ...[
              const SizedBox(height: 18), const _FieldLabel('PASSWORD'), const SizedBox(height: 8),
              TextFormField(controller: _passwordController, obscureText: _obscurePassword, textInputAction: TextInputAction.done, autofillHints: _mode == AuthMode.signIn ? const [AutofillHints.password] : const [AutofillHints.newPassword], decoration: InputDecoration(hintText: 'At least 8 characters', prefixIcon: const Icon(Icons.lock_outline_rounded), suffixIcon: IconButton(onPressed: () => setState(() => _obscurePassword = !_obscurePassword), icon: Icon(_obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined))), validator: (value) => value == null || value.length < 8 ? 'Use at least 8 characters' : null, onFieldSubmitted: (_) => _submit()),
            ],
            if (_mode == AuthMode.signIn) ...[
              Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => setState(() => _mode = AuthMode.recover), child: const Text('Forgot password?'))),
            ],
            const SizedBox(height: 8),
            SizedBox(width: double.infinity, height: 54, child: FilledButton(onPressed: _busy ? null : _submit, style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB9F36A), foregroundColor: const Color(0xFF10150F), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))), child: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : Row(mainAxisAlignment: MainAxisAlignment.center, children: [Text(_buttonLabel, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)), const SizedBox(width: 9), const Icon(Icons.arrow_forward_rounded, size: 18)]))),
          ])),
          const SizedBox(height: 22),
          Center(child: Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [Text(_mode == AuthMode.signIn ? 'New to PerformanceIQ? ' : 'Already have an account? ', style: const TextStyle(color: Color(0xFF9AA69F))), TextButton(onPressed: () => setState(() => _mode = _mode == AuthMode.signIn ? AuthMode.createAccount : AuthMode.signIn), child: Text(_mode == AuthMode.signIn ? 'Create account' : 'Sign in'))])),
          if (_mode == AuthMode.recover) Center(child: TextButton.icon(onPressed: () => setState(() => _mode = AuthMode.signIn), icon: const Icon(Icons.arrow_back_rounded, size: 17), label: const Text('Back to sign in'))),
          const SizedBox(height: 26),
          const Row(children: [Expanded(child: Divider(color: Color(0xFF29332F))), Padding(padding: EdgeInsets.symmetric(horizontal: 14), child: Text('BUILT FOR THE GAME', style: TextStyle(fontSize: 10, letterSpacing: 1.1, color: Color(0xFF718078), fontWeight: FontWeight.w700))), Expanded(child: Divider(color: Color(0xFF29332F)))]),
          const SizedBox(height: 18),
          const Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.shield_outlined, size: 15, color: Color(0xFF718078)), SizedBox(width: 7), Text('Your cricket insights, all in one place', style: TextStyle(fontSize: 12, color: Color(0xFF718078)))]),
        ],
      ]);

  Widget _signedInPanel() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const _LogoMark(), const SizedBox(width: 11),
          const Text('PERFORMANCE', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.5)),
          const SizedBox(width: 4), const Text('IQ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Color(0xFFB9F36A), letterSpacing: 1.5)),
          const Spacer(),
          PopupMenuButton<String>(tooltip: 'Account menu', onSelected: (value) {
            if (value == 'profile') setState(() => _selectedSection = 2);
            if (value == 'signout') setState(() { _signedIn = false; _selectedSection = 0; });
          }, itemBuilder: (context) => const [PopupMenuItem(value: 'profile', child: Text('Profile & settings')), PopupMenuItem(value: 'signout', child: Text('Sign out'))], child: CircleAvatar(backgroundColor: const Color(0xFF263525), child: Text((_nameController.text.trim().isEmpty ? 'P' : _nameController.text.trim()[0]).toUpperCase(), style: const TextStyle(color: Color(0xFFB9F36A), fontWeight: FontWeight.w800)))),
        ]),
        const SizedBox(height: 26),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: const Color(0xFF121917), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFF29332F))),
          child: Row(children: [
            _navButton('Home', Icons.home_rounded, 0),
            _navButton('Explore', Icons.search_rounded, 1),
            _navButton('Profile', Icons.person_outline_rounded, 2),
          ]),
        ),
        const SizedBox(height: 26),
        if (_selectedSection == 0) _homeDashboard() else if (_selectedSection == 1) _playerDirectory() else _profilePanel(),
      ]);

  Widget _navButton(String label, IconData icon, int index) => Expanded(child: Padding(
        padding: const EdgeInsets.all(3),
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: () => setState(() => _selectedSection = index),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(color: _selectedSection == index ? const Color(0xFF263525) : Colors.transparent, borderRadius: BorderRadius.circular(11)),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, size: 17, color: _selectedSection == index ? const Color(0xFFB9F36A) : const Color(0xFF718078)), const SizedBox(width: 8), Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _selectedSection == index ? Colors.white : const Color(0xFF9AA69F)))]),
          ),
        ),
      ));

  Widget _homeDashboard() {
    final firstName = _nameController.text.trim().split(' ').first;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Row(children: [Icon(Icons.wb_sunny_outlined, size: 16, color: Color(0xFFB9F36A)), SizedBox(width: 8), Text('YOUR CRICKET INTELLIGENCE HUB', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.1, color: Color(0xFFB9F36A))), Spacer(), _SampleBadge()]),
      const SizedBox(height: 13),
      Text('Good to see you${firstName.isEmpty ? '' : ', $firstName'}.', style: const TextStyle(fontSize: 29, fontWeight: FontWeight.w800, letterSpacing: -1)),
      const SizedBox(height: 6),
      const Text('Your game, at a glance.', style: TextStyle(color: Color(0xFF9AA69F))),
      const SizedBox(height: 22),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF243622), Color(0xFF17221A)], begin: Alignment.topLeft, end: Alignment.bottomRight), borderRadius: BorderRadius.circular(21), border: Border.all(color: const Color(0xFF405738))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [Icon(Icons.auto_awesome_rounded, size: 17, color: Color(0xFFB9F36A)), SizedBox(width: 8), Text('ON YOUR RADAR', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.1, color: Color(0xFFB9F36A))), Spacer(), Text('DEMO INSIGHT', style: TextStyle(fontSize: 9, color: Color(0xFF9AA69F), letterSpacing: .8))]),
          const SizedBox(height: 14),
          const Text('Follow a player to start tracking their form.', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, height: 1.3)),
          const SizedBox(height: 8),
          const Text('Your dashboard will bring recent performances and key trends together here.', style: TextStyle(color: Color(0xFFB1BEB4), height: 1.45)),
          const SizedBox(height: 16),
          TextButton.icon(onPressed: () => setState(() => _selectedSection = 1), icon: const Icon(Icons.person_search_rounded, size: 17), label: const Text('Choose favorites')),
        ]),
      ),
      const SizedBox(height: 23),
      Row(children: [const Expanded(child: _SectionHeading('QUICK ANALYTICS')), Text(_preferredFormat, style: const TextStyle(fontSize: 11, color: Color(0xFF718078))), const SizedBox(width: 4), const Icon(Icons.keyboard_arrow_down_rounded, size: 17, color: Color(0xFF718078))]),
      const SizedBox(height: 11),
      Wrap(spacing: 10, runSpacing: 10, children: [
        _quickLink('Player form', 'Recent performance', Icons.show_chart_rounded),
        _quickLink('Compare', 'Players & teams', Icons.compare_arrows_rounded),
        _quickLink('Leaderboards', 'Top performers', Icons.leaderboard_rounded),
        _quickLink('Match centre', 'Scores & scorecards', Icons.sports_cricket_rounded),
      ]),
      const SizedBox(height: 24),
      Row(children: [const Expanded(child: _SectionHeading('RECENT MATCHES')), if (_remoteMatches != null) Text('${_remoteMatches!.length} latest', style: const TextStyle(fontSize: 10, color: Color(0xFF718078)))]),
      const SizedBox(height: 11),
      if (_remoteMatches == null) ...[
        _matchRow('India', 'Australia', 'International match', Icons.sports_cricket_rounded),
        const SizedBox(height: 9),
        _matchRow('Pakistan', 'England', 'T20 match', Icons.sports_cricket_rounded),
      ] else if (_remoteMatches!.isEmpty)
        const Text('No imported matches yet.', style: TextStyle(color: Color(0xFF718078), fontSize: 12))
      else
        ..._remoteMatches!.map((match) => Padding(padding: const EdgeInsets.only(bottom: 9), child: _matchDataRow(match))),
      const SizedBox(height: 24),
      Row(children: [const Expanded(child: _SectionHeading('POPULAR TEAMS')), TextButton(onPressed: () {}, child: const Text('Explore all'))]),
      Wrap(spacing: 9, runSpacing: 8, children: (_remotePlayers == null ? ['India', 'Pakistan', 'Australia', 'England'] : _availableTeams.take(8).toList()).map((team) => ActionChip(avatar: const Icon(Icons.shield_outlined, size: 15, color: Color(0xFFB9F36A)), label: Text(team), side: const BorderSide(color: Color(0xFF29332F)), backgroundColor: const Color(0xFF121917), onPressed: () {})).toList()),
      const SizedBox(height: 19),
      Text(_remotePlayers == null ? 'Dashboard modules are being connected step by step. Match and team entries shown here are sample placeholders.' : 'Source: Cricsheet · public T20 ball-by-ball dataset · ODC-By 1.0', style: const TextStyle(color: Color(0xFF718078), fontSize: 11, height: 1.5)),
    ]);
  }

  Widget _quickLink(String title, String subtitle, IconData icon) => SizedBox(
        width: 260,
        child: InkWell(
          borderRadius: BorderRadius.circular(15), onTap: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$title will be available in a later step'))),
          child: Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFF121917), borderRadius: BorderRadius.circular(15), border: Border.all(color: const Color(0xFF29332F))), child: Row(children: [Container(width: 37, height: 37, decoration: BoxDecoration(color: const Color(0xFF202D20), borderRadius: BorderRadius.circular(11)), child: Icon(icon, size: 19, color: const Color(0xFFB9F36A))), const SizedBox(width: 11), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)), const SizedBox(height: 4), Text(subtitle, style: const TextStyle(color: Color(0xFF718078), fontSize: 10))]))])),
        ),
      );

  Widget _matchRow(String home, String away, String format, IconData icon) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: const Color(0xFF121917), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFF29332F))),
        child: Row(children: [Icon(icon, color: const Color(0xFFB9F36A), size: 18), const SizedBox(width: 11), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('$home  ·  $away', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)), const SizedBox(height: 3), Text(format, style: const TextStyle(color: Color(0xFF718078), fontSize: 10))])), const Text('Sample', style: TextStyle(color: Color(0xFF718078), fontSize: 10))]),
      );

  Widget _matchDataRow(MatchRecord match) {
    final teams = match.teams.length >= 2 ? '${match.teams[0]}  ·  ${match.teams[1]}' : match.teams.join();
    final contextLine = [match.matchType, match.eventName, match.matchDate].whereType<String>().join('  ·  ');
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _openMatchDetails(match),
      child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12), decoration: BoxDecoration(color: const Color(0xFF121917), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFF29332F))), child: Row(children: [const Icon(Icons.sports_cricket_rounded, color: Color(0xFFB9F36A), size: 18), const SizedBox(width: 11), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(teams, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)), const SizedBox(height: 3), Text(contextLine, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF718078), fontSize: 10))])), if (match.winner != null) Text('${match.winner} won', style: const TextStyle(color: Color(0xFF9AA69F), fontSize: 9)), const SizedBox(width: 4), const Icon(Icons.chevron_right_rounded, size: 16, color: Color(0xFF718078))])),
    );
  }

  List<PlayerRecord> get _filteredPlayers {
    final query = _playerSearchController.text.trim().toLowerCase();
    return _directoryPlayers.where((player) {
      final searchMatch = query.isEmpty || [player.name, player.country, player.role, player.team, player.battingStyle, player.bowlingStyle].whereType<String>().any((field) => field.toLowerCase().contains(query));
      return searchMatch &&
          (_playerCountry == 'All countries' || player.country == _playerCountry) &&
          (_playerRole == 'All roles' || player.role == _playerRole) &&
          (_battingStyle == 'Any batting style' || player.battingStyle == _battingStyle) &&
          (_bowlingStyle == 'Any bowling style' || player.bowlingStyle == _bowlingStyle) &&
          (_playerTeam == 'All teams' || player.team.split(', ').contains(_playerTeam)) &&
          (_playerFormat == 'All formats' || player.formats.contains(_playerFormat)) &&
          _matchesPlayerPeriod(player);
    }).toList();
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
        _playerCountry != 'All countries', _playerRole != 'All roles',
        _battingStyle != 'Any batting style', _bowlingStyle != 'Any bowling style',
        _playerTeam != 'All teams', _playerFormat != 'All formats', _playerPeriod != 'All time',
      ].where((active) => active).length;

  List<String> _playerValues(String? Function(PlayerRecord) field, {String? exclude}) {
    final values = _directoryPlayers.map(field).whereType<String>().where((value) => value != exclude).toSet().toList()..sort();
    return values;
  }

  List<String> get _availableTeams => _sortedValues(_directoryPlayers.expand((player) => player.teams.isNotEmpty ? player.teams : player.team.split(', ')));
  List<String> get _availableFormats => _sortedValues(_directoryPlayers.expand((player) => player.formats));

  List<String> _sortedValues(Iterable<String> input) {
    final values = input.where((value) => value.isNotEmpty).toSet().toList()..sort();
    return values;
  }

  Widget _playerDirectory() {
    if (_showTeams) return _teamDirectory();
    if (_showMatches) return _matchDirectory();
    if (_showHistory) return _historicalStats();
    final players = _filteredPlayers;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _exploreModeSwitch(),
      const SizedBox(height: 16),
      Row(children: [const Expanded(child: Text('Explore players', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -.8))), IconButton(tooltip: 'Compare players', onPressed: _openPlayerComparison, icon: const Icon(Icons.compare_arrows_rounded, color: Color(0xFFB9F36A))), if (_remotePlayers == null) const _SampleBadge() else const _SourceBadge()]),
      const SizedBox(height: 6),
      const Text('Find a player by name, team, role, or playing style.', style: TextStyle(color: Color(0xFF9AA69F), height: 1.45)),
      const SizedBox(height: 19),
      TextField(
        controller: _playerSearchController,
        onChanged: (_) => setState(() {}),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(hintText: 'Search players and teams', prefixIcon: const Icon(Icons.search_rounded), suffixIcon: _playerSearchController.text.isEmpty ? null : IconButton(onPressed: () { _playerSearchController.clear(); setState(() {}); }, icon: const Icon(Icons.close_rounded))),
      ),
      const SizedBox(height: 11),
      Row(children: [
        OutlinedButton.icon(onPressed: _showPlayerFilters, icon: const Icon(Icons.tune_rounded, size: 17), label: Text(_activePlayerFilterCount == 0 ? 'Filters' : 'Filters · $_activePlayerFilterCount')),
        const SizedBox(width: 10),
        Text('${players.length} players', style: const TextStyle(color: Color(0xFF9AA69F), fontSize: 12)),
        const Spacer(),
        if (_activePlayerFilterCount > 0) TextButton(onPressed: () => setState(() { _playerCountry = 'All countries'; _playerRole = 'All roles'; _battingStyle = 'Any batting style'; _bowlingStyle = 'Any bowling style'; _playerTeam = 'All teams'; _playerFormat = 'All formats'; _playerPeriod = 'All time'; }), child: const Text('Clear all')),
      ]),
      const SizedBox(height: 6),
      if (_loadingPlayers) const LinearProgressIndicator(minHeight: 2, color: Color(0xFFB9F36A), backgroundColor: Color(0xFF202923)),
      if (_playerLoadError != null) Padding(padding: const EdgeInsets.only(top: 8), child: Material(color: const Color(0xFF2A2016), borderRadius: BorderRadius.circular(10), child: ListTile(dense: true, leading: const Icon(Icons.cloud_off_rounded, color: Color(0xFFF1BD73)), title: const Text('Could not load Cricsheet data', style: TextStyle(fontSize: 12)), subtitle: const Text('Showing example entries instead.', style: TextStyle(fontSize: 10)), trailing: IconButton(tooltip: 'Retry', onPressed: supabaseAvailable ? _loadCricketData : null, icon: const Icon(Icons.refresh_rounded))))),
      Container(width: double.infinity, margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9), decoration: BoxDecoration(color: const Color(0xFF151B18), borderRadius: BorderRadius.circular(10)), child: Row(children: [const Icon(Icons.info_outline_rounded, size: 15, color: Color(0xFF9AA69F)), const SizedBox(width: 8), Expanded(child: Text(_remotePlayers == null ? 'Illustrative sample directory · not live or verified' : 'Source: Cricsheet · ${_remotePlayers!.length} players · ODC-By 1.0', style: const TextStyle(fontSize: 10, color: Color(0xFF9AA69F))))])),
      const SizedBox(height: 12),
      if (players.isEmpty)
        Container(width: double.infinity, padding: const EdgeInsets.all(28), decoration: BoxDecoration(color: const Color(0xFF121917), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFF29332F))), child: const Column(children: [Icon(Icons.search_off_rounded, size: 30, color: Color(0xFF718078)), SizedBox(height: 10), Text('No players match those filters', style: TextStyle(fontWeight: FontWeight.w700)), SizedBox(height: 5), Text('Try another name or clear a filter.', style: TextStyle(color: Color(0xFF9AA69F), fontSize: 12))]))
      else
        ...players.map(_playerCard),
    ]);
  }

  Widget _playerCard(PlayerRecord player) {
    final isFavorite = _favoritePlayers.contains(player.name);
    final details = [player.role, player.country, player.team.isEmpty ? null : player.team].whereType<String>().toList();
    return Padding(padding: const EdgeInsets.only(bottom: 10), child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _openPlayerProfile(player),
      child: Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFF121917), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFF29332F))), child: Row(children: [
        CircleAvatar(radius: 23, backgroundColor: const Color(0xFF263525), child: Text(player.initials, style: const TextStyle(color: Color(0xFFB9F36A), fontWeight: FontWeight.w800, fontSize: 13))),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(player.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(details.isEmpty ? 'Player entry · profile details not in this source' : details.join('  ·  '), style: const TextStyle(fontSize: 10, color: Color(0xFF9AA69F))),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 5, children: [
            if (player.formats.isNotEmpty) _playerTag(player.formats.join(' / ')),
            if (player.battingStyle != null) _playerTag(player.battingStyle!),
            if (player.bowlingStyle != null && player.bowlingStyle != '—') _playerTag(player.bowlingStyle!),
          ]),
        ])),
        IconButton(tooltip: isFavorite ? 'Remove favorite' : 'Add favorite', onPressed: () => setState(() { isFavorite ? _favoritePlayers.remove(player.name) : _favoritePlayers.add(player.name); }), icon: Icon(isFavorite ? Icons.star_rounded : Icons.star_outline_rounded, color: isFavorite ? const Color(0xFFB9F36A) : const Color(0xFF718078))),
      ])),
    ));
  }

  Widget _exploreModeSwitch() => Row(children: [
    Expanded(child: ChoiceChip(
      label: const Center(child: Text('Players')),
      selected: !_showTeams && !_showMatches && !_showHistory,
      onSelected: (_) => _selectExploreMode(teams: false, matches: false),
      showCheckmark: false,
      selectedColor: const Color(0xFF263525),
      backgroundColor: const Color(0xFF121917),
      labelStyle: TextStyle(color: !_showTeams && !_showMatches && !_showHistory ? const Color(0xFFB9F36A) : const Color(0xFF9AA69F), fontWeight: FontWeight.w700),
      side: const BorderSide(color: Color(0xFF29332F)),
    )),
    const SizedBox(width: 9),
    Expanded(child: ChoiceChip(
      label: const Center(child: Text('Teams')),
      selected: _showTeams,
      onSelected: (_) => _selectExploreMode(teams: true, matches: false),
      showCheckmark: false,
      selectedColor: const Color(0xFF263525),
      backgroundColor: const Color(0xFF121917),
      labelStyle: TextStyle(color: _showTeams ? const Color(0xFFB9F36A) : const Color(0xFF9AA69F), fontWeight: FontWeight.w700),
      side: const BorderSide(color: Color(0xFF29332F)),
    )),
    const SizedBox(width: 9),
    Expanded(child: ChoiceChip(
      label: const Center(child: Text('Matches')),
      selected: _showMatches,
      onSelected: (_) => _selectExploreMode(teams: false, matches: true),
      showCheckmark: false,
      selectedColor: const Color(0xFF263525),
      backgroundColor: const Color(0xFF121917),
      labelStyle: TextStyle(color: _showMatches ? const Color(0xFFB9F36A) : const Color(0xFF9AA69F), fontWeight: FontWeight.w700),
      side: const BorderSide(color: Color(0xFF29332F)),
    )),
    const SizedBox(width: 9),
    Expanded(child: ChoiceChip(
      label: const Center(child: Text('History')),
      selected: _showHistory,
      onSelected: (_) => _selectExploreMode(teams: false, matches: false, history: true),
      showCheckmark: false,
      selectedColor: const Color(0xFF263525),
      backgroundColor: const Color(0xFF121917),
      labelStyle: TextStyle(color: _showHistory ? const Color(0xFFB9F36A) : const Color(0xFF9AA69F), fontWeight: FontWeight.w700),
      side: const BorderSide(color: Color(0xFF29332F)),
    )),
  ]);

  Widget _historicalStats() {
    final sourceMatches = _directoryMatches ?? _remoteMatches ?? const <MatchRecord>[];
    final seasons = ['All seasons', ...sourceMatches.map((match) => match.season).whereType<String>().where((value) => value.isNotEmpty).toSet().toList()..sort()];
    final tournaments = ['All tournaments', ...sourceMatches.map((match) => match.eventName).whereType<String>().where((value) => value.isNotEmpty).toSet().toList()..sort()];
    final season = seasons.contains(_historySeason) ? _historySeason : 'All seasons';
    final tournament = tournaments.contains(_historyEvent) ? _historyEvent : 'All tournaments';
    final query = _playerSearchController.text.trim().toLowerCase();
    final players = _directoryPlayers.where((player) => query.isEmpty || [player.name, player.country, player.role, player.team, ...player.teams].whereType<String>().any((value) => value.toLowerCase().contains(query))).toList();
    final teams = _availableTeams.where((team) => query.isEmpty || team.toLowerCase().contains(query)).toList();
    final matches = sourceMatches.where((match) {
      final fields = [...match.teams, match.matchType, match.eventName, match.venue, match.season, match.winner, match.matchDate].whereType<String>();
      return (query.isEmpty || fields.any((field) => field.toLowerCase().contains(query))) &&
          (season == 'All seasons' || match.season == season) &&
          (tournament == 'All tournaments' || match.eventName == tournament);
    }).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _exploreModeSwitch(),
      const SizedBox(height: 17),
      Row(children: [const Expanded(child: Text('Historical statistics', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w800, letterSpacing: -.7))), if (_directoryMatches != null) const _SourceBadge()]),
      const SizedBox(height: 6),
      const Text('Search the imported archive by player, team, match, season or tournament.', style: TextStyle(color: Color(0xFF9AA69F), height: 1.45)),
      const SizedBox(height: 16),
      TextField(
        controller: _playerSearchController,
        onChanged: (_) => setState(() {}),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Player, team, venue or tournament',
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: _playerSearchController.text.isEmpty ? null : IconButton(onPressed: () { _playerSearchController.clear(); setState(() {}); }, icon: const Icon(Icons.close_rounded)),
        ),
      ),
      const SizedBox(height: 11),
      Wrap(spacing: 9, runSpacing: 8, children: [
        _historyFilter('Season', season, seasons, (value) => setState(() => _historySeason = value)),
        _historyFilter('Tournament', tournament, tournaments, (value) => setState(() => _historyEvent = value)),
      ]),
      const SizedBox(height: 15),
      Row(children: [
        Expanded(child: _historyStat(_remotePlayers == null ? '—' : '${_remotePlayers!.length}', 'PLAYERS')),
        const SizedBox(width: 8), Expanded(child: _historyStat('${_availableTeams.length}', 'TEAMS')),
        const SizedBox(width: 8), Expanded(child: _historyStat(_directoryMatches == null ? '—' : '${_directoryMatches!.length}', 'MATCHES')),
      ]),
      if (_loadingPlayers || _loadingMatches) ...[const SizedBox(height: 12), const LinearProgressIndicator(minHeight: 2, color: Color(0xFFB9F36A))],
      if (_playerLoadError != null || _matchLoadError != null) ...[
        const SizedBox(height: 10),
        Material(color: const Color(0xFF2A2016), borderRadius: BorderRadius.circular(10), child: ListTile(dense: true, title: const Text('Some historical data could not load', style: TextStyle(fontSize: 12)), subtitle: Text(_matchLoadError ?? _playerLoadError!, style: const TextStyle(fontSize: 10)), trailing: IconButton(onPressed: () { if (_directoryMatches == null) _loadMatchDirectory(); if (_remotePlayers == null) _loadCricketData(); }, icon: const Icon(Icons.refresh_rounded)))),
      ],
      const SizedBox(height: 17),
      _historySectionTitle('Players', players.length),
      if (players.isEmpty) _historyEmpty('No players match this search.') else ...players.take(12).map(_playerCard),
      const SizedBox(height: 8),
      _historySectionTitle('Teams', teams.length),
      if (teams.isEmpty) _historyEmpty('No teams match this search.') else ...teams.take(12).map(_historyTeamCard),
      const SizedBox(height: 8),
      _historySectionTitle('Matches', matches.length),
      if (matches.isEmpty) _historyEmpty(_directoryMatches == null ? 'Connect Supabase to browse the full match archive.' : 'No matches match these filters.')
      else ...matches.take(40).map((match) => Padding(padding: const EdgeInsets.only(bottom: 9), child: _matchDataRow(match))),
      if (matches.length > 40) Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Center(child: Text('Showing 40 of ${matches.length} matches. Refine your search to narrow the archive.', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF718078), fontSize: 11)))),
      Padding(padding: const EdgeInsets.only(top: 8), child: Text(
        _directoryMatches == null
            ? 'Player and team examples may be sample data. Connect Supabase to browse the complete archive.'
            : 'Match source: Cricsheet · ODC-By 1.0. Player directory: ${_remotePlayers == null ? 'sample fallback' : 'Cricsheet'}. Coverage depends on imported records.',
        style: const TextStyle(fontSize: 10, color: Color(0xFF718078)),
      )),
    ]);
  }

  Widget _historyFilter(String label, String value, List<String> options, ValueChanged<String> onChanged) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(color: const Color(0xFF121917), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFF29332F))),
        child: DropdownButton<String>(
          value: value,
          underline: const SizedBox.shrink(),
          dropdownColor: const Color(0xFF17201B),
          style: const TextStyle(color: Color(0xFFDAE2DB), fontSize: 11),
          items: options.map((option) => DropdownMenuItem(value: option, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 190), child: Text('$label: $option', overflow: TextOverflow.ellipsis)))).toList(),
          onChanged: (next) { if (next != null) onChanged(next); },
        ),
      );

  Widget _historyStat(String value, String label) => Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(color: const Color(0xFF121917), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFF29332F))),
        child: Column(children: [Text(value, style: const TextStyle(color: Color(0xFFB9F36A), fontWeight: FontWeight.w800, fontSize: 16)), const SizedBox(height: 3), Text(label, style: const TextStyle(color: Color(0xFF718078), fontSize: 8, fontWeight: FontWeight.w700, letterSpacing: .7))]),
      );

  Widget _historySectionTitle(String title, int count) => Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: Row(children: [Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)), const SizedBox(width: 7), Text('$count', style: const TextStyle(fontSize: 11, color: Color(0xFF718078))), const Spacer(), if (count > 12) Text('Top 12', style: const TextStyle(fontSize: 9, color: Color(0xFF718078)))]),
      );

  Widget _historyEmpty(String label) => Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 16), child: Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF718078))));

  Widget _historyTeamCard(String team) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: () => _openTeamProfile(team),
          child: Container(padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11), decoration: BoxDecoration(color: const Color(0xFF121917), borderRadius: BorderRadius.circular(13), border: Border.all(color: const Color(0xFF29332F))), child: Row(children: [const Icon(Icons.shield_outlined, size: 17, color: Color(0xFFB9F36A)), const SizedBox(width: 10), Expanded(child: Text(team, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))), const Icon(Icons.chevron_right_rounded, size: 16, color: Color(0xFF718078))])),
        ),
      );

  Widget _teamDirectory() {
    final query = _playerSearchController.text.trim().toLowerCase();
    final teams = _availableTeams.where((team) => team.toLowerCase().contains(query)).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _exploreModeSwitch(),
      const SizedBox(height: 16),
      Row(children: [
        const Expanded(child: Text('Explore teams', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -.8))),
        IconButton(tooltip: 'Compare teams', onPressed: _openTeamComparison, icon: const Icon(Icons.compare_arrows_rounded, color: Color(0xFFB9F36A))),
        if (_remotePlayers != null) const _SourceBadge(),
      ]),
      const SizedBox(height: 6),
      const Text('Browse teams represented in the imported match data.', style: TextStyle(color: Color(0xFF9AA69F), height: 1.45)),
      const SizedBox(height: 18),
      TextField(
        controller: _playerSearchController,
        onChanged: (_) => setState(() {}),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Search teams',
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: _playerSearchController.text.isEmpty ? null : IconButton(
            onPressed: () { _playerSearchController.clear(); setState(() {}); },
            icon: const Icon(Icons.close_rounded),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Text('${teams.length} teams', style: const TextStyle(color: Color(0xFF9AA69F), fontSize: 12)),
      const SizedBox(height: 10),
      if (teams.isEmpty)
        const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No teams match that search.', style: TextStyle(color: Color(0xFF9AA69F)))))
      else
        ...teams.map((team) {
          final squad = _directoryPlayers.where((player) =>
              (player.teams.isNotEmpty ? player.teams : player.team.split(', ')).contains(team)).toList();
          final formats = _sortedValues(squad.expand((player) => player.formats));
          return Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: InkWell(
              borderRadius: BorderRadius.circular(15),
              onTap: () => _openTeamProfile(team),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: const Color(0xFF121917), borderRadius: BorderRadius.circular(15), border: Border.all(color: const Color(0xFF29332F))),
                child: Row(children: [
                  Container(width: 42, height: 42, decoration: BoxDecoration(color: const Color(0xFF263525), borderRadius: BorderRadius.circular(13)), child: const Icon(Icons.shield_outlined, color: Color(0xFFB9F36A))),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(team, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text('${squad.length} historical players${formats.isEmpty ? '' : '  ·  ${formats.join(' / ')}'}', style: const TextStyle(fontSize: 10, color: Color(0xFF9AA69F))),
                  ])),
                  const Icon(Icons.chevron_right_rounded, color: Color(0xFF718078)),
                ]),
              ),
            ),
          );
        }),
    ]);
  }

  Widget _matchDirectory() {
    final query = _playerSearchController.text.trim().toLowerCase();
    final matches = (_directoryMatches ?? const <MatchRecord>[]).where((match) {
      final fields = [
        ...match.teams,
        match.matchType,
        match.eventName,
        match.venue,
        match.season,
        match.winner,
      ].whereType<String>();
      return query.isEmpty || fields.any((field) => field.toLowerCase().contains(query));
    }).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _exploreModeSwitch(),
      const SizedBox(height: 16),
      Row(children: [
        const Expanded(child: Text('Match directory', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -.8))),
        if (_directoryMatches != null) const _SourceBadge(),
      ]),
      const SizedBox(height: 6),
      const Text('Open a match to view its result, venue and innings scorecards.', style: TextStyle(color: Color(0xFF9AA69F), height: 1.45)),
      const SizedBox(height: 18),
      TextField(
        controller: _playerSearchController,
        onChanged: (_) => setState(() {}),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Search teams, tournament or venue',
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: _playerSearchController.text.isEmpty ? null : IconButton(
            onPressed: () { _playerSearchController.clear(); setState(() {}); },
            icon: const Icon(Icons.close_rounded),
          ),
        ),
      ),
      const SizedBox(height: 12),
      if (_loadingMatches) const LinearProgressIndicator(minHeight: 2, color: Color(0xFFB9F36A)),
      if (_matchLoadError != null)
        Material(
          color: const Color(0xFF2A2016),
          borderRadius: BorderRadius.circular(10),
          child: ListTile(
            title: const Text('Could not load match directory', style: TextStyle(fontSize: 12)),
            subtitle: Text(_matchLoadError!, style: const TextStyle(fontSize: 10)),
            trailing: IconButton(onPressed: _loadMatchDirectory, icon: const Icon(Icons.refresh_rounded)),
          ),
        )
      else if (_directoryMatches == null && !_loadingMatches)
        const Padding(padding: EdgeInsets.all(18), child: Text('Connect Supabase to browse imported matches.', style: TextStyle(color: Color(0xFF9AA69F), fontSize: 11)))
      else ...[
        Text('${matches.length} matches', style: const TextStyle(color: Color(0xFF9AA69F), fontSize: 12)),
        const SizedBox(height: 10),
        if (matches.isEmpty)
          const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No matches found.', style: TextStyle(color: Color(0xFF9AA69F)))))
        else
          ...matches.map((match) => Padding(padding: const EdgeInsets.only(bottom: 9), child: _matchDataRow(match))),
      ],
    ]);
  }

  Widget _playerTag(String label) => Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4), decoration: BoxDecoration(color: const Color(0xFF1A211E), borderRadius: BorderRadius.circular(6)), child: Text(label, style: const TextStyle(fontSize: 9, color: Color(0xFF9AA69F))));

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
      backgroundColor: const Color(0xFF101613),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => StatefulBuilder(builder: (context, updateSheet) => SafeArea(child: Padding(
        padding: EdgeInsets.fromLTRB(22, 12, 22, MediaQuery.viewInsetsOf(context).bottom + 18),
        child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Center(child: Container(width: 36, height: 4, decoration: BoxDecoration(color: const Color(0xFF465149), borderRadius: BorderRadius.circular(3)))),
          const SizedBox(height: 20), const Text('Filter players', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 5), const Text('Narrow the sample directory by player and data context.', style: TextStyle(fontSize: 12, color: Color(0xFF9AA69F))),
          const SizedBox(height: 17),
          if (_playerValues((p) => p.country).isNotEmpty) _filterDropdown('Country', country, ['All countries', ..._playerValues((p) => p.country)], (v) => updateSheet(() => country = v)),
          if (_playerValues((p) => p.role).isNotEmpty) _filterDropdown('Role', role, ['All roles', ..._playerValues((p) => p.role)], (v) => updateSheet(() => role = v)),
          if (_playerValues((p) => p.battingStyle).isNotEmpty) _filterDropdown('Batting style', batting, ['Any batting style', ..._playerValues((p) => p.battingStyle)], (v) => updateSheet(() => batting = v)),
          if (_playerValues((p) => p.bowlingStyle, exclude: '—').isNotEmpty) _filterDropdown('Bowling style', bowling, ['Any bowling style', ..._playerValues((p) => p.bowlingStyle, exclude: '—')], (v) => updateSheet(() => bowling = v)),
          _filterDropdown('Team', team, ['All teams', ..._availableTeams], (v) => updateSheet(() => team = v)),
          _filterDropdown('Format', format, ['All formats', ..._availableFormats], (v) => updateSheet(() => format = v)),
          _filterDropdown('Data period', period, ['All time', '2020–present', '2015–2019', '2010–2014', 'Before 2010'], (v) => updateSheet(() => period = v)),
          const SizedBox(height: 12),
          Row(children: [Expanded(child: OutlinedButton(onPressed: () { setState(() { _playerCountry = 'All countries'; _playerRole = 'All roles'; _battingStyle = 'Any batting style'; _bowlingStyle = 'Any bowling style'; _playerTeam = 'All teams'; _playerFormat = 'All formats'; _playerPeriod = 'All time'; }); Navigator.pop(context); }, child: const Text('Reset'))), const SizedBox(width: 10), Expanded(child: FilledButton(onPressed: () { setState(() { _playerCountry = country; _playerRole = role; _battingStyle = batting; _bowlingStyle = bowling; _playerTeam = team; _playerFormat = format; _playerPeriod = period; }); Navigator.pop(context); }, child: const Text('Show players')))]),
        ])),
      ))),
    );
  }

  Widget _filterDropdown(String label, String value, List<String> choices, ValueChanged<String> onChanged) => Padding(padding: const EdgeInsets.only(bottom: 8), child: DropdownButtonFormField<String>(value: value, isExpanded: true, decoration: InputDecoration(labelText: label, contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12)), items: choices.map((choice) => DropdownMenuItem(value: choice, child: Text(choice, overflow: TextOverflow.ellipsis))).toList(), onChanged: (next) { if (next != null) onChanged(next); }));

  Widget _profilePanel() {
    final displayName = _nameController.text.trim().isEmpty ? 'Cricket fan' : _nameController.text.trim();
    final email = _emailController.text.trim().isEmpty ? 'player@example.com' : _emailController.text.trim();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const _LiveTag(), const SizedBox(height: 22),
      Text('Your profile', style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 8),
      const Text('Your cricket world, all in one place.', style: TextStyle(color: Color(0xFF9AA69F))),
      const SizedBox(height: 24),
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: const Color(0xFF121917), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFF29332F))),
        child: Row(children: [
          CircleAvatar(radius: 26, backgroundColor: const Color(0xFF263525), child: Text(displayName.substring(0, 1).toUpperCase(), style: const TextStyle(color: Color(0xFFB9F36A), fontWeight: FontWeight.w800, fontSize: 20))),
          const SizedBox(width: 14), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(displayName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)), const SizedBox(height: 4), Text(email, style: const TextStyle(color: Color(0xFF9AA69F), fontSize: 12))])),
          IconButton(onPressed: _editProfile, tooltip: 'Edit profile', icon: const Icon(Icons.edit_outlined, color: Color(0xFFB9F36A))),
        ]),
      ),
      const SizedBox(height: 22),
      _sectionTitle('PREFERENCES'),
      const SizedBox(height: 8),
      _profileCard(children: [
        ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.sports_cricket_outlined, color: Color(0xFFB9F36A)), title: const Text('Preferred format'), subtitle: const Text('Used as your default analytics filter'), trailing: DropdownButton<String>(value: _preferredFormat, underline: const SizedBox(), items: const ['T20', 'ODI', 'Test'].map((format) => DropdownMenuItem(value: format, child: Text(format))).toList(), onChanged: (value) { if (value != null) setState(() => _preferredFormat = value); })),
        const Divider(height: 18, color: Color(0xFF29332F)),
        SwitchListTile(contentPadding: EdgeInsets.zero, secondary: const Icon(Icons.mark_email_unread_outlined, color: Color(0xFFB9F36A)), title: const Text('Weekly insights'), subtitle: const Text('A quick form and stats roundup'), value: _weeklyDigest, activeThumbColor: const Color(0xFFB9F36A), onChanged: (value) => setState(() => _weeklyDigest = value)),
      ]),
      const SizedBox(height: 22),
      _sectionTitle('FOLLOWING'),
      const SizedBox(height: 8),
      _profileCard(children: [
        _favoriteGroup('PLAYERS', Icons.person_outline_rounded, _favoritePlayers, const ['Virat Kohli', 'Babar Azam', 'Smriti Mandhana']),
        const Divider(height: 22, color: Color(0xFF29332F)),
        _favoriteGroup('TEAMS', Icons.shield_outlined, _favoriteTeams, const ['India', 'Pakistan', 'Australia']),
      ]),
      const SizedBox(height: 22),
      _sectionTitle('SAVED FOR LATER'),
      const SizedBox(height: 8),
      _profileCard(children: const [
        ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.bookmark_outline_rounded, color: Color(0xFFB9F36A)), title: Text('Asia Cup batting trends'), subtitle: Text('Player comparison · T20 · Saved 2 days ago'), trailing: Icon(Icons.chevron_right_rounded)),
        Divider(height: 10, color: Color(0xFF29332F)),
        ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.insert_chart_outlined_rounded, color: Color(0xFFB9F36A)), title: Text('World Cup team form'), subtitle: Text('Team analytics · ODI · Saved last week'), trailing: Icon(Icons.chevron_right_rounded)),
      ]),
      const SizedBox(height: 24),
      SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: () => setState(() => _signedIn = false), icon: const Icon(Icons.logout_rounded), label: const Text('Sign out'))),
      const SizedBox(height: 12),
      const Center(child: Text('Profile changes are stored in this demo session only.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF718078), fontSize: 11))),
    ]);
  }

  Widget _sectionTitle(String title) => Text(title, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.3, color: Color(0xFF9AA69F)));

  Widget _profileCard({required List<Widget> children}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(color: const Color(0xFF121917), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFF29332F))),
        child: Column(children: children),
      );

  Widget _favoriteGroup(String title, IconData icon, Set<String> favorites, List<String> suggestions) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Icon(icon, size: 18, color: const Color(0xFFB9F36A)), const SizedBox(width: 9), Text(title, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.1, color: Color(0xFF9AA69F))), const Spacer(), Text('${favorites.length} followed', style: const TextStyle(fontSize: 11, color: Color(0xFF718078)))]),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 2, children: suggestions.map((name) => FilterChip(
          label: Text(name), selected: favorites.contains(name), showCheckmark: false,
          selectedColor: const Color(0xFF263525), backgroundColor: const Color(0xFF19211D), side: BorderSide(color: favorites.contains(name) ? const Color(0xFF627C50) : const Color(0xFF29332F)),
          labelStyle: TextStyle(fontSize: 11, color: favorites.contains(name) ? const Color(0xFFB9F36A) : const Color(0xFF9AA69F)),
          onSelected: (selected) => setState(() { selected ? favorites.add(name) : favorites.remove(name); }),
        )).toList()),
      ]);
}

class _LogoMark extends StatelessWidget {
  const _LogoMark();

  @override
  Widget build(BuildContext context) => Container(
        width: 34, height: 34,
        decoration: BoxDecoration(color: const Color(0xFFB9F36A), borderRadius: BorderRadius.circular(11)),
        child: const Icon(Icons.insights_rounded, size: 21, color: Color(0xFF10150F)),
      );
}

class _LiveTag extends StatelessWidget {
  const _LiveTag();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(color: const Color(0xFF172119), borderRadius: BorderRadius.circular(30), border: Border.all(color: const Color(0xFF354831))),
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.sports_cricket_rounded, size: 14, color: Color(0xFFB9F36A)),
          SizedBox(width: 7),
          Text('THE CRICKET INTELLIGENCE HUB', style: TextStyle(color: Color(0xFFB9F36A), fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1.05)),
        ]),
      );
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.25, color: Color(0xFF9AA69F)));
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.25, color: Color(0xFF9AA69F)));
}

class _SampleBadge extends StatelessWidget {
  const _SampleBadge();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(color: const Color(0xFF1A211E), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFF344039))),
        child: const Text('SAMPLE DATA', style: TextStyle(color: Color(0xFF9AA69F), fontSize: 8, fontWeight: FontWeight.w800, letterSpacing: .8)),
      );
}

class _SourceBadge extends StatelessWidget {
  const _SourceBadge();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(color: const Color(0xFF172119), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFF354831))),
        child: const Text('CRICSHEET', style: TextStyle(color: Color(0xFFB9F36A), fontSize: 8, fontWeight: FontWeight.w800, letterSpacing: .8)),
      );
}

const samplePlayers = <PlayerRecord>[
  PlayerRecord(name: 'Riya Sen', country: 'India', role: 'Batter', battingStyle: 'Right-hand bat', bowlingStyle: 'Right-arm medium', team: 'Capital Strikers', formats: ['T20', 'ODI'], period: '2020–2025'),
  PlayerRecord(name: 'Omar Shah', country: 'Pakistan', role: 'All-rounder', battingStyle: 'Left-hand bat', bowlingStyle: 'Leg spin', team: 'River XI', formats: ['T20', 'ODI'], period: '2020–2025'),
  PlayerRecord(name: 'Mina Perera', country: 'Sri Lanka', role: 'Wicketkeeper', battingStyle: 'Right-hand bat', bowlingStyle: '—', team: 'Coastal Stars', formats: ['T20', 'ODI'], period: '2016–2019'),
  PlayerRecord(name: 'Arjun Rao', country: 'India', role: 'Bowler', battingStyle: 'Right-hand bat', bowlingStyle: 'Left-arm pace', team: 'Valley United', formats: ['ODI', 'Test'], period: '2020–2025'),
  PlayerRecord(name: 'Sana Iqbal', country: 'Pakistan', role: 'Batter', battingStyle: 'Right-hand bat', bowlingStyle: 'Off spin', team: 'Harbour Club', formats: ['T20'], period: '2016–2019'),
  PlayerRecord(name: 'Kavindu Silva', country: 'Sri Lanka', role: 'All-rounder', battingStyle: 'Left-hand bat', bowlingStyle: 'Left-arm spin', team: 'Coastal Stars', formats: ['T20', 'ODI', 'Test'], period: '2020–2025'),
  PlayerRecord(name: 'Noah Clarke', country: 'Australia', role: 'Bowler', battingStyle: 'Right-hand bat', bowlingStyle: 'Right-arm pace', team: 'Southern Comets', formats: ['T20', 'Test'], period: '2020–2025'),
  PlayerRecord(name: 'Aisha Malik', country: 'Australia', role: 'Wicketkeeper', battingStyle: 'Left-hand bat', bowlingStyle: '—', team: 'Southern Comets', formats: ['T20', 'ODI'], period: '2016–2019'),
];
