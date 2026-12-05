import 'package:flutter/material.dart';

void main() => runApp(const PerformanceIqApp());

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
  AuthMode _mode = AuthMode.signIn;
  bool _obscurePassword = true;
  bool _busy = false;
  bool _signedIn = false;
  bool _weeklyDigest = true;
  String _preferredFormat = 'T20';
  final Set<String> _favoritePlayers = {'Virat Kohli', 'Babar Azam'};
  final Set<String> _favoriteTeams = {'India', 'Pakistan'};

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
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
      final message = _mode == AuthMode.recover
          ? 'Recovery link requested for ${_emailController.text.trim()}'
          : _mode == AuthMode.createAccount
              ? 'Account created — welcome to PerformanceIQ'
              : 'Signed in — welcome back';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    });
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
                child: wide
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
        if (_signedIn) ...[_profilePanel()] else ...[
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
