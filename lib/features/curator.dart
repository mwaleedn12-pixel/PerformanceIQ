import 'package:flutter/material.dart';
import '../core/account.dart';
import '../models/player_record.dart';

class Curator extends StatefulWidget {
  const Curator(this.players, {super.key});
  final List<PlayerRecord> players;
  @override
  State<Curator> createState() => _CuratorState();
}

class _CuratorState extends State<Curator> {
  late final coverage = db!.from('data_coverage').select().single();
  final role = TextEditingController();
  final country = TextEditingController();
  final battingStyle = TextEditingController();
  final bowlingStyle = TextEditingController();
  PlayerRecord? current;
  String? message;
  @override
  void dispose() {
    role.dispose();
    country.dispose();
    battingStyle.dispose();
    bowlingStyle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Data management')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Cricsheet • public archive coverage'),
        FutureBuilder(
          future: coverage,
          builder: (_, s) {
            if (s.hasError) {
              return const Text('Check the data coverage migration.');
            }
            if (!s.hasData) return const LinearProgressIndicator();
            final values = Map<String, dynamic>.from(s.data!);
            final imported = DateTime.tryParse(
              values['last_import']?.toString() ?? '',
            );
            final latest = DateTime.tryParse(
              values['latest_match']?.toString() ?? '',
            );
            return Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.sync),
                  title: const Text('Last data import'),
                  subtitle: Text(
                    imported == null
                        ? 'Unavailable'
                        : '${imported.toUtc().toIso8601String().replaceFirst('T', ' ').split('.').first} UTC',
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.event),
                  title: const Text('Latest match date'),
                  subtitle: Text(
                    latest?.toIso8601String().split('T').first ?? 'Unavailable',
                  ),
                ),
                for (final key in [
                  'matches',
                  'players',
                  'ranked_matches',
                  'missing_roles',
                ])
                  ListTile(
                    title: Text(key.replaceAll('_', ' ')),
                    subtitle: Text(values[key]?.toString() ?? 'Unavailable'),
                  ),
              ],
            );
          },
        ),
        Autocomplete<PlayerRecord>(
          displayStringForOption: (p) => p.name,
          optionsBuilder: (v) => widget.players
              .where(
                (p) =>
                    p.playerId != null &&
                    p.name.toLowerCase().contains(v.text.toLowerCase()),
              )
              .take(12),
          onSelected: (p) => setState(() {
            current = p;
            role.text = p.role ?? '';
            country.text = p.country ?? '';
            battingStyle.text = p.battingStyle ?? '';
            bowlingStyle.text = p.bowlingStyle ?? '';
            message = null;
          }),
        ),
        if (current != null) ...[
          Text('Editing ${current!.name} • ${current!.playerId}'),
          TextField(
            controller: role,
            decoration: const InputDecoration(
              labelText: 'Verified playing role',
            ),
            maxLength: 60,
          ),
          TextField(
            controller: country,
            decoration: const InputDecoration(labelText: 'Country / board'),
            maxLength: 80,
          ),
          TextField(
            controller: battingStyle,
            decoration: const InputDecoration(labelText: 'Batting style'),
            maxLength: 80,
          ),
          TextField(
            controller: bowlingStyle,
            decoration: const InputDecoration(labelText: 'Bowling style'),
            maxLength: 80,
          ),
          FilledButton(
            onPressed: () async {
              final p = current!;
              try {
                await db!
                    .from('cricket_players')
                    .update({
                      'role': role.text.trim().isEmpty
                          ? null
                          : role.text.trim(),
                      'country': country.text.trim().isEmpty
                          ? null
                          : country.text.trim(),
                      'batting_style': battingStyle.text.trim().isEmpty
                          ? null
                          : battingStyle.text.trim(),
                      'bowling_style': bowlingStyle.text.trim().isEmpty
                          ? null
                          : bowlingStyle.text.trim(),
                    })
                    .eq('player_id', p.playerId!)
                    .select('player_id')
                    .single();
                if (mounted) {
                  setState(
                    () => message =
                        'Updated ${p.name}. Pull to refresh the directory.',
                  );
                }
              } catch (_) {
                if (mounted) {
                  setState(
                    () => message = 'Update failed. Check role and policies.',
                  );
                }
              }
            },
            child: const Text('Update role'),
          ),
        ],
        if (message != null) Text(message!),
      ],
    ),
  );
}
